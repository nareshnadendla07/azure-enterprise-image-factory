<#
.SYNOPSIS
Removes TreeSize.

.DESCRIPTION
Stops TreeSize processes only when explicitly permitted, runs the registered
silent uninstaller and verifies removal.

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
        -Message 'Starting TreeSize removal.'

    Assert-ImageFactoryAdministrator

    #
    # Protect running TreeSize processes.
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'TreeSize' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'TreeSize is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'TreeSize processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    #
    # Find installed application.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'TreeSize'
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'TreeSize is not installed.'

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
                    'Unable to parse the registered TreeSize ' +
                    'uninstall command.'
                )
            }

            $uninstaller = $match.Groups[1].Value.Trim()
            $arguments = $match.Groups[2].Value.Trim()
        }

        if (-not (
            Test-Path `
                -LiteralPath $uninstaller `
                -PathType Leaf
        )) {
            throw (
                "TreeSize uninstaller was not found: '$uninstaller'."
            )
        }

        if (
            $arguments -notmatch
            '(?i)/silent|/verysilent|/quiet'
        ) {
            $arguments = (
                "$arguments /SILENT /NORESTART"
            ).Trim()
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall TreeSize'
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

    #
    # Verify.
    #
    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'TreeSize'
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw 'TreeSize remains registered after removal.'
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'TreeSize removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'TreeSize removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}