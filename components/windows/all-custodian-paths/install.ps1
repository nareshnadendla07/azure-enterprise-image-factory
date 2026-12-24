<#
.SYNOPSIS
Installs the All Custodian Paths portable application.

.EXITCODES
0  Installation succeeded or the application is already compliant.
1  Installation failed.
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
        -Message (
            "Starting installation of " +
            "'$($component.Component.DisplayName)'."
        )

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
                -Message (
                    "$($component.Component.DisplayName) " +
                    'is already compliant.'
                )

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
    # Download + SHA-256 validation.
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
    # Recreate extraction directory.
    #
    if (
        Test-Path `
            -LiteralPath $component.Installation.ExtractionDirectory
    ) {
        Remove-Item `
            -LiteralPath $component.Installation.ExtractionDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    Expand-Archive `
        -LiteralPath $artifact.LocalPath `
        -DestinationPath (
            $component.Installation.ExtractionDirectory
        ) `
        -Force `
        -ErrorAction Stop

    #
    # Support either:
    #
    # ZIP\AllCustodianPaths\AllCustodianPaths.exe
    # or
    # ZIP\AllCustodianPaths.exe
    #
    $nestedDirectory = Join-Path `
        $component.Installation.ExtractionDirectory `
        'AllCustodianPaths'

    if (
        Test-Path `
            -LiteralPath $nestedDirectory `
            -PathType Container
    ) {
        $sourceDirectory = $nestedDirectory
    }
    else {
        $sourceDirectory = (
            $component.Installation.ExtractionDirectory
        )
    }

    $sourceExecutable = Join-Path `
        $sourceDirectory `
        $component.Installation.ExecutableName

    if (-not (
        Test-Path `
            -LiteralPath $sourceExecutable `
            -PathType Leaf
    )) {
        throw (
            "$($component.Installation.ExecutableName) " +
            'was not found in the extracted package.'
        )
    }

    #
    # Replace existing portable installation.
    #
    if (
        Test-Path `
            -LiteralPath $component.Installation.InstallDirectory
    ) {
        Remove-Item `
            -LiteralPath $component.Installation.InstallDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    New-Item `
        -Path $component.Installation.InstallDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Copy-Item `
        -Path (Join-Path $sourceDirectory '*') `
        -Destination $component.Installation.InstallDirectory `
        -Recurse `
        -Force `
        -ErrorAction Stop

    $executablePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Installation.ExecutableName

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "Application executable was not installed: " +
            "'$executablePath'."
        )
    }

    #
    # Create public desktop shortcut.
    #
    $shortcutDirectory = Split-Path `
        -Path $component.Installation.ShortcutPath `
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
            $component.Installation.ShortcutPath
        )

        $shortcut.TargetPath = $executablePath
        $shortcut.WorkingDirectory = (
            $component.Installation.InstallDirectory
        )
        $shortcut.WindowStyle = 1
        $shortcut.Description = (
            $component.Component.DisplayName
        )
        $shortcut.IconLocation = "$executablePath,0"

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
    # Cleanup.
    #
    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "$($component.Component.DisplayName) " +
            'installation completed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'All Custodian Paths installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}