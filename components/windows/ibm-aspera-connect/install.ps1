<#
.SYNOPSIS
Installs IBM Aspera Connect.

.EXITCODES
0     Installation succeeded or IBM Aspera Connect is already compliant.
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
        -Message 'Starting IBM Aspera Connect installation.'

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
                -Message 'IBM Aspera Connect is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw 'Storage account name was not supplied.'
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
    # Download + validate MSI.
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
    # Install MSI.
    #
    $result = Invoke-ImageFactoryMsiInstall `
        -Path $artifact.LocalPath `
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
    # Create Public Desktop shortcut.
    #
    if ($component.Shortcut.Enabled) {
        $targetPath = Join-Path `
            $component.Installation.InstallDirectory `
            $component.Validation.ExpectedExecutable

        if (-not (
            Test-Path `
                -LiteralPath $targetPath `
                -PathType Leaf
        )) {
            throw (
                "IBM Aspera Connect executable was not found: " +
                "'$targetPath'."
            )
        }

        $shortcutPath = [string](
            $component.Shortcut.Path
        )

        $shortcutDirectory = Split-Path `
            -Path $shortcutPath `
            -Parent

        New-Item `
            -Path $shortcutDirectory `
            -ItemType Directory `
            -Force |
        Out-Null

        $shell = $null
        $shortcut = $null

        try {
            $shell = New-Object `
                -ComObject WScript.Shell

            $shortcut = $shell.CreateShortcut(
                $shortcutPath
            )

            $shortcut.TargetPath = $targetPath
            $shortcut.WorkingDirectory = (
                Split-Path `
                    -Path $targetPath `
                    -Parent
            )
            $shortcut.Description = (
                $component.Component.DisplayName
            )
            $shortcut.IconLocation = "$targetPath,0"

            $shortcut.Save()
        }
        finally {
            if ($null -ne $shortcut) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                    $shortcut
                )
            }

            if ($null -ne $shell) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                    $shell
                )
            }
        }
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
            'IBM Aspera Connect installation completed successfully.'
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
            'IBM Aspera Connect installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}