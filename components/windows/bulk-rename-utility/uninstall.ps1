<#
.SYNOPSIS
Removes Bulk Rename Utility.

.DESCRIPTION
Stops active BRU processes only when explicitly permitted, runs the registered
silent uninstaller where available, removes residual approved application
files and verifies removal.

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
        -Message 'Starting Bulk Rename Utility removal.'

    Assert-ImageFactoryAdministrator

    $installDirectory = (
        [System.IO.Path]::GetFullPath(
            $component.Installation.InstallDirectory
        )
    ).TrimEnd('\')

    $programFiles = (
        [System.IO.Path]::GetFullPath(
            $env:ProgramFiles
        )
    ).TrimEnd('\')

    #
    # Safety boundary.
    #
    if (
        $installDirectory -eq $programFiles -or
        -not $installDirectory.StartsWith(
            "$programFiles\",
            [System.StringComparison]::OrdinalIgnoreCase
        )
    ) {
        throw (
            "Refusing to remove unapproved directory " +
            "'$installDirectory'."
        )
    }

    #
    # Running processes.
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'Bulk Rename Utility', 'BulkRenameUtility' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'Bulk Rename Utility is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'Bulk Rename Utility processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    $rebootRequired = $false

    #
    # Registered uninstaller.
    #
    $installation = Get-ImageFactoryInstalledApplication `
        -Name 'Bulk Rename Utility' |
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
                        'Unable to parse the registered BRU ' +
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
                    "Registered BRU uninstaller was not found: " +
                    "'$uninstaller'."
                )
            }

            if ($arguments -notmatch '(?i)/silent|/verysilent') {
                $arguments = (
                    "$arguments /VERYSILENT " +
                    '/SUPPRESSMSGBOXES /NORESTART'
                ).Trim()
            }

            if ($PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Run registered BRU uninstaller'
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
    }

    #
    # Remove residual files.
    #
    if (
        (Test-Path -LiteralPath $installDirectory) -and
        $PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove remaining BRU application files'
        )
    ) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    #
    # Skip post-removal validation for WhatIf.
    #
    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    #
    # Verify removal.
    #
    if (
        -not $rebootRequired -and
        (Test-Path -LiteralPath $installDirectory)
    ) {
        throw (
            'Bulk Rename Utility installation directory remains.'
        )
    }

    $remainingProcesses = @(
        Get-Process `
            -Name 'Bulk Rename Utility', 'BulkRenameUtility' `
            -ErrorAction SilentlyContinue
    )

    if (
        -not $rebootRequired -and
        $remainingProcesses.Count -gt 0
    ) {
        throw (
            'One or more Bulk Rename Utility processes remain active.'
        )
    }

    $remainingInstallation = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'Bulk Rename Utility'
    )

    if (
        -not $rebootRequired -and
        $remainingInstallation.Count -gt 0
    ) {
        throw (
            'Bulk Rename Utility remains registered after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Bulk Rename Utility removal completed successfully.'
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
            'Bulk Rename Utility removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}