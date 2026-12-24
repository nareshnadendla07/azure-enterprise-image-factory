<#
.SYNOPSIS
Removes the Epiq OCR logon configuration.

.DESCRIPTION
Removes the managed Epiq OCR scheduled task and staged Epiq OCR runtime artifacts.

This does not attempt to remove Epiq OCR software or configuration that may have
already been deployed by the regional Epiq OCR scripts.

Supports -WhatIf and -Confirm.

.EXITCODES
0  Removed, already absent, or WhatIf completed.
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
        -Message 'Starting Epiq OCR logon configuration removal.'

    Assert-ImageFactoryAdministrator

    $taskName = [string](
        $component.ScheduledTask.Name
    )

    $runtimeDirectory = [string](
        $component.Installation.RuntimeDirectory
    )

    $task = Get-ScheduledTask `
        -TaskName $taskName `
        -ErrorAction SilentlyContinue

    if (
        $task -and
        $PSCmdlet.ShouldProcess(
            $taskName,
            'Remove managed OCR scheduled task'
        )
    ) {
        Unregister-ScheduledTask `
            -TaskName $taskName `
            -Confirm:$false `
            -ErrorAction Stop
    }

    if (
        (Test-Path `
            -LiteralPath $runtimeDirectory `
            -PathType Container) -and
        $PSCmdlet.ShouldProcess(
            $runtimeDirectory,
            'Remove managed OCR runtime artifacts'
        )
    ) {
        Remove-Item `
            -LiteralPath $runtimeDirectory `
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

    if (
        Get-ScheduledTask `
            -TaskName $taskName `
            -ErrorAction SilentlyContinue
    ) {
        throw (
            "OCR scheduled task '$taskName' remains after removal."
        )
    }

    if (Test-Path -LiteralPath $runtimeDirectory) {
        throw (
            "OCR runtime directory remains: '$runtimeDirectory'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Epiq OCR logon configuration removed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Epiq OCR logon configuration removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}