<#
.SYNOPSIS
Removes the Microsoft Office installation managed by this component.

.DESCRIPTION
Removal requires an approved Office Deployment Tool uninstall configuration.
The script intentionally refuses to remove Office when no approved removal
configuration is defined.

.EXITCODES
0     Removal succeeded or Office was already absent.
3010  Removal succeeded and reboot is required.
1     Removal could not safely be performed.
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'High'
)]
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
        -Message 'Starting Microsoft Office ODT removal.'

    Assert-ImageFactoryAdministrator

    $uninstallProperty = (
        $component.Installation.PSObject.Properties[
            'UninstallConfigurationRelativePath'
        ]
    )

    if (
        $null -eq $uninstallProperty -or
        [string]::IsNullOrWhiteSpace(
            [string]$uninstallProperty.Value
        )
    ) {
        throw (
            'No approved Office uninstall configuration is defined. ' +
            'Office removal has been blocked to prevent unintended ' +
            'product removal.'
        )
    }

    throw (
        'Approved Office uninstall configuration is defined, but the ' +
        'ODT removal workflow has not yet been enabled for this component.'
    )
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft Office ODT removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}