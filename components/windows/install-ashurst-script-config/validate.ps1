<#
.SYNOPSIS
Validates the Nuix Cloud Asia installation.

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
        -Message 'Starting Nuix Cloud Asia validation.'

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        throw (
            'Nuix Cloud Asia was not found in the uninstall registry.'
        )
    }

    $matchingInstallations = @(
        $installations |
            Where-Object {
                $_.DisplayVersion
            }
    )

    if ($matchingInstallations.Count -eq 0) {
        throw (
            'Nuix installation was found, but no readable version ' +
            'was available.'
        )
    }

    if (
        -not $component.Behaviour.AllowSideBySide -and
        $matchingInstallations.Count -gt 1
    ) {
        $detected = (
            $matchingInstallations |
                ForEach-Object {
                    "$($_.DisplayName) [$($_.DisplayVersion)]"
                }
        ) -join ', '

        throw (
            'Multiple matching Nuix installations were detected while ' +
            "side-by-side installation is disabled: $detected"
        )
    }

    $installation = $matchingInstallations |
        Sort-Object {
            ConvertTo-ImageFactoryVersion `
                -Value $_.DisplayVersion
        } -Descending |
        Select-Object -First 1

    Assert-ImageFactoryMinimumVersion `
        -Name $installation.DisplayName `
        -ActualVersion $installation.DisplayVersion `
        -MinimumVersion (
            $component.Validation.MinimumVersion
        ) |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Validated '$($installation.DisplayName)' version " +
            "'$($installation.DisplayVersion)'."
        )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Nuix Cloud Asia validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix Cloud Asia validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}