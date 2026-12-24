<#
.SYNOPSIS
Validates the installed 7-Zip application.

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
    ),
    [Parameter()]
    [object]$ComponentSnapshot,
    [Parameter()]
    [string]$ExpectedMinimumVersion = ''
)

throw 'Unfinished draft; do not run.'
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    if ($PSBoundParameters.ContainsKey('ComponentSnapshot')) { if ($null -eq $ComponentSnapshot) { throw 'Component snapshot is null.' }; $component = $ComponentSnapshot } else { $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath }
    $useSelectedVersion = $PSBoundParameters.ContainsKey('ExpectedMinimumVersion')
    if (
        -not $useSelectedVersion -and
        -not $PSBoundParameters.ContainsKey('ComponentSnapshot') -and
        -not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION) -and
        $component.Package.ContainsKey('SelectionSources') -and
        $component.Package.SelectionSources
    ) {
        $ExpectedMinimumVersion = [string]$component.Release.Version
        $useSelectedVersion = $true
    }
    if ($useSelectedVersion) {
        if ($ExpectedMinimumVersion -notmatch '^\d+(?:\.\d+){0,3}$') {
            throw 'Expected version must have one to four numeric components.'
        }
        function ConvertTo-7ZipComparableVersion {
            param([string]$Value)
            $parsed = ConvertTo-ImageFactoryVersion -Value $Value
            return ('{0}.{1}.{2}.{3}' -f $parsed.Major, $parsed.Minor,
                [Math]::Max(0, $parsed.Build), [Math]::Max(0, $parsed.Revision))
        }
        $minimumVersion = ConvertTo-7ZipComparableVersion $ExpectedMinimumVersion
        $configuredFloor = ConvertTo-7ZipComparableVersion $component.Validation.MinimumVersion
        Assert-ImageFactoryMinimumVersion -Name 'Selected 7-Zip' -ActualVersion $minimumVersion -MinimumVersion $configuredFloor | Out-Null
    } else {
        $minimumVersion = $component.Validation.MinimumVersion
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting 7-Zip validation.'

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name '7-Zip'
    )

    if ($installations.Count -eq 0) {
        throw '7-Zip was not found in the uninstall registry.'
    }

    if (
        -not $component.Behaviour.AllowSideBySide -and
        $installations.Count -gt 1
    ) {
        $detected = (
            $installations |
                ForEach-Object {
                    "$($_.DisplayName) [$($_.DisplayVersion)]"
                }
        ) -join ', '

        throw (
            'Multiple 7-Zip installations were detected. ' +
            "Detected: $detected"
        )
    }

    $installation = $installations |
        Sort-Object {
            ConvertTo-ImageFactoryVersion `
                -Value $_.DisplayVersion
        } -Descending |
        Select-Object -First 1

    Assert-ImageFactoryMinimumVersion `
        -Name $component.Component.DisplayName `
        -ActualVersion $(if ($useSelectedVersion) { ConvertTo-7ZipComparableVersion $installation.DisplayVersion } else { $installation.DisplayVersion }) `
        -MinimumVersion $minimumVersion |
    Out-Null

    $sevenZipExecutable = (
        $component.Validation.ExecutableCandidates |
            Where-Object {
                Test-Path -LiteralPath $_ -PathType Leaf
            } |
            Select-Object -First 1
    )

    if (-not $sevenZipExecutable) {
        throw '7z.exe was not found in an approved installation path.'
    }

    $file = Get-Item `
        -LiteralPath $sevenZipExecutable `
        -ErrorAction Stop

    $fileVersion = [string]$file.VersionInfo.FileVersion

    if ([string]::IsNullOrWhiteSpace($fileVersion)) {
        throw 'The 7z.exe version could not be determined.'
    }

    Assert-ImageFactoryMinimumVersion `
        -Name '7z.exe' `
        -ActualVersion $(if ($useSelectedVersion) { ConvertTo-7ZipComparableVersion $fileVersion } else { $fileVersion }) `
        -MinimumVersion $minimumVersion |
    Out-Null

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $sevenZipExecutable `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    $commandOutput = @(
        & $sevenZipExecutable 2>&1
    )

    if ($LASTEXITCODE -ne 0) {
        throw "7z.exe returned exit code '$LASTEXITCODE'."
    }

    if (
        (($commandOutput | ForEach-Object { [string]$_ }) -join ' ') `
            -notmatch '7-Zip'
    ) {
        throw '7-Zip command-line output was not recognised.'
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message '7-Zip validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            '7-Zip validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}