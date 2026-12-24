<#
.SYNOPSIS
Validates the TreeSize installation.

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
        -Message 'Starting TreeSize validation.'

    $executablePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "TreeSize executable was not found: '$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'TreeSize executable is empty.'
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
    # Optional version validation.
    #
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
            throw 'Unable to determine TreeSize version.'
        }

        Assert-ImageFactoryMinimumVersion `
            -Name 'TreeSize' `
            -ActualVersion $detectedVersion `
            -MinimumVersion $minimumVersion |
        Out-Null
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'TreeSize validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'TreeSize validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}