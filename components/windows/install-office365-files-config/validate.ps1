<#
.SYNOPSIS
Validates the Microsoft Office Click-to-Run installation.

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
        -Message 'Starting Microsoft Office ODT validation.'

    #
    # Validate configured Office executables.
    #
    $missingExecutables = @()

    foreach (
        $executablePath in
        @($component.Validation.ExpectedExecutables)
    ) {
        if (-not (
            Test-Path `
                -LiteralPath $executablePath `
                -PathType Leaf
        )) {
            $missingExecutables += $executablePath
            continue
        }

        $file = Get-Item `
            -LiteralPath $executablePath `
            -ErrorAction Stop

        if ($file.Length -le 0) {
            throw (
                "Office executable is empty: '$executablePath'."
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Validated Office executable '$executablePath'."
            )
    }

    if ($missingExecutables.Count -gt 0) {
        throw (
            'Required Office executables were not found: ' +
            ($missingExecutables -join ', ')
        )
    }

    #
    # Click-to-Run registration.
    #
    if ($component.Validation.RequireClickToRun) {
        $clickToRunPath = (
            'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration'
        )

        if (-not (
            Test-Path `
                -LiteralPath $clickToRunPath
        )) {
            throw (
                'Microsoft Office Click-to-Run configuration ' +
                'registry key was not found.'
            )
        }

        $clickToRun = Get-ItemProperty `
            -LiteralPath $clickToRunPath `
            -ErrorAction Stop

        $clientVersion = [string](
            $clickToRun.ClientVersionToReport
        )

        $productIds = [string](
            $clickToRun.ProductReleaseIds
        )

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Office Click-to-Run detected. " +
                "Version='$clientVersion'; Products='$productIds'."
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Microsoft Office ODT validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft Office ODT validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}