<#
.SYNOPSIS
Installs the Remote Desktop logon configuration.

.DESCRIPTION
Downloads and validates the approved RDP.ps1 script, stages it in a
persistent Image Factory scripts directory, creates the managed scheduled
task, and validates the resulting configuration.

.EXITCODES
0  Installation succeeded or configuration is already compliant.
1  Installation or validation failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    ),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$StorageAccountName = $env:STORAGEACCOUNT,

    [Parameter()]
    [string]$ManagedIdentityClientId,

    [Parameter()]
    [switch]$KeepInstallationFiles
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
            'Starting Remote Desktop logon configuration.'
        )

    Assert-ImageFactoryAdministrator

    #
    # Existing compliant configuration.
    #
    if ($component.Behaviour.ValidateBeforeInstall) {
        $isCompliant = Test-ImageFactoryComponentCompliance `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters @{
                ManifestPath = $ManifestPath
            }

        if ($isCompliant) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    'Remote Desktop logon configuration is already compliant.'
                )

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw (
            'Storage account name was not supplied. ' +
            'Set STORAGEACCOUNT or provide -StorageAccountName.'
        )
    }

    if (
        $component.Behaviour.FailOnMissingHash -and
        [string]::IsNullOrWhiteSpace(
            [string]$component.Package['Sha256']
        )
    ) {
        throw (
            'RDP.ps1 SHA-256 has not been approved. ' +
            'Run Update-ImageFactoryComponentPackage first.'
        )
    }

    #
    # Azure authentication.
    #
    if ([string]::IsNullOrWhiteSpace($ManagedIdentityClientId)) {
        Connect-ImageFactoryAzure |
            Out-Null
    }
    else {
        Connect-ImageFactoryAzure `
            -AccountId $ManagedIdentityClientId |
        Out-Null
    }

    #
    # Download + hash validation.
    #
    $artifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package['Sha256'] `
        -Force

    #
    # Copy script to permanent location.
    #
    $scriptDirectory = [string](
        $component.Installation.ScriptDirectory
    )

    New-Item `
        -Path $scriptDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    $scriptPath = Join-Path `
        $scriptDirectory `
        $component.Installation.ScriptName

    Copy-Item `
        -LiteralPath $artifact.LocalPath `
        -Destination $scriptPath `
        -Force `
        -ErrorAction Stop

    #
    # Validate the permanent copy.
    #
    Assert-ImageFactoryFileHash `
        -Path $scriptPath `
        -ExpectedSha256 $component.Package['Sha256'] |
    Out-Null

    #
    # Build scheduled task action.
    #
    $taskArguments = @(
        $component.ScheduledTask.Arguments
        '-File'
        "`"$scriptPath`""
    ) -join ' '

    $action = New-ScheduledTaskAction `
        -Execute $component.ScheduledTask.Execute `
        -Argument $taskArguments

    #
    # Logon trigger.
    #
    $trigger = New-ScheduledTaskTrigger `
        -AtLogOn

    #
    # Principal.
    #
    $principal = New-ScheduledTaskPrincipal `
        -GroupId $component.ScheduledTask.PrincipalGroup `
        -RunLevel $component.ScheduledTask.RunLevel

    #
    # Settings.
    #
    $settings = New-ScheduledTaskSettingsSet `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable

    #
    # Create or replace managed task.
    #
    Register-ScheduledTask `
        -TaskName $component.ScheduledTask.Name `
        -Action $action `
        -Trigger $trigger `
        -Principal $principal `
        -Settings $settings `
        -Force `
        -ErrorAction Stop |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Scheduled task '$($component.ScheduledTask.Name)' created."
        )

    #
    # Validate.
    #
    if ($component.Behaviour.ValidateAfterInstall) {
        Invoke-ImageFactoryValidation `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters @{
                ManifestPath = $ManifestPath
            } |
        Out-Null
    }

    #
    # Remove downloaded working copy.
    # Permanent RDP.ps1 remains under ScriptDirectory.
    #
    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Remote Desktop logon configuration completed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Remote Desktop logon configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}