<#
.SYNOPSIS
Removes Beyond Compare 5.

.DESCRIPTION
Stops Beyond Compare processes only when explicitly permitted, runs the
registered uninstaller when available, removes remaining approved files
and File Explorer context-menu configuration, then verifies removal.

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
        -Message 'Starting Beyond Compare 5 removal.'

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
            "Refusing to remove unapproved installation directory " +
            "'$installDirectory'."
        )
    }

    #
    # Protect active sessions.
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'BCompare', 'BComp', 'BCompareHelper' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'Beyond Compare is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'Beyond Compare processes',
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
        -Name 'Beyond Compare 5' |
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
                $parts = $uninstallCommand.Split(
                    ' ',
                    2,
                    [System.StringSplitOptions]::RemoveEmptyEntries
                )

                $uninstaller = $parts[0].Trim('"')

                $arguments = if ($parts.Count -gt 1) {
                    $parts[1]
                }
                else {
                    ''
                }
            }

            if ($arguments -notmatch '(?i)/silent|/verysilent') {
                $arguments = (
                    "$arguments /SILENT /NORESTART"
                ).Trim()
            }

            if ($PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Run registered uninstaller'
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

    #
    # Remove residual files.
    #
    if (
        (Test-Path -LiteralPath $installDirectory) -and
        $PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove remaining Beyond Compare files'
        )
    ) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    #
    # Remove context menu.
    #
    $contextMenuPath = (
        $component.ContextMenu.RegistryPath
    )

    if (
        (Test-Path -LiteralPath $contextMenuPath) -and
        $PSCmdlet.ShouldProcess(
            $contextMenuPath,
            'Remove Beyond Compare context menu'
        )
    ) {
        Remove-Item `
            -LiteralPath $contextMenuPath `
            -Recurse `
            -Force `
            -ErrorAction Stop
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
    if (
        -not $rebootRequired -and
        (Test-Path -LiteralPath $installDirectory)
    ) {
        throw 'Beyond Compare application directory remains.'
    }

    if (
        -not $rebootRequired -and
        (Test-Path -LiteralPath $contextMenuPath)
    ) {
        throw 'Beyond Compare context-menu configuration remains.'
    }

    $remainingInstallation = (
        Get-ImageFactoryInstalledApplication `
            -Name 'Beyond Compare 5'
    )

    if (
        -not $rebootRequired -and
        $remainingInstallation
    ) {
        throw 'Beyond Compare remains registered after removal.'
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Beyond Compare 5 removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Beyond Compare 5 removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}