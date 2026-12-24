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

throw 'Guarded PuTTY draft: do not run.'

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    # Capture the selected release and validation inputs once.
    $selectedVersion = $null
    $validationInputs = $null
    if (-not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION) -and
        $component.Package -is [hashtable] -and
        $component.Package.ContainsKey('SelectionSources') -and
        $component.Package.SelectionSources) {
        $selectedVersion = [string]$component.Release.Version
        function ConvertTo-PuttyInstallComparableVersion {
            param([string]$Value)
            if ($Value -notmatch '^\d+(\.\d+){1,3}$') { throw 'Version must have two to four numeric components.' }
            $parsed = ConvertTo-ImageFactoryVersion -Value $Value
            return ('{0}.{1}.{2}.{3}' -f $parsed.Major, $parsed.Minor, [Math]::Max(0, $parsed.Build), [Math]::Max(0, $parsed.Revision))
        }
        $selectedComparable = ConvertTo-PuttyInstallComparableVersion $selectedVersion
        $floorComparable = ConvertTo-PuttyInstallComparableVersion ([string]$component.Validation.MinimumVersion)
        Assert-ImageFactoryMinimumVersion -Name 'Selected PuTTY' -ActualVersion $selectedComparable -MinimumVersion $floorComparable | Out-Null
        $validationInputs = @{
            MinimumVersion = [string]$component.Validation.MinimumVersion
            ExpectedProductName = [string]$component.Validation.ExpectedProductName
            ExpectedExecutable = [string]$component.Validation.ExpectedExecutable
            RequireSignature = [bool]$component.Validation.RequireSignature
            ExpectedPublisher = [string]$component.Validation.ExpectedPublisher
            RequireShortcut = [bool]$component.Validation.RequireShortcut
            InstallDirectory = [string]$component.Installation.InstallDirectory
            ShortcutPath = [string]$component.Installation.ShortcutPath
        }
    }
    function New-PuttyValidationParameters {
        $parameters = @{ ManifestPath = $ManifestPath }
        if ($null -ne $selectedVersion) {
            $parameters.ComponentSnapshot = [pscustomobject]@{
                Validation = @{
                    MinimumVersion = $validationInputs.MinimumVersion
                    ExpectedProductName = $validationInputs.ExpectedProductName
                    ExpectedExecutable = $validationInputs.ExpectedExecutable
                    RequireSignature = $validationInputs.RequireSignature
                    ExpectedPublisher = $validationInputs.ExpectedPublisher
                    RequireShortcut = $validationInputs.RequireShortcut
                }
                Installation = @{
                    InstallDirectory = $validationInputs.InstallDirectory
                    ShortcutPath = $validationInputs.ShortcutPath
                }
            }
            $parameters.ExpectedMinimumVersion = $selectedVersion
        }
        return $parameters
    }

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
            -Parameters (New-PuttyValidationParameters)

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
            -Parameters (New-PuttyValidationParameters) |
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