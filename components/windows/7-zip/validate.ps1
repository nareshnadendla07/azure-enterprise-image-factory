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
    )
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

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
        -ActualVersion $installation.DisplayVersion `
        -MinimumVersion $component.Validation.MinimumVersion |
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
        -ActualVersion $fileVersion `
        -MinimumVersion $component.Validation.MinimumVersion |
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