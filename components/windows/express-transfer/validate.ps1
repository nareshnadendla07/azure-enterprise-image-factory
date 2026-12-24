<#
.SYNOPSIS
Validates the Express Transfer installation.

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
        -Message 'Starting Express Transfer validation.'

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        throw (
            'Express Transfer was not found in the uninstall registry.'
        )
    }

    $matchingInstallations = @(
        $installations |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace(
                    [string]$_.DisplayVersion
                )
            }
    )

    if ($matchingInstallations.Count -eq 0) {
        throw (
            'Express Transfer was detected, but no readable version ' +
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
            'Multiple Express Transfer installations were detected. ' +
            "Detected: $detected"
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

    if (
        -not [string]::IsNullOrWhiteSpace(
            [string]$component.Validation.ExpectedPublisher
        ) -and
        -not [string]::IsNullOrWhiteSpace(
            [string]$installation.Publisher
        ) -and
        $installation.Publisher -notlike (
            "*$($component.Validation.ExpectedPublisher)*"
        )
    ) {
        throw (
            "Unexpected Express Transfer publisher " +
            "'$($installation.Publisher)'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Validated '$($installation.DisplayName)' version " +
            "'$($installation.DisplayVersion)'."
        )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Express Transfer validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Express Transfer validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}