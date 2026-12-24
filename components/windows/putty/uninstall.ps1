<#
.SYNOPSIS
Removes PuTTY.

.DESCRIPTION
Removes the MSI-installed PuTTY application and the Public Desktop shortcut.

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
        -Message 'Starting PuTTY removal.'

    Assert-ImageFactoryAdministrator

    $runningProcesses = @(
        Get-Process `
            -Name 'putty' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'PuTTY is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'PuTTY processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'PuTTY is not installed.'

        exit 0
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
        $productCode = [string](
            $installation.ProductCode
        )

        if (
            [string]::IsNullOrWhiteSpace($productCode) -or
            $productCode -notmatch
            '^\{[0-9A-Fa-f-]{36}\}$'
        ) {
            throw (
                "A valid MSI product code was not found for " +
                "'$($installation.DisplayName)'."
            )
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall PuTTY'
        )) {
            $result = Invoke-ImageFactoryMsiUninstall `
                -ProductCode $productCode `
                -LogPath (
                    'C:\ProgramData\ImageFactory\Logs\' +
                    'putty-msi-uninstall.log'
                )

            if ($result.RebootRequired) {
                $rebootRequired = $true
            }
        }
    }

    $shortcutPath = [string](
        $component.Installation.ShortcutPath
    )

    if (
        (Test-Path `
            -LiteralPath $shortcutPath `
            -PathType Leaf) -and
        $PSCmdlet.ShouldProcess(
            $shortcutPath,
            'Remove PuTTY Public Desktop shortcut'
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

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw (
            'PuTTY remains registered after removal.'
        )
    }

    if (
        Test-Path `
            -LiteralPath $shortcutPath `
            -PathType Leaf
    ) {
        throw (
            "PuTTY shortcut remains after removal: '$shortcutPath'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'PuTTY removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'PuTTY removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}