<#
.SYNOPSIS
Installs the approved Bulk Rename Utility application.

.DESCRIPTION
Downloads and validates the approved installer, installs Bulk Rename Utility,
optionally applies registration from Azure Key Vault, validates the
installation, and removes temporary installer content.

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
    [ValidateNotNullOrEmpty()]
    [string]$KeyVaultName = $env:KEYVAULTNAME,

    [Parameter()]
    [string]$ManagedIdentityClientId,

    [Parameter()]
    [switch]$SkipRegistration,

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
        -Message 'Starting Bulk Rename Utility installation.'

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
                -Message (
                    'Bulk Rename Utility is already compliant.'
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
    # Download + hash + signature validation.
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
    # Install.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Bulk Rename Utility silent installation.'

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

    $executablePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Installation.ExecutableName

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "Bulk Rename Utility executable was not found: " +
            "'$executablePath'."
        )
    }

    #
    # Optional commercial registration.
    #
    if (
        $component.Registration.Enabled -and
        -not $SkipRegistration
    ) {
        if ([string]::IsNullOrWhiteSpace($KeyVaultName)) {
            throw (
                'Key Vault name is required when BRU registration ' +
                'is enabled.'
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Retrieving Bulk Rename Utility registration securely.'
            )

        $registrationValue = Get-AzKeyVaultSecret `
            -VaultName $KeyVaultName `
            -Name $component.Registration.SecretName `
            -AsPlainText `
            -ErrorAction Stop

        if ([string]::IsNullOrWhiteSpace($registrationValue)) {
            throw (
                'Bulk Rename Utility registration secret is empty.'
            )
        }

        try {
            $registrationResult = Invoke-ImageFactoryProcess `
                -FilePath $executablePath `
                -ArgumentList @(
                    "/writeregkey:`"$registrationValue`""
                ) `
                -SuccessExitCodes @(0)

            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    'Bulk Rename Utility registration completed.'
                )
        }
        finally {
            $registrationValue = $null
        }
    }

    #
    # Post-install validation.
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

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Bulk Rename Utility installation completed successfully.'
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
            'Bulk Rename Utility installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}