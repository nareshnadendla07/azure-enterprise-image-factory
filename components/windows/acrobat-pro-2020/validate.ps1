<#
.SYNOPSIS
Validates the Adobe Acrobat Pro 2020 installation.

.DESCRIPTION
Validates the installed Acrobat registration, minimum version, executable,
publisher signature, production build, and selected Adobe supporting services.

.EXITCODES
0  Adobe Acrobat Pro 2020 validation succeeded.
1  Adobe Acrobat Pro 2020 validation failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    )
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

function Get-AcrobatExecutable {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$InstallLocation,

        [Parameter(Mandatory)]
        [object[]]$ConfiguredCandidates
    )

    $candidatePaths = @()

    if (-not [string]::IsNullOrWhiteSpace($InstallLocation)) {
        $candidatePaths += Join-Path `
            -Path $InstallLocation `
            -ChildPath 'Acrobat.exe'

        $candidatePaths += Join-Path `
            -Path $InstallLocation `
            -ChildPath 'Acrobat\Acrobat.exe'
    }

    $candidatePaths += @($ConfiguredCandidates)

    $candidatePaths |
        Select-Object -Unique |
        Where-Object {
            Test-Path `
                -LiteralPath $_ `
                -PathType Leaf
        } |
        Select-Object -First 1
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Adobe Acrobat Pro 2020 validation.'

    $expectedProductName = [string](
        $component.Validation.ExpectedProductName
    )

    $expectedPublisher = [string](
        $component.Validation.ExpectedPublisher
    )

    #
    # Find installed Acrobat products.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'Adobe Acrobat' `
            -ExcludeNamePattern @(
                'Reader'
            )
    )

    if ($installations.Count -eq 0) {
        throw (
            'Adobe Acrobat Pro was not found in the uninstall registry.'
        )
    }

    #
    # Select the expected Acrobat product.
    #
    $matchingInstallations = @(
        $installations |
            Where-Object {
                $_.DisplayName -like "*$expectedProductName*"
            }
    )

    if ($matchingInstallations.Count -eq 0) {
        $detectedProducts = (
            $installations.DisplayName |
                Sort-Object -Unique
        ) -join ', '

        throw (
            "Expected product '$expectedProductName' was not found. " +
            "Detected Acrobat products: $detectedProducts"
        )
    }

    if (
        -not $component.Behaviour.AllowSideBySide -and
        $matchingInstallations.Count -gt 1
    ) {
        $detectedVersions = (
            $matchingInstallations |
                ForEach-Object {
                    "$($_.DisplayName) [$($_.DisplayVersion)]"
                }
        ) -join ', '

        throw (
            'Multiple matching Acrobat installations were detected while ' +
            'AllowSideBySide is disabled. Detected: ' +
            $detectedVersions
        )
    }

    $installation = $matchingInstallations |
        Sort-Object {
            ConvertTo-ImageFactoryVersion `
                -Value $_.DisplayVersion
        } -Descending |
        Select-Object -First 1

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Detected '$($installation.DisplayName)' version " +
            "'$($installation.DisplayVersion)'."
        )

    #
    # Validate installed version.
    #
    Assert-ImageFactoryMinimumVersion `
        -Name $component.Component.DisplayName `
        -ActualVersion $installation.DisplayVersion `
        -MinimumVersion (
            $component.Validation.MinimumVersion
        ) |
    Out-Null

    #
    # Validate registry publisher when available.
    #
    if (
        -not [string]::IsNullOrWhiteSpace(
            $installation.Publisher
        ) -and
        $installation.Publisher -notlike "*$expectedPublisher*"
    ) {
        throw (
            "Unexpected registry publisher. Expected a value containing " +
            "'$expectedPublisher', but received " +
            "'$($installation.Publisher)'."
        )
    }

    #
    # Locate Acrobat.exe.
    #
    $acrobatExecutable = Get-AcrobatExecutable `
        -InstallLocation $installation.InstallLocation `
        -ConfiguredCandidates (
            $component.Validation.ExecutableCandidates
        )

    if (-not $acrobatExecutable) {
        throw (
            'Acrobat.exe was not found in an approved installation path.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message "Detected Acrobat executable '$acrobatExecutable'."

    #
    # Validate executable version.
    #
    $file = Get-Item `
        -LiteralPath $acrobatExecutable `
        -ErrorAction Stop

    $fileVersion = [string]$file.VersionInfo.FileVersion

    if ([string]::IsNullOrWhiteSpace($fileVersion)) {
        throw (
            'Acrobat.exe does not expose a readable file version.'
        )
    }

    Assert-ImageFactoryMinimumVersion `
        -Name 'Acrobat.exe' `
        -ActualVersion $fileVersion `
        -MinimumVersion (
            $component.Validation.MinimumVersion
        ) |
    Out-Null

    #
    # Production build check.
    #
    if ($file.VersionInfo.IsDebug) {
        throw 'Acrobat.exe appears to be a debug build.'
    }

    #
    # Publisher signature validation.
    #
    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $acrobatExecutable `
            -ExpectedPublisher $expectedPublisher |
        Out-Null
    }

    #
    # Supporting Adobe service check.
    #
    $acrobatUpdateService = Get-Service `
        -Name 'AdobeARMservice' `
        -ErrorAction SilentlyContinue

    if ($acrobatUpdateService) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Adobe update service status: " +
                "'$($acrobatUpdateService.Status)'; startup type: " +
                "'$($acrobatUpdateService.StartType)'."
            )
    }
    else {
        Write-ImageFactoryLog `
            -Level WARN `
            -Message (
                'AdobeARMservice was not found. This may be expected ' +
                'if Adobe updates are managed separately.'
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Adobe Acrobat Pro 2020 validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Adobe Acrobat Pro 2020 validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}