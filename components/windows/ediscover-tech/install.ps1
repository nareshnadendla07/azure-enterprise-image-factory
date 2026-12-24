<#
.SYNOPSIS
Installs and configures eDiscoTECH.

.DESCRIPTION
Downloads the approved MSI and licence artifact, validates both,
installs eDiscoTECH, writes the required registry configuration,
copies the approved licence file, validates the installation and
cleans temporary files.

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
        -Message 'Starting eDiscoTECH installation.'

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
                -Message 'eDiscoTECH is already compliant.'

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
        (
            [string]::IsNullOrWhiteSpace(
                [string]$component.Package['Sha256']
            ) -or
            [string]::IsNullOrWhiteSpace(
                [string]$component.License.Sha256
            )
        )
    ) {
        throw (
            'One or more approved SHA-256 values are missing.'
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
    # Download MSI.
    #
    $installer = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package['Sha256'] `
        -Force

    #
    # Download licence.
    #
    $licence = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.License.Container `
        -BlobName $component.License.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.License.Sha256 `
        -Force

    #
    # Install MSI.
    #
    $result = Invoke-ImageFactoryMsiInstall `
        -Path $installer.LocalPath `
        -ArgumentList (
            $component.Installation.InstallArguments
        ) `
        -LogPath $component.Installation.MsiLogPath `
        -SuccessExitCodes (
            $component.Installation.SuccessExitCodes
        ) `
        -RebootExitCodes (
            $component.Installation.RebootExitCodes
        )

    #
    # Configure registry.
    #
    $registryPath = [string](
        $component.Configuration.RegistryPath
    )

    if (-not (
        Test-Path `
            -LiteralPath $registryPath
    )) {
        New-Item `
            -Path $registryPath `
            -Force |
        Out-Null
    }

    New-ItemProperty `
        -Path $registryPath `
        -Name $component.Configuration.RegistryName `
        -Value $component.Configuration.ServiceEndpoint `
        -PropertyType String `
        -Force |
    Out-Null

    #
    # Install licence file.
    #
    $licenseDestination = Join-Path `
        $component.Installation.InstallDirectory `
        $component.License.FileName

    if (-not (
        Test-Path `
            -LiteralPath $component.Installation.InstallDirectory `
            -PathType Container
    )) {
        throw (
            "eDiscoTECH installation directory was not found: " +
            "'$($component.Installation.InstallDirectory)'."
        )
    }

    Copy-Item `
        -LiteralPath $licence.LocalPath `
        -Destination $licenseDestination `
        -Force `
        -ErrorAction Stop

    Assert-ImageFactoryFileHash `
        -Path $licenseDestination `
        -ExpectedSha256 $component.License.Sha256 |
    Out-Null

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
        -Message 'eDiscoTECH installation completed successfully.'

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'eDiscoTECH installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}