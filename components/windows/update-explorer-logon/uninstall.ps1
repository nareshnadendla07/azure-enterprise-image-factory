<#
.SYNOPSIS
Removes the Update Explorer logon configuration.

.DESCRIPTION
Removes only the managed UpdateExplorer scheduled task and script.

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
            'Starting Update Explorer logon configuration removal.'
        )

    Assert-ImageFactoryAdministrator

    $taskName = [string](
        $component.ScheduledTask.Name
    )

    $scriptPath = Join-Path `
        $component.Installation.ScriptDirectory `
        $component.Installation.ScriptName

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
            'Remove managed scheduled task'
        )
    ) {
        Unregister-ScheduledTask `
            -TaskName $taskName `
            -Confirm:$false `
            -ErrorAction Stop

        Write-ImageFactoryLog `
            -Level INFO `
            -Message "Removed scheduled task '$taskName'."
    }

    #
    # Remove managed script.
    #
    if (
        (Test-Path -LiteralPath $scriptPath) -and
        $PSCmdlet.ShouldProcess(
            $scriptPath,
            'Remove managed UpdateExplorer script'
        )
    ) {
        Remove-Item `
            -LiteralPath $scriptPath `
            -Force `
            -ErrorAction Stop
    }

    #
    # Remove empty script directory.
    #
    $scriptDirectory = [string](
        $component.Installation.ScriptDirectory
    )

    if (
        (Test-Path `
            -LiteralPath $scriptDirectory `
            -PathType Container) -and
        -not (
            Get-ChildItem `
                -LiteralPath $scriptDirectory `
                -Force `
                -ErrorAction SilentlyContinue
        ) -and
        $PSCmdlet.ShouldProcess(
            $scriptDirectory,
            'Remove empty managed script directory'
        )
    ) {
        Remove-Item `
            -LiteralPath $scriptDirectory `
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
    # Verify removal.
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

    if (Test-Path -LiteralPath $scriptPath) {
        throw (
            "Managed UpdateExplorer script remains: '$scriptPath'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Update Explorer logon configuration removed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Update Explorer logon configuration removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}