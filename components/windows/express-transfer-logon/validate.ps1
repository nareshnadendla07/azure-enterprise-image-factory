<#
.SYNOPSIS
Validates the Express Transfer logon configuration.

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
            'Starting Express Transfer logon validation.'
        )

    $runtimeDirectory = [string](
        $component.Installation.RuntimeDirectory
    )

    $scriptPath = Join-Path `
        $runtimeDirectory `
        $component.Installation.ScriptName

    $installerPath = Join-Path `
        $runtimeDirectory `
        $component.Installation.InstallerName

    #
    # Script validation.
    #
    if (-not (
        Test-Path `
            -LiteralPath $scriptPath `
            -PathType Leaf
    )) {
        throw (
            "ExpressFile.ps1 was not found: '$scriptPath'."
        )
    }

    if ((Get-Item -LiteralPath $scriptPath).Length -le 0) {
        throw 'ExpressFile.ps1 is empty.'
    }

    if ($component.Validation.RequireScriptHash) {
        Assert-ImageFactoryFileHash `
            -Path $scriptPath `
            -ExpectedSha256 (
                $component.Packages.Script.Sha256
            ) |
        Out-Null
    }

    #
    # Installer validation.
    #
    if (-not (
        Test-Path `
            -LiteralPath $installerPath `
            -PathType Leaf
    )) {
        throw (
            "Express Transfer installer was not found: " +
            "'$installerPath'."
        )
    }

    if ((Get-Item -LiteralPath $installerPath).Length -le 0) {
        throw 'Express Transfer installer is empty.'
    }

    if ($component.Validation.RequireInstallerHash) {
        Assert-ImageFactoryFileHash `
            -Path $installerPath `
            -ExpectedSha256 (
                $component.Packages.Installer.Sha256
            ) |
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

        #
        # Validate PowerShell executable.
        #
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

        #
        # Ensure our approved script is being executed.
        #
        if (
            [string]$action.Arguments -notlike
            "*$scriptPath*"
        ) {
            throw (
                'Scheduled task does not reference the approved ' +
                "ExpressFile.ps1 path '$scriptPath'."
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
                "Unexpected scheduled task principal " +
                "'$($task.Principal.GroupId)'."
            )
        }

        if (
            [string]$task.Principal.RunLevel -ne
            [string]$component.ScheduledTask.RunLevel
        ) {
            throw (
                "Unexpected scheduled task run level " +
                "'$($task.Principal.RunLevel)'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Express Transfer logon validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Express Transfer logon validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}