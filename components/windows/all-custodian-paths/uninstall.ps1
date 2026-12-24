<#
.SYNOPSIS
Removes the All Custodian Paths portable application.

.EXITCODES
0  Application removed, not installed, or WhatIf completed.
1  Removal failed.
#>

[CmdletBinding(SupportsShouldProcess)]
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

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    $shortcutPath = [string](
        $component.Installation.ShortcutPath
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting All Custodian Paths removal.'

    Assert-ImageFactoryAdministrator

    $applicationExists = Test-Path `
        -LiteralPath $installDirectory `
        -PathType Container

    $shortcutExists = Test-Path `
        -LiteralPath $shortcutPath `
        -PathType Leaf

    if (-not $applicationExists -and -not $shortcutExists) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'All Custodian Paths is not installed. ' +
                'No action is required.'
            )

        exit 0
    }

    #
    # Protect active application.
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'AllCustodianPaths' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'All Custodian Paths is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'All Custodian Paths processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    #
    # Remove shortcut.
    #
    if (
        (Test-Path -LiteralPath $shortcutPath) -and
        $PSCmdlet.ShouldProcess(
            $shortcutPath,
            'Remove public desktop shortcut'
        )
    ) {
        Remove-Item `
            -LiteralPath $shortcutPath `
            -Force `
            -ErrorAction Stop
    }

    #
    # Remove portable application.
    #
    if (
        (Test-Path -LiteralPath $installDirectory) -and
        $PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove application directory'
        )
    ) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    #
    # Don't verify removal under -WhatIf.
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
    if (Test-Path -LiteralPath $shortcutPath) {
        throw (
            "Shortcut remains after removal: '$shortcutPath'."
        )
    }

    if (Test-Path -LiteralPath $installDirectory) {
        throw (
            "Application directory remains after removal: " +
            "'$installDirectory'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'All Custodian Paths was removed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'All Custodian Paths removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}