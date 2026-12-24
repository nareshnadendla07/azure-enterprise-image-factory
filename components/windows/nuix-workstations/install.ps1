<#
.SYNOPSIS
Installs the approved Nuix workstation versions and Nuix Engine.

.EXITCODES
0     Installation succeeded or all Nuix components are already compliant.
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
        -Message 'Starting Nuix workstation installation.'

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
                -Message 'All approved Nuix components are already compliant.'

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
    # Ensure every approved artifact has a hash.
    #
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
    # Download approved workstation MSI packages.
    #
    $artifacts = @{}

    foreach ($workstation in @(
        $component.Installation.Workstations
    )) {
        $package = $component.Packages[$workstation.Id]

        $artifact = Get-ImageFactoryArtifact `
            -StorageAccountName $StorageAccountName `
            -ContainerName $package.Container `
            -BlobName $package.BlobName `
            -DestinationDirectory (
                $component.Installation.WorkingDirectory
            ) `
            -ExpectedSha256 $package.Sha256 `
            -ExpectedPublisher $package.ExpectedPublisher `
            -Force

        $artifacts[$workstation.Id] = $artifact
    }

    #
    # Download Nuix Engine ZIP.
    #
    $enginePackage = $component.Packages.Engine910

    $engineArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $enginePackage.Container `
        -BlobName $enginePackage.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $enginePackage.Sha256 `
        -Force

    #
    # Deploy Nuix Engine.
    #
    $engineDirectory = [string](
        $component.Installation.EngineDirectory
    )

    if (Test-Path -LiteralPath $engineDirectory) {
        Remove-Item `
            -LiteralPath $engineDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    New-Item `
        -Path $engineDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Extracting Nuix Engine to '$engineDirectory'."
        )

    Expand-Archive `
        -LiteralPath $engineArtifact.LocalPath `
        -DestinationPath $engineDirectory `
        -Force `
        -ErrorAction Stop

    #
    # Install each approved Nuix workstation.
    #
    $rebootRequired = $false

    foreach ($workstation in @(
        $component.Installation.Workstations
    )) {
        $artifact = $artifacts[$workstation.Id]

        $logPath = Join-Path `
            $component.Installation.MsiLogDirectory `
            (
                "$($workstation.Id.ToLowerInvariant())-" +
                'install.log'
            )

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Installing '$($workstation.DisplayName)'."
            )

        $result = Invoke-ImageFactoryMsiInstall `
            -Path $artifact.LocalPath `
            -ArgumentList @() `
            -LogPath $logPath `
            -SuccessExitCodes (
                $component.Installation.SuccessExitCodes
            ) `
            -RebootExitCodes (
                $component.Installation.RebootExitCodes
            )

        if ($result.RebootRequired) {
            $rebootRequired = $true
        }
    }

    #
    # Validate all versions + Engine.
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
            'Nuix workstation installation completed successfully.'
        )

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix workstation installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}