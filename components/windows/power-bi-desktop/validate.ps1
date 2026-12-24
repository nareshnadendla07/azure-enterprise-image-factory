<#
.SYNOPSIS
Validates the Microsoft Power BI Desktop installation.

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
        -Message 'Starting Microsoft Power BI Desktop validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        throw (
            "Power BI Desktop installation directory was not found: " +
            "'$installDirectory'."
        )
    }

    $executablePath = Join-Path `
        $installDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "Power BI Desktop executable was not found: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'Power BI Desktop executable is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $executablePath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    $minimumVersion = [string](
        $component.Validation.MinimumVersion
    )

    if (-not [string]::IsNullOrWhiteSpace($minimumVersion)) {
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
                'Unable to determine Power BI Desktop version.'
            )
        }

        Assert-ImageFactoryMinimumVersion `
            -Name $component.Component.DisplayName `
            -ActualVersion $detectedVersion `
            -MinimumVersion $minimumVersion |
        Out-Null
    }

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        throw (
            'Microsoft Power BI Desktop was not found in the ' +
            'uninstall registry.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Microsoft Power BI Desktop validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft Power BI Desktop validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}