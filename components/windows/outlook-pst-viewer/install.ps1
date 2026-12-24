<#
.SYNOPSIS
Installs the approved Outlook PST Viewer application.

.EXITCODES
0     Installation succeeded or existing installation is compliant.
3010  Installation succeeded and reboot is required.
1     Installation or validation failed.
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
        -Message 'Starting Outlook PST Viewer installation.'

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
                -Message 'Outlook PST Viewer is already compliant.'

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
            'Package SHA-256 has not been approved. ' +
            'Run Update-ImageFactoryComponentPackage first.'
        )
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

    $artifactParameters = @{
        StorageAccountName   = $StorageAccountName
        ContainerName        = $component.Package.Container
        BlobName             = $component.Package.BlobName
        DestinationDirectory = $component.Installation.WorkingDirectory
        ExpectedSha256       = $component.Package['Sha256']
        Force                = $true
    }

    if (-not [string]::IsNullOrWhiteSpace(
        [string]$component.Package.ExpectedPublisher
    )) {
        $artifactParameters.ExpectedPublisher = (
            $component.Package.ExpectedPublisher
        )
    }

    $artifact = Get-ImageFactoryArtifact `
        @artifactParameters

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Outlook PST Viewer silent installation.'

    $result = Invoke-ImageFactoryProcess `
        -FilePath $artifact.LocalPath `
        -ArgumentList (
            $component.Installation.InstallArguments
        ) `
        -SuccessExitCodes (
            $component.Installation.SuccessExitCodes
        ) `
        -RebootExitCodes (
            $component.Installation.RebootExitCodes
        )

    #
    # Some installers launch the application after setup.
    #
    foreach (
        $processName in
        @($component.Installation.ProcessNamesToCloseAfterInstall)
    ) {
        $processes = @(
            Get-Process `
                -Name $processName `
                -ErrorAction SilentlyContinue
        )

        if ($processes.Count -gt 0) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "Closing post-install process '$processName'."
                )

            $processes |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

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
        -Message (
            'Outlook PST Viewer installation completed successfully.'
        )

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Outlook PST Viewer installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}