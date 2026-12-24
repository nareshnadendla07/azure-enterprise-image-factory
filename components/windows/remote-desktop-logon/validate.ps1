<#
.SYNOPSIS
Validates the Remote Desktop logon configuration.

.DESCRIPTION
Validates the persistent RDP.ps1 file, approved SHA-256, scheduled task,
PowerShell action, script path, trigger and task principal.

.EXITCODES
0  Validation succeeded.
1  Validation failed.
#>

[CmdletBinding()]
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
            'Starting Remote Desktop logon configuration validation.'
        )

    $scriptPath = Join-Path `
        $component.Installation.ScriptDirectory `
        $component.Installation.ScriptName

    #
    # Script validation.
    #
    if (-not (
        Test-Path `
            -LiteralPath $scriptPath `
            -PathType Leaf
    )) {
        throw (
            "Managed RDP script was not found: '$scriptPath'."
        )
    }

    if ((Get-Item -LiteralPath $scriptPath).Length -le 0) {
        throw 'Managed RDP script is empty.'
    }

    if ($component.Validation.RequireScriptHash) {
        $expectedHash = [string]$component.Package['Sha256']
        if ([string]::IsNullOrWhiteSpace($expectedHash)) { throw 'Package.Sha256 is required for script hash validation.' }

        Assert-ImageFactoryFileHash `
            -Path $scriptPath `
            -ExpectedSha256 $expectedHash |
        Out-Null
    }

    #
    # Scheduled task validation.
    #
    if ($component.Validation.RequireTask) {
        $task = Get-ScheduledTask `
            -TaskName $component.ScheduledTask.Name `
            -ErrorAction SilentlyContinue

        if (-not $task) {
            throw (
                "Scheduled task '$($component.ScheduledTask.Name)' " +
                'was not found.'
            )
        }

        if ($task.Actions.Count -ne 1) {
            throw (
                'Unexpected number of scheduled task actions.'
            )
        }

        $action = $task.Actions[0]

        $expectedExecutable = (
            [System.IO.Path]::GetFullPath(
                $component.ScheduledTask.Execute
            )
        )

        $actualExecutable = (
            [System.IO.Path]::GetFullPath(
                $action.Execute
            )
        )

        if (-not [string]::Equals(
            $actualExecutable,
            $expectedExecutable,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Scheduled task executable is '$actualExecutable'; " +
                "expected '$expectedExecutable'."
            )
        }

        if (
            [string]$action.Arguments -notlike
            "*$scriptPath*"
        ) {
            throw (
                'Scheduled task does not reference the approved ' +
                "RDP script '$scriptPath'."
            )
        }

        #
        # Trigger validation.
        #
        $logonTrigger = @(
            $task.Triggers |
                Where-Object {
                    $_.CimClass.CimClassName -eq 'MSFT_TaskLogonTrigger'
                }
        )

        if ($logonTrigger.Count -eq 0) {
            throw (
                'Scheduled task does not contain an AtLogon trigger.'
            )
        }

        #
        # Principal validation.
        #
        if (-not [string]::Equals(
            [string]$task.Principal.GroupId,
            [string]$component.ScheduledTask.PrincipalGroup,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected scheduled task principal " +
                "'$($task.Principal.GroupId)'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Remote Desktop logon configuration validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Remote Desktop logon configuration validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}