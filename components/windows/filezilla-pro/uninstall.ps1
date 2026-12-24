<#
.SYNOPSIS
Removes FileZilla Pro.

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
        -Message 'Starting FileZilla Pro removal.'

    Assert-ImageFactoryAdministrator

    $runningProcesses = @(
        Get-Process `
            -Name filezilla `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'FileZilla Pro is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'FileZilla Pro processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    $rebootRequired = $false

    $installation = Get-ImageFactoryInstalledApplication `
        -Name 'FileZilla Pro' |
        Select-Object -First 1

    if ($installation) {
        $uninstallCommand = if (
            -not [string]::IsNullOrWhiteSpace(
                $installation.QuietUninstallString
            )
        ) {
            $installation.QuietUninstallString
        }
        else {
            $installation.UninstallString
        }

        if (-not [string]::IsNullOrWhiteSpace($uninstallCommand)) {
            $match = [regex]::Match(
                $uninstallCommand,
                '^\s*"([^"]+)"\s*(.*)$'
            )

            if ($match.Success) {
                $uninstaller = $match.Groups[1].Value
                $arguments = $match.Groups[2].Value
            }
            else {
                $match = [regex]::Match(
                    $uninstallCommand,
                    '^\s*(.+?\.exe)\s*(.*)$',
                    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
                )

                if (-not $match.Success) {
                    throw (
                        'Unable to parse FileZilla Pro uninstall command.'
                    )
                }

                $uninstaller = $match.Groups[1].Value.Trim()
                $arguments = $match.Groups[2].Value.Trim()
            }

            if ($arguments -notmatch '(?i)/quiet|/silent|/verysilent') {
                $arguments = (
                    "$arguments /quiet"
                ).Trim()
            }

            if ($PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Run FileZilla Pro uninstaller'
            )) {
                $result = Invoke-ImageFactoryProcess `
                    -FilePath $uninstaller `
                    -ArgumentList @($arguments) `
                    -SuccessExitCodes @(0) `
                    -RebootExitCodes @(3010)

                if ($result.RebootRequired) {
                    $rebootRequired = $true
                }
            }
        }
    }

    if ($WhatIfPreference) {
        exit 0
    }

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'FileZilla Pro'
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw (
            'FileZilla Pro remains registered after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'FileZilla Pro removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'FileZilla Pro removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}