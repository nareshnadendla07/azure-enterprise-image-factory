<#
.SYNOPSIS
Validates the Microsoft Office 2016 installation.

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
        -Message 'Starting Microsoft Office 2016 validation.'

    $foundExecutables = @()

    foreach (
        $executablePath in
        @($component.Validation.ExpectedExecutables)
    ) {
        if (
            Test-Path `
                -LiteralPath $executablePath `
                -PathType Leaf
        ) {
            $foundExecutables += $executablePath
        }
    }

    if ($foundExecutables.Count -eq 0) {
        throw (
            'No expected Microsoft Office 2016 executables were found.'
        )
    }

    foreach ($executablePath in $foundExecutables) {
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

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Microsoft Office 2016 validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft Office 2016 validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}