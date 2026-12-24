<#
.SYNOPSIS
Validates all approved Nuix workstation versions and Nuix Engine.

.EXITCODES
0  Validation succeeded.
1  Validation failed.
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

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Nuix workstation validation.'

    #
    # Validate Nuix Engine.
    #
    if ($component.Validation.EngineRequired) {
        $engineDirectory = [string](
            $component.Installation.EngineDirectory
        )

        if (-not (
            Test-Path `
                -LiteralPath $engineDirectory `
                -PathType Container
        )) {
            throw (
                "Nuix Engine directory was not found: " +
                "'$engineDirectory'."
            )
        }

        $engineFiles = @(
            Get-ChildItem `
                -LiteralPath $engineDirectory `
                -File `
                -Recurse `
                -ErrorAction Stop
        )

        if ($engineFiles.Count -eq 0) {
            throw 'Nuix Engine directory contains no files.'
        }

        foreach (
            $requiredFile in
            @($component.Validation.EngineRequiredFiles)
        ) {
            if ([string]::IsNullOrWhiteSpace($requiredFile)) {
                continue
            }

            $requiredPath = Join-Path `
                $engineDirectory `
                $requiredFile

            if (-not (
                Test-Path `
                    -LiteralPath $requiredPath `
                    -PathType Leaf
            )) {
                throw (
                    "Required Nuix Engine file was not found: " +
                    "'$requiredPath'."
                )
            }
        }
    }

    #
    # Discover installed Nuix applications once.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductPattern
    )

    if ($installations.Count -eq 0) {
        throw (
            'No Nuix workstation installations were found.'
        )
    }

    #
    # Validate each approved version.
    #
    foreach ($workstation in @(
        $component.Installation.Workstations
    )) {
        $requiredVersion = ConvertTo-ImageFactoryVersion `
            -Value $workstation.MinimumVersion

        $matchingInstallation = $installations |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace(
                    [string]$_.DisplayVersion
                ) -and
                (
                    ConvertTo-ImageFactoryVersion `
                        -Value $_.DisplayVersion
                ) -eq $requiredVersion
            } |
            Select-Object -First 1

        if (-not $matchingInstallation) {
            $detectedVersions = (
                $installations |
                    Where-Object {
                        $_.DisplayVersion
                    } |
                    Select-Object `
                        -ExpandProperty DisplayVersion `
                        -Unique
            ) -join ', '

            throw (
                "Required $($workstation.DisplayName) version " +
                "'$requiredVersion' was not found. " +
                "Detected Nuix versions: $detectedVersions"
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Validated '$($matchingInstallation.DisplayName)' " +
                "version '$($matchingInstallation.DisplayVersion)'."
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Nuix workstation validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix workstation validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}