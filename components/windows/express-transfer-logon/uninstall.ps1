<#
.SYNOPSIS
Removes the Express Transfer logon installation configuration.

.DESCRIPTION
Removes the managed scheduled task and staged ExpressFile.ps1/installer
payloads.

This script does not remove Express Transfer installations that may already
exist in individual user profiles.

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
        -Message (
            'Starting Express Transfer logon configuration removal.'
        )

    Assert-ImageFactoryAdministrator

    $taskName = [string](
        $component.ScheduledTask.Name
    )

    $runtimeDirectory = [string](
        $component.Installation.RuntimeDirectory
    )

    #
    # Remove scheduled task.
    #
    $task = Get-ScheduledTask `
        -TaskName $taskName `
        -ErrorAction SilentlyContinue

    if (
        $task -and
        $PSCmdlet.ShouldProcess(
            $taskName,
            'Remove managed Express Transfer scheduled task'
        )
    ) {
        Unregister-ScheduledTask `
            -TaskName $taskName `
            -Confirm:$false `
            -ErrorAction Stop

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Removed scheduled task '$taskName'."
            )
    }

    #
    # Remove staged runtime files.
    #
    if (
        (Test-Path `
            -LiteralPath $runtimeDirectory `
            -PathType Container) -and
        $PSCmdlet.ShouldProcess(
            $runtimeDirectory,
            'Remove Express Transfer runtime files'
        )
    ) {
        Remove-Item `
            -LiteralPath $runtimeDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Removed runtime directory '$runtimeDirectory'."
            )
    }

    #
    # Skip post-removal validation under WhatIf.
    #
    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    #
    # Verify task removal.
    #
    if (
        Get-ScheduledTask `
            -TaskName $taskName `
            -ErrorAction SilentlyContinue
    ) {
        throw (
            "Scheduled task '$taskName' remains after removal."
        )
    }

    #
    # Verify runtime files removed.
    #
    if (
        Test-Path `
            -LiteralPath $runtimeDirectory
    ) {
        throw (
            "Express Transfer runtime directory remains: " +
            "'$runtimeDirectory'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Express Transfer logon configuration removed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Express Transfer logon configuration removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}