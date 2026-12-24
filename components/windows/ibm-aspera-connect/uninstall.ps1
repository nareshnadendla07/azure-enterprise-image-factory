<#
.SYNOPSIS
Removes IBM Aspera Connect.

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
    ),

    [Parameter()]
    [switch]$AllowProcessTermination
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
        -Message 'Starting IBM Aspera Connect removal.'

    Assert-ImageFactoryAdministrator

    $runningProcesses = @(
        Get-Process `
            -Name 'asperaconnect' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'IBM Aspera Connect is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'IBM Aspera Connect processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    $rebootRequired = $false

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'IBM Aspera Connect'
    )

    foreach ($installation in $installations) {
        $productCode = [string](
            $installation.ProductCode
        )

        if ($productCode -notmatch '^\{[0-9A-Fa-f-]{36}\}$') {
            throw (
                'IBM Aspera Connect is registered, but a valid ' +
                'MSI product code was not found.'
            )
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall IBM Aspera Connect'
        )) {
            $result = Invoke-ImageFactoryMsiUninstall `
                -ProductCode $productCode `
                -LogPath (
                    'C:\ProgramData\ImageFactory\Logs\' +
                    'ibm-aspera-connect-msi-uninstall.log'
                )

            if ($result.RebootRequired) {
                $rebootRequired = $true
            }
        }
    }

    #
    # Remove managed shortcut.
    #
    $shortcutPath = [string](
        $component.Shortcut.Path
    )

    if (
        (Test-Path -LiteralPath $shortcutPath) -and
        $PSCmdlet.ShouldProcess(
            $shortcutPath,
            'Remove IBM Aspera Connect shortcut'
        )
    ) {
        Remove-Item `
            -LiteralPath $shortcutPath `
            -Force `
            -ErrorAction Stop
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    if (
        -not $rebootRequired -and
        (Test-Path -LiteralPath $shortcutPath)
    ) {
        throw (
            'IBM Aspera Connect shortcut remains after removal.'
        )
    }

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'IBM Aspera Connect'
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw (
            'IBM Aspera Connect remains registered after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'IBM Aspera Connect removal completed successfully.'
        )

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'IBM Aspera Connect removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}