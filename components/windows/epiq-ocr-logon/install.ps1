<#
.SYNOPSIS
Configures the Epiq OCR logon installation workflow.

.DESCRIPTION
Downloads and validates the approved AU and UK Epiq OCR packages and associated
PowerShell scripts, stages them in a persistent runtime directory, creates
the Epiq OCR AtLogon scheduled task and validates the resulting configuration.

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
        -Message 'Starting Epiq OCR logon configuration.'

    Assert-ImageFactoryAdministrator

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
                -Message 'Epiq OCR logon configuration is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw (
            'Storage account name was not supplied. ' +
            'Set STORAGEACCOUNT or provide -StorageAccountName.'
        )
    }

    if ($component.Behaviour.FailOnMissingHash) {
        foreach ($packageName in $component.Packages.Keys) {
            if ([string]::IsNullOrWhiteSpace(
                [string]$component.Packages[$packageName].Sha256
            )) {
                throw (
                    "Approved SHA-256 is missing for package " +
                    "'$packageName'."
                )
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($ManagedIdentityClientId)) {
        Connect-ImageFactoryAzure |
            Out-Null
    }
    else {
        Connect-ImageFactoryAzure `
            -AccountId $ManagedIdentityClientId |
        Out-Null
    }

    $runtimeDirectory = [string](
        $component.Installation.RuntimeDirectory
    )

    New-Item `
        -Path $runtimeDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    foreach ($packageName in $component.Packages.Keys) {
        $package = $component.Packages[$packageName]

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Downloading OCR artifact '$($package.BlobName)'."
            )

        $artifact = Get-ImageFactoryArtifact `
            -StorageAccountName $StorageAccountName `
            -ContainerName $package.Container `
            -BlobName $package.BlobName `
            -DestinationDirectory (
                $component.Installation.WorkingDirectory
            ) `
            -ExpectedSha256 $package.Sha256 `
            -Force

        $destinationPath = Join-Path `
            $runtimeDirectory `
            $package.BlobName

        Copy-Item `
            -LiteralPath $artifact.LocalPath `
            -Destination $destinationPath `
            -Force `
            -ErrorAction Stop

        Assert-ImageFactoryFileHash `
            -Path $destinationPath `
            -ExpectedSha256 $package.Sha256 |
        Out-Null
    }

    $controllerScriptPath = Join-Path `
        $runtimeDirectory `
        $component.Installation.ControllerScriptName

    if (-not (
        Test-Path `
            -LiteralPath $controllerScriptPath `
            -PathType Leaf
    )) {
        throw (
            "OCR controller script was not found: " +
            "'$controllerScriptPath'."
        )
    }

    $taskArguments = @(
        $component.ScheduledTask.Arguments
        '-File'
        "`"$controllerScriptPath`""
    ) -join ' '

    $action = New-ScheduledTaskAction `
        -Execute $component.ScheduledTask.Execute `
        -Argument $taskArguments

    $trigger = New-ScheduledTaskTrigger `
        -AtLogOn

    $principal = New-ScheduledTaskPrincipal `
        -GroupId $component.ScheduledTask.PrincipalGroup `
        -RunLevel $component.ScheduledTask.RunLevel

    $settings = New-ScheduledTaskSettingsSet `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable

    Register-ScheduledTask `
        -TaskName $component.ScheduledTask.Name `
        -Action $action `
        -Trigger $trigger `
        -Principal $principal `
        -Settings $settings `
        -Force `
        -ErrorAction Stop |
    Out-Null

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

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Epiq OCR logon configuration completed successfully.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Epiq OCR logon configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}