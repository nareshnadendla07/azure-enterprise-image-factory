<#
.SYNOPSIS
Removes shortcuts managed by the desktop-shortcuts component.

.DESCRIPTION
Removes only the Public Desktop shortcuts defined in component.psd1.

Supports -WhatIf and -Confirm.

.EXITCODES
0  Removal succeeded, shortcuts were absent, or WhatIf completed.
1  Removal or verification failed.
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
    )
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
        -Message 'Starting Public Desktop shortcut removal.'

    Assert-ImageFactoryAdministrator

    $publicDesktop = [Environment]::GetFolderPath(
        [Environment+SpecialFolder]::CommonDesktopDirectory
    )

    foreach (
        $definition in
        @($component.Configuration.Shortcuts)
    ) {
        $shortcutPath = Join-Path `
            $publicDesktop `
            "$($definition.Name).lnk"

        if (-not (
            Test-Path `
                -LiteralPath $shortcutPath `
                -PathType Leaf
        )) {
            continue
        }

        if ($PSCmdlet.ShouldProcess(
            $shortcutPath,
            'Remove managed Public Desktop shortcut'
        )) {
            Remove-Item `
                -LiteralPath $shortcutPath `
                -Force `
                -ErrorAction Stop

            Write-ImageFactoryLog `
                -Level INFO `
                -Message "Removed shortcut '$shortcutPath'."
        }
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    $remaining = @()

    foreach (
        $definition in
        @($component.Configuration.Shortcuts)
    ) {
        $shortcutPath = Join-Path `
            $publicDesktop `
            "$($definition.Name).lnk"

        if (
            Test-Path `
                -LiteralPath $shortcutPath `
                -PathType Leaf
        ) {
            $remaining += $shortcutPath
        }
    }

    if ($remaining.Count -gt 0) {
        throw (
            'Managed shortcuts remain after removal: ' +
            ($remaining -join ', ')
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Managed Public Desktop shortcuts removed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Desktop shortcut removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}