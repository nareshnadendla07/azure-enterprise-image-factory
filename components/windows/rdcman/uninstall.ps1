<#
.SYNOPSIS
Removes the portable RDCMan application.

.DESCRIPTION
Removes the RDCMan Public Desktop shortcut and managed application directory.

Running RDCMan processes are not terminated unless
-AllowProcessTermination is specified.

Supports -WhatIf and -Confirm.

.EXITCODES
0  Removed, not installed, or WhatIf completed.
1  Removal failed.
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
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
        -Message 'Starting RDCMan removal.'

    Assert-ImageFactoryAdministrator

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    $shortcutPath = [string](
        $component.Installation.ShortcutPath
    )

    #
    # Running process protection.
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'RDCMan' `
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
            'RDCMan is currently running. ' +
            "Process IDs: $processIds. Close RDCMan or use " +
            '-AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'RDCMan processes',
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
        (Test-Path `
            -LiteralPath $shortcutPath `
            -PathType Leaf) -and
        $PSCmdlet.ShouldProcess(
            $shortcutPath,
            'Remove RDCMan Public Desktop shortcut'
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
        (Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container) -and
        $PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove RDCMan application'
        )
    ) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    #
    # Important: do not verify deletion during WhatIf.
    #
    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    if (
        Test-Path `
            -LiteralPath $shortcutPath `
            -PathType Leaf
    ) {
        throw (
            "RDCMan shortcut remains after removal: '$shortcutPath'."
        )
    }

    if (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    ) {
        throw (
            "RDCMan application directory remains: '$installDirectory'."
        )
    }

    if ($AllowProcessTermination) {
        $remainingProcesses = @(
            Get-Process `
                -Name 'RDCMan' `
                -ErrorAction SilentlyContinue
        )

        if ($remainingProcesses.Count -gt 0) {
            throw (
                'RDCMan process remains active after removal.'
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'RDCMan removal completed successfully.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'RDCMan removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}