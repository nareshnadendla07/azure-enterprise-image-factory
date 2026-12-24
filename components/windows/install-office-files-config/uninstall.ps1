<#
.SYNOPSIS
Removes Microsoft Office 2016 when a supported registered uninstall entry
is available.

.EXITCODES
0     Removed, not installed, or WhatIf completed.
3010  Removal succeeded and reboot is required.
1     Removal failed.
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
        -Message 'Starting Microsoft Office 2016 removal.'

    Assert-ImageFactoryAdministrator

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'Microsoft Office'
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Microsoft Office was not found.'

        exit 0
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
        $productCode = [string](
            $installation.ProductCode
        )

        if (
            $productCode -match
            '^\{[0-9A-Fa-f-]{36}\}$'
        ) {
            if ($PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Uninstall Microsoft Office component'
            )) {
                $result = Invoke-ImageFactoryMsiUninstall `
                    -ProductCode $productCode `
                    -LogPath (
                        'C:\ProgramData\ImageFactory\Logs\' +
                        'office-2016-msi-uninstall.log'
                    )

                if ($result.RebootRequired) {
                    $rebootRequired = $true
                }
            }
        }
        else {
            Write-ImageFactoryLog `
                -Level WARN `
                -Message (
                    "Skipping '$($installation.DisplayName)' because " +
                    'it is not registered as an MSI product.'
                )
        }
    }

    if ($WhatIfPreference) {
        exit 0
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Microsoft Office 2016 removal completed.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft Office 2016 removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}