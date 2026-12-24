<#
.SYNOPSIS
Removes Python 3.14.

.DESCRIPTION
Removes only the Python 3.14 installation managed by this component.

Supports -WhatIf and -Confirm.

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
        -Message 'Starting Python 3.14 removal.'

    Assert-ImageFactoryAdministrator

    #
    # Protect active Python processes.
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'python', 'pythonw' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        $processIds = (
            $runningProcesses.Id |
                Sort-Object -Unique
        ) -join ', '

        throw (
            'Python processes are currently running. ' +
            "Process IDs: $processIds. Close them or use " +
            '-AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'Python processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    #
    # Find the specific Python 3.14 installation.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'Python 3.14'
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Python 3.14 is not installed.'

        exit 0
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
        $uninstallCommand = if (
            -not [string]::IsNullOrWhiteSpace(
                [string]$installation.QuietUninstallString
            )
        ) {
            [string]$installation.QuietUninstallString
        }
        else {
            [string]$installation.UninstallString
        }

        if ([string]::IsNullOrWhiteSpace($uninstallCommand)) {
            throw (
                "No uninstall command was found for " +
                "'$($installation.DisplayName)'."
            )
        }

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
                    'Unable to parse the registered Python ' +
                    'uninstall command.'
                )
            }

            $uninstaller = $match.Groups[1].Value.Trim()
            $arguments = $match.Groups[2].Value.Trim()
        }

        if (
            $arguments -notmatch
            '(?i)/quiet'
        ) {
            $arguments = (
                "$arguments /quiet"
            ).Trim()
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall Python 3.14'
        )) {
            $result = Invoke-ImageFactoryProcess `
                -FilePath $uninstaller `
                -ArgumentList @(
                    $arguments
                ) `
                -SuccessExitCodes @(0) `
                -RebootExitCodes @(3010)

            if ($result.RebootRequired) {
                $rebootRequired = $true
            }
        }
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'Python 3.14'
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw 'Python 3.14 remains registered after removal.'
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Python 3.14 removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Python 3.14 removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}