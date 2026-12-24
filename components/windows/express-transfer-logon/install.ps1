<#
.SYNOPSIS
Configures the Express Transfer logon installation.

.DESCRIPTION
Downloads and validates the approved Express Transfer installer and
PowerShell installation script, stages both in a persistent runtime
directory, creates the managed AtLogon scheduled task and validates
the resulting configuration.

.EXITCODES
0  Configuration succeeded or is already compliant.
1  Configuration or validation failed.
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
            'Starting Express Transfer logon configuration.'
        )

    Assert-ImageFactoryAdministrator

    #
    # Already compliant?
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
                    'Express Transfer logon configuration is ' +
                    'already compliant.'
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

    #
    # Require approved hashes for both artifacts.
    #
    if ($component.Behaviour.FailOnMissingHash) {
        foreach ($packageName in $component.Packages.Keys) {
            if ([string]::IsNullOrWhiteSpace(
                [string]$component.Packages[$packageName].Sha256
            )) {
                throw (
                    "Approved SHA-256 is missing for " +
                    "'$packageName'."
                )
            }
        }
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
    # Download Express Transfer installer.
    #
    $installerPackage = $component.Packages.Installer

    $installerArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $installerPackage.Container `
        -BlobName $installerPackage.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $installerPackage.Sha256 `
        -Force

    #
    # Download ExpressFile.ps1.
    #
    $scriptPackage = $component.Packages.Script

    $scriptArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $scriptPackage.Container `
        -BlobName $scriptPackage.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $scriptPackage.Sha256 `
        -Force

    #
    # Persistent runtime directory.
    #
    $runtimeDirectory = [string](
        $component.Installation.RuntimeDirectory
    )

    New-Item `
        -Path $runtimeDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    $installerPath = Join-Path `
        $runtimeDirectory `
        $component.Installation.InstallerName

    $scriptPath = Join-Path `
        $runtimeDirectory `
        $component.Installation.ScriptName

    #
    # Stage approved artifacts.
    #
    Copy-Item `
        -LiteralPath $installerArtifact.LocalPath `
        -Destination $installerPath `
        -Force `
        -ErrorAction Stop

    Copy-Item `
        -LiteralPath $scriptArtifact.LocalPath `
        -Destination $scriptPath `
        -Force `
        -ErrorAction Stop

    #
    # Validate persistent copies.
    #
    Assert-ImageFactoryFileHash `
        -Path $installerPath `
        -ExpectedSha256 $installerPackage.Sha256 |
    Out-Null

    Assert-ImageFactoryFileHash `
        -Path $scriptPath `
        -ExpectedSha256 $scriptPackage.Sha256 |
    Out-Null

    #
    # Scheduled task action.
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
    # AtLogon trigger.
    #
    $trigger = New-ScheduledTaskTrigger `
        -AtLogOn

    #
    # Principal.
    #
    $principal = New-ScheduledTaskPrincipal `
        -GroupId (
            $component.ScheduledTask.PrincipalGroup
        ) `
        -RunLevel (
            $component.ScheduledTask.RunLevel
        )

    #
    # Settings.
    #
    $settings = New-ScheduledTaskSettingsSet `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable

    #
    # Create or replace task.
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
            "Scheduled task " +
            "'$($component.ScheduledTask.Name)' created."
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
    # Delete only temporary download directory.
    #
    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Express Transfer logon configuration completed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Express Transfer logon configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}