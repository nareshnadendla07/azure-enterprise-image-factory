<#
.SYNOPSIS
Installs Microsoft Edge WebView2 Runtime and TechSmith Snagit 2024.

.EXITCODES
0     Installation succeeded or Snagit is already compliant.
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
    [ValidateNotNullOrEmpty()]
    [string]$KeyVaultName = $env:KEYVAULTNAME,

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
        -Message 'Starting Snagit 2024 installation.'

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
                -Message 'Snagit 2024 is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw 'Storage account name was not supplied.'
    }

    if ([string]::IsNullOrWhiteSpace($KeyVaultName)) {
        throw 'Key Vault name was not supplied.'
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

    #
    # Download WebView2.
    #
    $webViewPackage = $component.Packages.WebView2

    $webViewArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $webViewPackage.Container `
        -BlobName $webViewPackage.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $webViewPackage.Sha256 `
        -ExpectedPublisher $webViewPackage.ExpectedPublisher `
        -Force

    #
    # Download Snagit MSI.
    #
    $snagitPackage = $component.Packages.Snagit

    $snagitArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $snagitPackage.Container `
        -BlobName $snagitPackage.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $snagitPackage.Sha256 `
        -ExpectedPublisher $snagitPackage.ExpectedPublisher `
        -Force

    #
    # Install WebView2 Runtime.
    #
    Invoke-ImageFactoryProcess `
        -FilePath $webViewArtifact.LocalPath `
        -ArgumentList (
            $component.Installation.WebView2Arguments
        ) `
        -SuccessExitCodes @(0) `
        -RebootExitCodes @(3010) |
    Out-Null

    #
    # Retrieve Snagit licence from Key Vault.
    #
    $licenseKey = Get-AzKeyVaultSecret `
        -VaultName $KeyVaultName `
        -Name $component.Licensing.SecretName `
        -AsPlainText `
        -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace($licenseKey)) {
        throw 'Snagit licence key is empty.'
    }

    try {
        $snagitArguments = @(
            $component.Installation.SnagitArguments
        )

        $snagitArguments += (
            "$($component.Licensing.MsiProperty)=$licenseKey"
        )

        #
        # Install Snagit.
        #
        $result = Invoke-ImageFactoryMsiInstall `
            -Path $snagitArtifact.LocalPath `
            -ArgumentList $snagitArguments `
            -LogPath (
                $component.Installation.SnagitMsiLogPath
            ) `
            -SuccessExitCodes (
                $component.Installation.SuccessExitCodes
            ) `
            -RebootExitCodes (
                $component.Installation.RebootExitCodes
            )
    }
    finally {
        $licenseKey = $null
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
        -Message 'Snagit 2024 installation completed successfully.'

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Snagit 2024 installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}