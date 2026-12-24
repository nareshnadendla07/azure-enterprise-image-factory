<#
.SYNOPSIS
Installs the approved PuTTY application.

.EXITCODES
0     Installation succeeded or PuTTY is already compliant.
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
        -Message 'Starting PuTTY installation.'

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
                -Message 'PuTTY is already compliant.'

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
            [string]$component.Package.Sha256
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

    $artifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package.Sha256 `
        -ExpectedPublisher (
            $component.Package.ExpectedPublisher
        ) `
        -Force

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
    $puttyPath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $puttyPath `
            -PathType Leaf
    )) {
        throw (
            "PuTTY executable was not found after installation: " +
            "'$puttyPath'."
        )
    }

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

        $shortcut.TargetPath = $puttyPath
        $shortcut.WorkingDirectory = (
            $component.Installation.InstallDirectory
        )
        $shortcut.Description = 'PuTTY'
        $shortcut.IconLocation = "$puttyPath,0"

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
        -Message 'PuTTY installation completed successfully.'

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'PuTTY installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}