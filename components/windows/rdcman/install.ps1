<#
.SYNOPSIS
Installs the approved portable RDCMan application.

.DESCRIPTION
Downloads and validates the RDCMan ZIP package, extracts the approved
application into Program Files, creates the Public Desktop shortcut,
validates the resulting installation and removes temporary package files.

.EXITCODES
0  Installation succeeded or RDCMan is already compliant.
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
        -Message 'Starting RDCMan installation.'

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
                -Message 'RDCMan is already compliant.'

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
    # Download + validate ZIP.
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
    # Clean extraction directory.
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
    # Extract.
    #
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Extracting RDCMan package.'

    Expand-Archive `
        -LiteralPath $artifact.LocalPath `
        -DestinationPath $extractionDirectory `
        -Force `
        -ErrorAction Stop

    #
    # Locate RDCMan.exe.
    #
    $rdcManExecutable = Get-ChildItem `
        -LiteralPath $extractionDirectory `
        -Filter $component.Installation.ExecutableName `
        -File `
        -Recurse `
        -ErrorAction Stop |
    Select-Object -First 1

    if (-not $rdcManExecutable) {
        throw (
            'RDCMan.exe was not found inside the extracted package.'
        )
    }

    #
    # Determine source application directory.
    #
    $sourceDirectory = Split-Path `
        -Path $rdcManExecutable.FullName `
        -Parent

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    #
    # Replace existing managed installation.
    #
    if (Test-Path -LiteralPath $installDirectory) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    New-Item `
        -Path $installDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Copy-Item `
        -Path (
            Join-Path $sourceDirectory '*'
        ) `
        -Destination $installDirectory `
        -Recurse `
        -Force `
        -ErrorAction Stop

    $installedExecutable = Join-Path `
        $installDirectory `
        $component.Installation.ExecutableName

    if (-not (
        Test-Path `
            -LiteralPath $installedExecutable `
            -PathType Leaf
    )) {
        throw (
            "RDCMan executable was not deployed: " +
            "'$installedExecutable'."
        )
    }

    #
    # Create Public Desktop shortcut.
    #
    $shortcutPath = [string](
        $component.Installation.ShortcutPath
    )

    $shell = $null
    $shortcut = $null

    try {
        $shell = New-Object `
            -ComObject WScript.Shell

        $shortcut = $shell.CreateShortcut(
            $shortcutPath
        )

        $shortcut.TargetPath = $installedExecutable

        $shortcut.WorkingDirectory = (
            $installDirectory
        )

        $shortcut.Description = (
            $component.Component.DisplayName
        )

        $shortcut.IconLocation = (
            "$installedExecutable,0"
        )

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
    # Cleanup package/download content.
    #
    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'RDCMan installation completed successfully.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'RDCMan installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}