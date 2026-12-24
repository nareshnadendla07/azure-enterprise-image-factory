<#
.SYNOPSIS
Installs Microsoft Office using the approved Office Deployment Tool package.

.EXITCODES
0     Installation succeeded or Office is already compliant.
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
        -Message 'Starting Microsoft Office ODT installation.'

    Assert-ImageFactoryAdministrator

    #
    # Existing installation.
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
                -Message 'Microsoft Office is already compliant.'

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
    # Download and validate ODT package.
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
    # Extract Office Deployment Tool.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Extracting Microsoft Office Deployment Tool.'

    $extractionArguments = @(
        "/extract:$extractionDirectory"
        $component.Installation.ExtractionArguments
    )

    Invoke-ImageFactoryProcess `
        -FilePath $artifact.LocalPath `
        -ArgumentList $extractionArguments `
        -SuccessExitCodes @(0) |
    Out-Null

    #
    # Locate setup.exe and configuration XML.
    #
    $setupPath = Join-Path `
        $extractionDirectory `
        $component.Installation.SetupRelativePath

    $configurationPath = Join-Path `
        $extractionDirectory `
        $component.Installation.ConfigurationRelativePath

    if (-not (
        Test-Path `
            -LiteralPath $setupPath `
            -PathType Leaf
    )) {
        throw (
            "Office Deployment Tool setup.exe was not found: " +
            "'$setupPath'."
        )
    }

    if (-not (
        Test-Path `
            -LiteralPath $configurationPath `
            -PathType Leaf
    )) {
        throw (
            "Office configuration XML was not found: " +
            "'$configurationPath'."
        )
    }

    #
    # Basic XML validity check before passing it to ODT.
    #
    try {
        [xml]$configurationXml = Get-Content `
            -LiteralPath $configurationPath `
            -Raw `
            -ErrorAction Stop
    }
    catch {
        throw (
            "Office configuration XML is invalid. " +
            $_.Exception.Message
        )
    }

    if ($null -eq $configurationXml.Configuration) {
        throw (
            'Office configuration XML does not contain a ' +
            '<Configuration> root element.'
        )
    }

    #
    # Install Office.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Installing Microsoft Office using configuration " +
            "'$configurationPath'."
        )

    $result = Invoke-ImageFactoryProcess `
        -FilePath $setupPath `
        -ArgumentList @(
            '/configure'
            "`"$configurationPath`""
        ) `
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

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Microsoft Office ODT installation completed successfully.'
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
            'Microsoft Office ODT installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}