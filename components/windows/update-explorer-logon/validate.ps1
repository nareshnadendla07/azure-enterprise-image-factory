<#
.SYNOPSIS
Validates the Update Explorer logon configuration.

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
            'Starting Update Explorer logon configuration validation.'
        )

    $scriptPath = Join-Path `
        $component.Installation.ScriptDirectory `
        $component.Installation.ScriptName

    #
    # Script.
    #
    if (-not (
        Test-Path `
            -LiteralPath $scriptPath `
            -PathType Leaf
    )) {
        throw (
            "Managed UpdateExplorer script was not found: '$scriptPath'."
        )
    }

    $scriptFile = Get-Item `
        -LiteralPath $scriptPath `
        -ErrorAction Stop

    if ($scriptFile.Length -le 0) {
        throw 'Managed UpdateExplorer script is empty.'
    }

    if ($component.Validation.RequireScriptHash) {
        Assert-ImageFactoryFileHash `
            -Path $scriptPath `
            -ExpectedSha256 $component.Package['Sha256'] |
        Out-Null
    }

    #
    # Scheduled task.
    #
    if ($component.Validation.RequireTask) {
        $taskName = [string](
            $component.ScheduledTask.Name
        )

        $task = Get-ScheduledTask `
            -TaskName $taskName `
            -ErrorAction SilentlyContinue

        if (-not $task) {
            throw (
                "Scheduled task '$taskName' was not found."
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
                "UpdateExplorer script '$scriptPath'."
            )
        }

        #
        # AtLogon trigger.
        #
        $logonTriggers = @(
            $task.Triggers |
                Where-Object {
                    $_.CimClass.CimClassName -eq
                    'MSFT_TaskLogonTrigger'
                }
        )

        if ($logonTriggers.Count -eq 0) {
            throw (
                'Scheduled task does not contain an AtLogon trigger.'
            )
        }

        #
        # Principal.
        #
        if (-not [string]::Equals(
            [string]$task.Principal.GroupId,
            [string]$component.ScheduledTask.PrincipalGroup,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected task principal " +
                "'$($task.Principal.GroupId)'."
            )
        }

        if (
            [string]$task.Principal.RunLevel -ne
            [string]$component.ScheduledTask.RunLevel
        ) {
            throw (
                "Unexpected task run level " +
                "'$($task.Principal.RunLevel)'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Update Explorer logon configuration validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Update Explorer logon configuration validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}