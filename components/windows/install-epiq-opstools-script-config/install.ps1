<#
.SYNOPSIS
Installs the approved Epiq Nuix Ops Tools packages.

.DESCRIPTION
Downloads and validates the approved Nuix configuration and Ops Tools ZIP
packages, extracts them into temporary working directories, deploys the
Nuix content under ProgramData and Ops Tools under Program Files, validates
the resulting installation and removes temporary package content.

.EXITCODES
0  Installation succeeded or existing content is compliant.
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
        -Message 'Starting Epiq Nuix Ops Tools installation.'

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
                -Message 'Epiq Nuix Ops Tools are already compliant.'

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
                [string]$component.OpsToolsPackage.Sha256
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
    # Download Nuix ProgramData package.
    #
    $nuixArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package['Sha256'] `
        -Force

    #
    # Download Program Files Ops Tools package.
    #
    $opsArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.OpsToolsPackage.Container `
        -BlobName $component.OpsToolsPackage.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 (
            $component.OpsToolsPackage.Sha256
        ) `
        -Force

    #
    # Prepare clean extraction directories.
    #
    foreach ($directory in @(
        $component.Installation.NuixExtractionDirectory
        $component.Installation.OpsToolsExtractionDirectory
    )) {
        if (Test-Path -LiteralPath $directory) {
            Remove-Item `
                -LiteralPath $directory `
                -Recurse `
                -Force `
                -ErrorAction Stop
        }

        New-Item `
            -Path $directory `
            -ItemType Directory `
            -Force |
        Out-Null
    }

    #
    # Extract Nuix package.
    #
    Expand-Archive `
        -LiteralPath $nuixArtifact.LocalPath `
        -DestinationPath (
            $component.Installation.NuixExtractionDirectory
        ) `
        -Force `
        -ErrorAction Stop

    $nuixSource = Join-Path `
        $component.Installation.NuixExtractionDirectory `
        $component.Installation.NuixSourceFolder

    if (-not (
        Test-Path `
            -LiteralPath $nuixSource `
            -PathType Container
    )) {
        throw (
            "Expected Nuix source directory was not found: " +
            "'$nuixSource'."
        )
    }

    #
    # Replace ProgramData\Nuix.
    #
    $nuixDestination = [string](
        $component.Installation.NuixDestination
    )

    if (Test-Path -LiteralPath $nuixDestination) {
        Remove-Item `
            -LiteralPath $nuixDestination `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    Move-Item `
        -LiteralPath $nuixSource `
        -Destination $nuixDestination `
        -Force `
        -ErrorAction Stop

    #
    # Extract Ops Tools.
    #
    Expand-Archive `
        -LiteralPath $opsArtifact.LocalPath `
        -DestinationPath (
            $component.Installation.OpsToolsExtractionDirectory
        ) `
        -Force `
        -ErrorAction Stop

    $opsSource = Join-Path `
        $component.Installation.OpsToolsExtractionDirectory `
        $component.Installation.OpsToolsSourceFolder

    if (-not (
        Test-Path `
            -LiteralPath $opsSource `
            -PathType Container
    )) {
        throw (
            "Expected Ops Tools source directory was not found: " +
            "'$opsSource'."
        )
    }

    $opsDestination = [string](
        $component.Installation.OpsToolsDestination
    )

    #
    # Replace previous Ops Tools content.
    #
    if (Test-Path -LiteralPath $opsDestination) {
        Remove-Item `
            -LiteralPath $opsDestination `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    Move-Item `
        -LiteralPath $opsSource `
        -Destination $opsDestination `
        -Force `
        -ErrorAction Stop

    #
    # Validate resulting content.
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
            'Epiq Nuix Ops Tools installation completed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Epiq Nuix Ops Tools installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}