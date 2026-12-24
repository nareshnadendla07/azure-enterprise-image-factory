<#
.SYNOPSIS
Installs Beyond Compare 5.

.DESCRIPTION
Downloads the approved installer and licence from Azure Storage using
Managed Identity, validates both artifacts, installs Beyond Compare,
configures the licence and File Explorer context menu, and validates
the resulting installation.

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
        -Message 'Starting Beyond Compare 5 installation.'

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
                -Message 'Beyond Compare 5 is already compliant.'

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
            'One or more approved SHA-256 values are missing ' +
            'from component.psd1.'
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
    # Download approved installer.
    #
    $installerArtifact = Get-ImageFactoryArtifact `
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
    # Download approved licence.
    #
    $licenseArtifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.License.Container `
        -BlobName $component.License.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.License.Sha256 `
        -Force

    #
    # Install Beyond Compare.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Beyond Compare silent installation.'

    $result = Invoke-ImageFactoryProcess `
        -FilePath $installerArtifact.LocalPath `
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
            "Beyond Compare executable was not found: " +
            "'$executablePath'."
        )
    }

    #
    # Install licence.
    #
    $licensePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.License.FileName

    Copy-Item `
        -LiteralPath $licenseArtifact.LocalPath `
        -Destination $licensePath `
        -Force `
        -ErrorAction Stop

    Assert-ImageFactoryFileHash `
        -Path $licensePath `
        -ExpectedSha256 $component.License.Sha256 |
    Out-Null

    #
    # Configure File Explorer context menu.
    #
    if ($component.Validation.RequireContextMenu) {
        $contextMenuPath = (
            $component.ContextMenu.RegistryPath
        )

        $commandPath = Join-Path `
            $contextMenuPath `
            'command'

        New-Item `
            -Path $contextMenuPath `
            -Force |
        Out-Null

        New-ItemProperty `
            -Path $contextMenuPath `
            -Name 'Icon' `
            -Value $executablePath `
            -PropertyType String `
            -Force |
        Out-Null

        New-ItemProperty `
            -Path $contextMenuPath `
            -Name 'MUIVerb' `
            -Value $component.ContextMenu.Label `
            -PropertyType String `
            -Force |
        Out-Null

        New-Item `
            -Path $commandPath `
            -Force |
        Out-Null

        Set-Item `
            -LiteralPath $commandPath `
            -Value "`"$executablePath`" /options"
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
            'Beyond Compare 5 installation completed successfully.'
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
            'Beyond Compare 5 installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}