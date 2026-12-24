<#
.SYNOPSIS
Validates the Bulk Rename Utility installation.

.DESCRIPTION
Validates the approved executable, Authenticode publisher and exact required
version.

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
        -Message 'Starting Bulk Rename Utility validation.'

    $executablePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "Bulk Rename Utility executable was not found: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'Bulk Rename Utility executable is empty.'
    }

    #
    # Publisher.
    #
    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $executablePath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    #
    # Exact version.
    #
    $detectedVersion = [string](
        $file.VersionInfo.FileVersion
    )

    if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
        $detectedVersion = [string](
            $file.VersionInfo.ProductVersion
        )
    }

    if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
        throw (
            'Unable to determine the Bulk Rename Utility version.'
        )
    }

    $actualVersion = ConvertTo-ImageFactoryVersion `
        -Value $detectedVersion

    $requiredVersion = ConvertTo-ImageFactoryVersion `
        -Value $component.Validation.RequiredVersion

    if ($actualVersion -ne $requiredVersion) {
        throw (
            "Unexpected Bulk Rename Utility version. Required " +
            "'$requiredVersion', detected '$actualVersion'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Bulk Rename Utility version '$actualVersion' validated."
        )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Bulk Rename Utility validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Bulk Rename Utility validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}