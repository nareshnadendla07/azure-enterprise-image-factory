<#
.SYNOPSIS
Validates the FileZilla Pro installation.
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
        -Message 'Starting FileZilla Pro validation.'

    $executablePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "FileZilla Pro executable was not found: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'FileZilla Pro executable is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $executablePath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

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
            'Unable to determine FileZilla Pro version.'
        )
    }

    Assert-ImageFactoryMinimumVersion `
        -Name 'FileZilla Pro' `
        -ActualVersion $detectedVersion `
        -MinimumVersion (
            $component.Validation.MinimumVersion
        ) |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "FileZilla Pro version '$detectedVersion' validated."
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'FileZilla Pro validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}