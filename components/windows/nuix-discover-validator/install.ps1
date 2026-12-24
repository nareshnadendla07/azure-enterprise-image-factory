<#
.SYNOPSIS
Installs the approved Nuix Discover Validator package.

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
        -Message 'Starting Nuix Discover Validator installation.'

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
                -Message (
                    'Nuix Discover Validator is already compliant.'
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
            'Package SHA-256 has not been approved.'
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

    #
    # Download + hash validation.
    #
    $artifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package['Sha256'] `
        -Force

    #
    # Prepare extraction directory.
    #
    $extractionDirectory = [string](
        $component.Installation.ExtractionDirectory
    )

    if (Test-Path -LiteralPath $extractionDirectory) {
        Remove-Item `
            -LiteralPath $extractionDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    New-Item `
        -Path $extractionDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    #
    # Extract package.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Extracting Nuix Discover Validator package.'

    Expand-Archive `
        -LiteralPath $artifact.LocalPath `
        -DestinationPath $extractionDirectory `
        -Force `
        -ErrorAction Stop

    #
    # Locate MSI.
    #
    $msiPath = Join-Path `
        $extractionDirectory `
        $component.Installation.MsiRelativePath

    if (-not (
        Test-Path `
            -LiteralPath $msiPath `
            -PathType Leaf
    )) {
        throw (
            "Nuix Discover Validator MSI was not found: '$msiPath'."
        )
    }

    #
    # Install MSI.
    #
    $result = Invoke-ImageFactoryMsiInstall `
        -Path $msiPath `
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
        -Message (
            'Nuix Discover Validator installation completed successfully.'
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
            'Nuix Discover Validator installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}