<#
.SYNOPSIS
Installs and registers FileZilla Pro.

.EXITCODES
0     Installation succeeded or FileZilla Pro is already compliant.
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
        -Message 'Starting FileZilla Pro installation.'

    Assert-ImageFactoryAdministrator

    #
    # Skip when already compliant.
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
                -Message 'FileZilla Pro is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw (
            'Storage account name was not supplied.'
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
    # Download + hash + publisher validation.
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
    # Install FileZilla Pro.
    #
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
            "FileZilla Pro executable was not found: " +
            "'$executablePath'."
        )
    }

    #
    # Register FileZilla Pro.
    #
    if (
        $component.Registration.Enabled -and
        -not $SkipRegistration
    ) {
        if ([string]::IsNullOrWhiteSpace($KeyVaultName)) {
            throw (
                'Key Vault name is required when FileZilla Pro ' +
                'registration is enabled.'
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Retrieving FileZilla Pro registration key securely.'
            )

        $registrationKey = Get-AzKeyVaultSecret `
            -VaultName $KeyVaultName `
            -Name $component.Registration.SecretName `
            -AsPlainText `
            -ErrorAction Stop

        if ([string]::IsNullOrWhiteSpace($registrationKey)) {
            throw (
                'FileZilla Pro registration key is empty.'
            )
        }

        try {
            Invoke-ImageFactoryProcess `
                -FilePath $executablePath `
                -ArgumentList @(
                    '--register'
                    "--regkey=silent,$registrationKey"
                ) `
                -SuccessExitCodes @(0) |
            Out-Null
        }
        finally {
            $registrationKey = $null
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'FileZilla Pro registration completed.'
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

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'FileZilla Pro installation completed successfully.'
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
            'FileZilla Pro installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}