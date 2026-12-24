<#
.SYNOPSIS
Installs the approved TreeSize application.

.DESCRIPTION
Downloads and validates the approved TreeSize installer, retrieves the
installer password securely from Azure Key Vault, performs the silent
installation, validates the resulting installation and cleans temporary
installer files.

.EXITCODES
0     Installation succeeded or TreeSize is already compliant.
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
        -Message 'Starting TreeSize installation.'

    Assert-ImageFactoryAdministrator

    #
    # Existing compliant installation.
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
                -Message 'TreeSize is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw (
            'Storage account name was not supplied. ' +
            'Set STORAGEACCOUNT or provide -StorageAccountName.'
        )
    }

    if ([string]::IsNullOrWhiteSpace($KeyVaultName)) {
        throw (
            'Key Vault name was not supplied. ' +
            'Set KEYVAULTNAME or provide -KeyVaultName.'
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
    # Download + SHA-256 + signature validation.
    #
    $artifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package['Sha256'] `
        -ExpectedPublisher (
            $component.Package.ExpectedPublisher
        ) `
        -Force

    #
    # Retrieve TreeSize installer password.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Retrieving TreeSize installer password securely.'
        )

    $installerPassword = Get-AzKeyVaultSecret `
        -VaultName $KeyVaultName `
        -Name $component.Licensing.SecretName `
        -AsPlainText `
        -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace($installerPassword)) {
        throw 'TreeSize installer password is empty.'
    }

    try {
        $arguments = @(
            $component.Installation.InstallArguments
        )

        $arguments += (
            "/PASSWORD=$installerPassword"
        )

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Starting TreeSize silent installation.'

        $result = Invoke-ImageFactoryProcess `
            -FilePath $artifact.LocalPath `
            -ArgumentList $arguments `
            -SuccessExitCodes (
                $component.Installation.SuccessExitCodes
            ) `
            -RebootExitCodes (
                $component.Installation.RebootExitCodes
            )
    }
    finally {
        $installerPassword = $null
    }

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
    # Cleanup.
    #
    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'TreeSize installation completed successfully.'

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'TreeSize installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}