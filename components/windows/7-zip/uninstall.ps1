<#
.SYNOPSIS
Removes 7-Zip.

.EXITCODES
0     Removed or not installed.
3010  Removal succeeded and reboot is required.
1     Removal failed.
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter()]
    [switch]$AllowProcessTermination
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting 7-Zip removal.'

    Assert-ImageFactoryAdministrator

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name '7-Zip'
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message '7-Zip is not installed.'

        exit 0
    }

    $runningProcesses = @(
        Get-Process `
            -Name '7z', '7zFM', '7zG' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            '7-Zip processes are running. ' +
            'Close them or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            '7-Zip processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process -Force -ErrorAction Stop
        }
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
        $productCode = [string]$installation.ProductCode

        if ($productCode -notmatch '^\{[0-9A-Fa-f-]{36}\}$') {
            throw (
                "Invalid MSI product code for " +
                "'$($installation.DisplayName)'."
            )
        }

        if (-not $PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall'
        )) {
            continue
        }

        $result = Invoke-ImageFactoryMsiUninstall `
            -ProductCode $productCode `
            -LogPath (
                'C:\ProgramData\ImageFactory\Logs\' +
                '7zip-msi-uninstall.log'
            )

        if ($result.RebootRequired) {
            $rebootRequired = $true
        }
    }

    if ($WhatIfPreference) {
        exit 0
    }

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name '7-Zip'
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw '7-Zip remains installed after removal.'
    }

    if ($rebootRequired) {
        exit 3010
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message '7-Zip removal completed successfully.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            '7-Zip removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}