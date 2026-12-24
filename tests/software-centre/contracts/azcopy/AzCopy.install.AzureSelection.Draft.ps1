<#
.SYNOPSIS
Installs the approved Microsoft AzCopy executable.

.DESCRIPTION
Downloads the approved AzCopy executable from Azure Storage using Managed
Identity, validates SHA-256 and Authenticode publisher, installs it under
Program Files, adds the installation directory to the machine PATH, and
validates the resulting installation.

.EXITCODES
0  Installation succeeded or AzCopy is already compliant.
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

throw 'Draft only; do not run.'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

function Add-ToMachinePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Directory
    )

    $normalizedDirectory = (
        [System.IO.Path]::GetFullPath($Directory)
    ).TrimEnd('\')

    $machinePath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    $entries = @(
        $machinePath -split ';' |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            }
    )

    $exists = $false

    foreach ($entry in $entries) {
        try {
            $normalizedEntry = (
                [System.IO.Path]::GetFullPath($entry.Trim())
            ).TrimEnd('\')
        }
        catch {
            $normalizedEntry = $entry.Trim().TrimEnd('\')
        }

        if ([string]::Equals(
            $normalizedEntry,
            $normalizedDirectory,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            $exists = $true
            break
        }
    }

    if (-not $exists) {
        $updatedPath = (
            @($entries) + $normalizedDirectory
        ) -join ';'

        [Environment]::SetEnvironmentVariable(
            'Path',
            $updatedPath,
            [EnvironmentVariableTarget]::Machine
        )

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Added '$normalizedDirectory' to the machine PATH."
            )
    }

    if (
        @($env:Path -split ';') -notcontains
        $normalizedDirectory
    ) {
        $env:Path = "$env:Path;$normalizedDirectory"
    }
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

function New-AzCopyValidationParameters {
    param([string]$Path, [hashtable]$Frozen)
    $parameters = @{ ManifestPath = $Path }
    if ($null -ne $Frozen) {
        $parameters.ComponentSnapshot = @{
            Installation = @{ InstallDirectory = $Frozen.InstallDirectory }
            Package = @{ Sha256 = $Frozen.Sha256 }
            Release = @{ Version = $Frozen.Version }
            Validation = @{
                ExpectedExecutable = $Frozen.ExpectedExecutable
                ExpectedPublisher = $Frozen.ExpectedPublisher
                RequireSignature = $Frozen.RequireSignature
                MinimumVersion = $Frozen.MinimumVersion
                RequireMachinePath = $Frozen.RequireMachinePath
            }
        }
    }
    return $parameters
}

    $useSelection = -not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION) -and
        $component.Package -is [hashtable] -and
        $component.Package.ContainsKey('SelectionSources') -and
        $component.Package.SelectionSources
    $frozen = $null
    if ($useSelection) {
        $versionText = [string]$component.Release.Version
        if ($versionText -notmatch '^\d+(\.\d+){1,3}$') {
            throw 'Selected AzCopy version must have 2 to 4 numeric components.'
        }
        $parts = @($versionText.Split('.'))
        while ($parts.Count -lt 4) { $parts += '0' }
        [void](ConvertTo-ImageFactoryVersion -Value ($parts -join '.'))
        $selectedHash = [string]$component.Package['Sha256']
        if ($selectedHash -notmatch '^[a-fA-F0-9]{64}$') { throw 'Selected AzCopy SHA-256 is invalid.' }
        $frozen = @{
            InstallDirectory = [string]$component.Installation.InstallDirectory
            Sha256 = $selectedHash
            Version = $versionText
            ExpectedExecutable = [string]$component.Validation['ExpectedExecutable']
            ExpectedPublisher = [string]$component.Validation['ExpectedPublisher']
            RequireSignature = [bool]$component.Validation['RequireSignature']
            MinimumVersion = [string]$component.Validation['MinimumVersion']
            RequireMachinePath = [bool]$component.Validation['RequireMachinePath']
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Microsoft AzCopy installation.'

    Assert-ImageFactoryAdministrator

    #
    # Already compliant?
    #
    if ($component.Behaviour.ValidateBeforeInstall) {
        $isCompliant = Test-ImageFactoryComponentCompliance `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters (New-AzCopyValidationParameters -Path $ManifestPath -Frozen $frozen)

        if ($isCompliant) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message 'Microsoft AzCopy is already compliant.'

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
    # Download + hash + signature validation.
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
    # Install executable.
    #
    New-Item `
        -Path $component.Installation.InstallDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    $installedExecutable = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    Copy-Item `
        -LiteralPath $artifact.LocalPath `
        -Destination $installedExecutable `
        -Force `
        -ErrorAction Stop

    #
    # Revalidate installed copy.
    #
    Assert-ImageFactoryFileHash `
        -Path $installedExecutable `
        -ExpectedSha256 $component.Package['Sha256'] |
    Out-Null

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $installedExecutable `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    #
    # Machine PATH.
    #
    if ($component.Validation.RequireMachinePath) {
        Add-ToMachinePath `
            -Directory $component.Installation.InstallDirectory
    }

    #
    # Post-install validation.
    #
    if ($component.Behaviour.ValidateAfterInstall) {
        Invoke-ImageFactoryValidation `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters (New-AzCopyValidationParameters -Path $ManifestPath -Frozen $frozen) |
        Out-Null
    }

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Microsoft AzCopy installation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft AzCopy installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}