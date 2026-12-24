<#
.SYNOPSIS
Validates approved Windows optional features.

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
        -Message 'Starting Windows feature validation.'

    foreach (
        $feature in
        @($component.Configuration.Features)
    ) {
        if (-not $feature.Enabled) {
            continue
        }

        $featureName = [string]$feature.Name

        $state = Get-WindowsOptionalFeature `
            -Online `
            -FeatureName $featureName `
            -ErrorAction Stop

        if ($state.State -ne 'Enabled') {
            throw (
                "Required Windows feature '$featureName' is " +
                "'$($state.State)' instead of 'Enabled'."
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Validated Windows feature '$featureName': Enabled."
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Windows feature validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Windows feature validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}