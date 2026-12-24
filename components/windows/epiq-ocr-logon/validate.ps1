<#
.SYNOPSIS
Validates the Epiq OCR logon configuration.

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
        -Message 'Starting Epiq OCR logon validation.'

    $runtimeDirectory = [string](
        $component.Installation.RuntimeDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $runtimeDirectory `
            -PathType Container
    )) {
        throw (
            "OCR runtime directory was not found: " +
            "'$runtimeDirectory'."
        )
    }

    foreach ($packageName in $component.Packages.Keys) {
        $package = $component.Packages[$packageName]

        $artifactPath = Join-Path `
            $runtimeDirectory `
            $package.BlobName

        if (-not (
            Test-Path `
                -LiteralPath $artifactPath `
                -PathType Leaf
        )) {
            throw (
                "Required OCR artifact was not found: '$artifactPath'."
            )
        }

        if ((Get-Item -LiteralPath $artifactPath).Length -le 0) {
            throw (
                "Required OCR artifact is empty: '$artifactPath'."
            )
        }

        if ($component.Validation.RequireArtifactHashes) {
            Assert-ImageFactoryFileHash `
                -Path $artifactPath `
                -ExpectedSha256 $package.Sha256 |
            Out-Null
        }
    }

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
                'Unexpected number of OCR scheduled task actions.'
            )
        }

        $controllerScriptPath = Join-Path `
            $runtimeDirectory `
            $component.Installation.ControllerScriptName

        $action = $task.Actions[0]

        if (
            [string]$action.Arguments -notlike
            "*$controllerScriptPath*"
        ) {
            throw (
                'OCR scheduled task does not reference the approved ' +
                "controller script '$controllerScriptPath'."
            )
        }

        $logonTriggers = @(
            $task.Triggers |
                Where-Object {
                    $_.CimClass.CimClassName -eq
                    'MSFT_TaskLogonTrigger'
                }
        )

        if ($logonTriggers.Count -eq 0) {
            throw (
                'OCR scheduled task does not contain an AtLogon trigger.'
            )
        }

        if (-not [string]::Equals(
            [string]$task.Principal.GroupId,
            [string]$component.ScheduledTask.PrincipalGroup,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected OCR task principal " +
                "'$($task.Principal.GroupId)'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Epiq OCR logon validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Epiq OCR logon validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}