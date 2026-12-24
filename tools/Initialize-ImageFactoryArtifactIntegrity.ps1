<#
.SYNOPSIS
Initializes automatic SHA-256 integrity metadata for Image Factory artifacts.

.DESCRIPTION
Scans all component.psd1 manifests under components\windows.

For AzureStorage artifacts that contain a BlobName, the script:

1. Reuses the existing Az PowerShell context by default.
2. Reads the artifact from Azure Storage.
3. Downloads it to a temporary local directory.
4. Calculates SHA-256.
5. Stores the approved SHA-256 in Azure Blob metadata.
6. Reads the metadata back and verifies it.
7. Optionally removes empty/placeholder Sha256 properties from manifests.
8. Always removes temporary downloaded artifacts unless
   -KeepDownloadedArtifacts is specified.
9. Produces a CSV report.

IMPORTANT
This script is intended for artifact approval/bootstrap.
The build pipeline should later READ this trusted metadata and compare it
against the downloaded artifact.

.EXAMPLE
.\tools\Initialize-ImageFactoryArtifactIntegrity.ps1 `
    -StorageAccountName mystorage `
    -ResourceGroupName my-rg

.EXAMPLE
.\tools\Initialize-ImageFactoryArtifactIntegrity.ps1 `
    -StorageAccountName mystorage `
    -ResourceGroupName my-rg `
    -Apply

.EXAMPLE
.\tools\Initialize-ImageFactoryArtifactIntegrity.ps1 `
    -StorageAccountName mystorage `
    -ResourceGroupName my-rg `
    -AuthenticationMode Interactive `
    -Apply
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$StorageAccountName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$RepositoryRoot = (
        Split-Path -Path $PSScriptRoot -Parent
    ),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$DefaultContainer = 'installers',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$MetadataKey = 'sha256',

    [Parameter()]
    [ValidateSet(
        'ExistingContext',
        'Interactive',
        'ManagedIdentity'
    )]
    [string]$AuthenticationMode = 'ExistingContext',

    [Parameter()]
    [string]$ManagedIdentityClientId,

    [Parameter()]
    [switch]$Apply,

    [Parameter()]
    [switch]$KeepDownloadedArtifacts
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# =========================================================================
# FUNCTIONS
# =========================================================================

function Write-Section {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Title
    )

    Write-Host ''
    Write-Host ('=' * 78)
    Write-Host $Title
    Write-Host ('=' * 78)
}


function Test-ValidSha256 {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($null -eq $Value) {
        return $false
    }

    return (
        [string]$Value -match '^[A-Fa-f0-9]{64}$'
    )
}


function Test-PlaceholderSha256 {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($null -eq $Value) {
        return $true
    }

    $text = [string]$Value

    if ([string]::IsNullOrWhiteSpace($text)) {
        return $true
    }

    return (
        $text -match
        '(?i)REPLACE|PLACEHOLDER|TODO|ACTUAL.*SHA'
    )
}


function Get-ManifestArtifacts {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$Manifest,

        [Parameter(Mandatory)]
        [string]$FallbackContainer
    )

    $results = @()

    #
    # Single package
    #
    if ($Manifest.Contains('Package')) {

        $package = $Manifest.Package

        $sourceType = ''

        if ($package.Contains('SourceType')) {
            $sourceType = [string]$package.SourceType
        }

        $container = $FallbackContainer

        if (
            $package.Contains('Container') -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$package.Container
            )
        ) {
            $container = [string]$package.Container
        }

        $blobName = ''

        if ($package.Contains('BlobName')) {
            $blobName = [string]$package.BlobName
        }

        $sha256 = ''

        if ($package.Contains('Sha256')) {
            $sha256 = [string]$package.Sha256
        }

        $results += [PSCustomObject]@{
            PackageKey = 'Package'
            SourceType = $sourceType
            Container  = $container
            BlobName   = $blobName
            Sha256     = $sha256
        }
    }

    #
    # Multi-package component
    #
    if ($Manifest.Contains('Packages')) {

        foreach ($key in $Manifest.Packages.Keys) {

            $package = $Manifest.Packages[$key]

            $sourceType = ''

            if ($package.Contains('SourceType')) {
                $sourceType = [string]$package.SourceType
            }

            $container = $FallbackContainer

            if (
                $package.Contains('Container') -and
                -not [string]::IsNullOrWhiteSpace(
                    [string]$package.Container
                )
            ) {
                $container = [string]$package.Container
            }

            $blobName = ''

            if ($package.Contains('BlobName')) {
                $blobName = [string]$package.BlobName
            }

            $sha256 = ''

            if ($package.Contains('Sha256')) {
                $sha256 = [string]$package.Sha256
            }

            $results += [PSCustomObject]@{
                PackageKey = [string]$key
                SourceType = $sourceType
                Container  = $container
                BlobName   = $blobName
                Sha256     = $sha256
            }
        }
    }

    return @($results)
}


function Remove-ManifestPlaceholderSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $content = Get-Content `
        -LiteralPath $Path `
        -Raw `
        -ErrorAction Stop

    #
    # Empty values:
    # Sha256 = ''
    # Sha256 = ""
    #
    $updated = [regex]::Replace(
        $content,
        '(?im)^[ \t]*Sha256[ \t]*=[ \t]*(''''|"")[ \t]*\r?\n',
        ''
    )

    #
    # Placeholder values.
    #
    $updated = [regex]::Replace(
        $updated,
        '(?im)^[ \t]*Sha256[ \t]*=[ \t]*[''"](?:REPLACE[^''"]*|PLACEHOLDER[^''"]*|TODO[^''"]*)[''"][ \t]*\r?\n',
        ''
    )

    if ($updated -eq $content) {
        return $false
    }

    $temporaryPath = "$Path.integrity.tmp"

    try {
        Set-Content `
            -LiteralPath $temporaryPath `
            -Value $updated `
            -Encoding UTF8 `
            -ErrorAction Stop

        Import-PowerShellDataFile `
            -LiteralPath $temporaryPath `
            -ErrorAction Stop |
        Out-Null

        $backupPath = (
            $Path +
            '.integrity-backup-' +
            (Get-Date -Format 'yyyyMMddHHmmss')
        )

        Copy-Item `
            -LiteralPath $Path `
            -Destination $backupPath `
            -ErrorAction Stop

        Move-Item `
            -LiteralPath $temporaryPath `
            -Destination $Path `
            -Force `
            -ErrorAction Stop

        return $true
    }
    finally {
        if (
            Test-Path `
                -LiteralPath $temporaryPath `
                -PathType Leaf
        ) {
            Remove-Item `
                -LiteralPath $temporaryPath `
                -Force `
                -ErrorAction SilentlyContinue
        }
    }
}


function Get-BlobMetadata {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AccountName,

        [Parameter(Mandatory)]
        [string]$ContainerName,

        [Parameter(Mandatory)]
        [string]$BlobName
    )

    $output = & az `
        storage blob metadata show `
        --account-name $AccountName `
        --container-name $ContainerName `
        --name $BlobName `
        --auth-mode login `
        --output json 2>&1

    if ($LASTEXITCODE -ne 0) {
        throw (
            "Unable to read metadata for blob '$BlobName'. " +
            ($output -join ' ')
        )
    }

    if (-not $output) {
        return @{}
    }

    return (
        ($output -join "`n") |
        ConvertFrom-Json `
            -AsHashtable `
            -ErrorAction Stop
    )
}


function Set-BlobSha256Metadata {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AccountName,

        [Parameter(Mandatory)]
        [string]$ContainerName,

        [Parameter(Mandatory)]
        [string]$BlobName,

        [Parameter(Mandatory)]
        [string]$MetadataName,

        [Parameter(Mandatory)]
        [ValidatePattern('^[A-Fa-f0-9]{64}$')]
        [string]$Hash
    )

    #
    # Read current metadata first because metadata update replaces
    # the metadata collection.
    #
    $existingMetadata = Get-BlobMetadata `
        -AccountName $AccountName `
        -ContainerName $ContainerName `
        -BlobName $BlobName

    $metadataArguments = @()

    foreach ($key in $existingMetadata.Keys) {
        $metadataArguments += (
            '{0}={1}' -f
            $key,
            $existingMetadata[$key]
        )
    }

    #
    # Remove an existing sha256 entry from our outgoing array,
    # then append the approved value.
    #
    $metadataArguments = @(
        $metadataArguments |
        Where-Object {
            $_ -notmatch (
                '^{0}=' -f
                [regex]::Escape($MetadataName)
            )
        }
    )

    $metadataArguments += (
        '{0}={1}' -f
        $MetadataName,
        $Hash
    )

    $arguments = @(
        'storage'
        'blob'
        'metadata'
        'update'
        '--account-name'
        $AccountName
        '--container-name'
        $ContainerName
        '--name'
        $BlobName
        '--auth-mode'
        'login'
        '--metadata'
    )

    $arguments += $metadataArguments

    $output = & az @arguments 2>&1

    if ($LASTEXITCODE -ne 0) {
        throw (
            "Unable to update metadata for blob '$BlobName'. " +
            ($output -join ' ')
        )
    }
}


function Remove-DirectorySafely {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (
        Test-Path `
            -LiteralPath $Path
    )) {
        return
    }

    try {
        Remove-Item `
            -LiteralPath $Path `
            -Recurse `
            -Force `
            -ErrorAction Stop

        Write-Host "Cleaned temporary directory: $Path"
    }
    catch {
        Write-Warning (
            "Unable to completely remove temporary directory '$Path'. " +
            $_.Exception.Message
        )
    }
}


# =========================================================================
# INITIALISE
# =========================================================================

$RepositoryRoot = (
    Resolve-Path `
        -LiteralPath $RepositoryRoot `
        -ErrorAction Stop
).Path

$componentsRoot = Join-Path `
    -Path $RepositoryRoot `
    -ChildPath 'components\windows'

if (-not (
    Test-Path `
        -LiteralPath $componentsRoot `
        -PathType Container
)) {
    throw (
        "Components directory was not found: '$componentsRoot'."
    )
}

$tempRoot = Join-Path `
    -Path $env:TEMP `
    -ChildPath (
        'ImageFactory-Integrity-' +
        [guid]::NewGuid().ToString('N')
    )

New-Item `
    -Path $tempRoot `
    -ItemType Directory `
    -Force `
    -ErrorAction Stop |
Out-Null

$results = @()
$manifestsToClean = @()


try {

    # =====================================================================
    # AUTHENTICATION
    # =====================================================================

    Write-Section 'AZURE AUTHENTICATION'

    if (-not (
        Get-Command `
            -Name Get-AzContext `
            -ErrorAction SilentlyContinue
    )) {
        throw (
            'Az.Accounts is not available. Install/import Az.Accounts.'
        )
    }

    if (-not (
        Get-Command `
            -Name Get-AzStorageAccount `
            -ErrorAction SilentlyContinue
    )) {
        throw (
            'Az.Storage is not available. Install/import Az.Storage.'
        )
    }

    if (-not (
        Get-Command `
            -Name az `
            -ErrorAction SilentlyContinue
    )) {
        throw (
            'Azure CLI was not found. Ensure az.exe is installed and ' +
            'available in PATH.'
        )
    }


    switch ($AuthenticationMode) {

        'ExistingContext' {

            $currentContext = Get-AzContext `
                -ErrorAction SilentlyContinue

            if (
                $null -eq $currentContext -or
                $null -eq $currentContext.Account -or
                [string]::IsNullOrWhiteSpace(
                    [string]$currentContext.Account.Id
                )
            ) {
                throw (
                    'No existing Az PowerShell context was found. ' +
                    'Run Connect-AzAccount first or use ' +
                    '-AuthenticationMode Interactive.'
                )
            }

            Write-Host (
                "Using Az context: $($currentContext.Account.Id)"
            )
        }


        'Interactive' {

            Connect-AzAccount `
                -ErrorAction Stop |
            Out-Null
        }


        'ManagedIdentity' {

            if (
                [string]::IsNullOrWhiteSpace(
                    $ManagedIdentityClientId
                )
            ) {
                Connect-AzAccount `
                    -Identity `
                    -ErrorAction Stop |
                Out-Null
            }
            else {
                Connect-AzAccount `
                    -Identity `
                    -AccountId $ManagedIdentityClientId `
                    -ErrorAction Stop |
                Out-Null
            }
        }
    }


    $currentContext = Get-AzContext `
        -ErrorAction Stop

    Write-Host (
        "Az account        : $($currentContext.Account.Id)"
    )

    Write-Host (
        "Az subscription   : $($currentContext.Subscription.Name)"
    )


    #
    # Azure CLI authentication check.
    #
    $azAccountOutput = & az `
        account show `
        --output json 2>$null

    if ($LASTEXITCODE -ne 0) {
        throw (
            'Azure CLI is not authenticated. Run "az login" first.'
        )
    }

    $azAccount = (
        $azAccountOutput -join "`n"
    ) |
    ConvertFrom-Json `
        -ErrorAction Stop

    Write-Host (
        "CLI account       : $($azAccount.user.name)"
    )

    Write-Host (
        "CLI subscription  : $($azAccount.name)"
    )


    #
    # Resolve storage context for download operations.
    #
    $storageAccount = Get-AzStorageAccount `
        -Name $StorageAccountName `
        -ResourceGroupName $ResourceGroupName `
        -ErrorAction Stop

    $storageContext = $storageAccount.Context

    Write-Host "Storage account   : $StorageAccountName"
    Write-Host "Resource group    : $ResourceGroupName"


    # =====================================================================
    # MANIFEST DISCOVERY
    # =====================================================================

    Write-Section 'SCANNING COMPONENT MANIFESTS'

    $manifestFiles = @(
        Get-ChildItem `
            -LiteralPath $componentsRoot `
            -Filter 'component.psd1' `
            -File `
            -Recurse `
            -ErrorAction Stop |
        Sort-Object FullName
    )

    Write-Host (
        "Manifests discovered: $($manifestFiles.Count)"
    )


    foreach ($manifestFile in $manifestFiles) {

        $componentFolder = $manifestFile.Directory.Name

        try {
            $manifest = Import-PowerShellDataFile `
                -LiteralPath $manifestFile.FullName `
                -ErrorAction Stop
        }
        catch {
            $results += [PSCustomObject]@{
                Component    = $componentFolder
                Package      = ''
                Container    = ''
                BlobName     = ''
                Integrity    = 'ManifestInvalid'
                MetadataHash = ''
                LocalHash    = ''
                Action       = 'Skipped'
                Error        = $_.Exception.Message
            }

            continue
        }


        $componentId = $componentFolder

        if (
            $manifest.Contains('Component') -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$manifest.Component.Id
            )
        ) {
            $componentId = [string]$manifest.Component.Id
        }


        $artifacts = @(
            Get-ManifestArtifacts `
                -Manifest $manifest `
                -FallbackContainer $DefaultContainer
        )


        if ($artifacts.Count -eq 0) {

            $results += [PSCustomObject]@{
                Component    = $componentId
                Package      = ''
                Container    = ''
                BlobName     = ''
                Integrity    = 'NotRequired'
                MetadataHash = ''
                LocalHash    = ''
                Action       = 'None'
                Error        = ''
            }

            continue
        }


        foreach ($artifact in $artifacts) {

            #
            # Non-AzureStorage artifact.
            #
            if (
                $artifact.SourceType -ne 'AzureStorage' -or
                [string]::IsNullOrWhiteSpace(
                    $artifact.BlobName
                )
            ) {

                $results += [PSCustomObject]@{
                    Component    = $componentId
                    Package      = $artifact.PackageKey
                    Container    = $artifact.Container
                    BlobName     = $artifact.BlobName
                    Integrity    = 'NotRequired'
                    MetadataHash = ''
                    LocalHash    = ''
                    Action       = 'None'
                    Error        = ''
                }

                continue
            }


            Write-Host ''
            Write-Host (
                "Processing [$componentId] " +
                "$($artifact.Container)/$($artifact.BlobName)"
            )


            #
            # Create a unique per-artifact temp directory.
            #
            $artifactTempDirectory = Join-Path `
                -Path $tempRoot `
                -ChildPath ([guid]::NewGuid().ToString('N'))

            New-Item `
                -Path $artifactTempDirectory `
                -ItemType Directory `
                -Force `
                -ErrorAction Stop |
            Out-Null


            try {

                #
                # Confirm blob exists.
                #
                $blob = Get-AzStorageBlob `
                    -Container $artifact.Container `
                    -Blob $artifact.BlobName `
                    -Context $storageContext `
                    -ErrorAction Stop

                if (-not $blob) {
                    throw (
                        "Blob '$($artifact.BlobName)' was not found."
                    )
                }


                #
                # Read existing trusted metadata.
                #
                $existingMetadata = Get-BlobMetadata `
                    -AccountName $StorageAccountName `
                    -ContainerName $artifact.Container `
                    -BlobName $artifact.BlobName

                $existingHash = ''

                if (
                    $existingMetadata.ContainsKey($MetadataKey)
                ) {
                    $existingHash = [string](
                        $existingMetadata[$MetadataKey]
                    )
                }


                #
                # Download artifact.
                #
                $localFileName = (
                    [System.IO.Path]::GetFileName(
                        $artifact.BlobName
                    )
                )

                if ([string]::IsNullOrWhiteSpace($localFileName)) {
                    $localFileName = (
                        "$($artifact.PackageKey).artifact"
                    )
                }

                $localPath = Join-Path `
                    -Path $artifactTempDirectory `
                    -ChildPath $localFileName


                Get-AzStorageBlobContent `
                    -Container $artifact.Container `
                    -Blob $artifact.BlobName `
                    -Destination $localPath `
                    -Context $storageContext `
                    -Force `
                    -ErrorAction Stop |
                Out-Null


                if (-not (
                    Test-Path `
                        -LiteralPath $localPath `
                        -PathType Leaf
                )) {
                    throw (
                        "Artifact was not downloaded to '$localPath'."
                    )
                }


                #
                # Calculate SHA256.
                #
                $localHash = (
                    Get-FileHash `
                        -LiteralPath $localPath `
                        -Algorithm SHA256 `
                        -ErrorAction Stop
                ).Hash.ToUpperInvariant()


                #
                # Existing metadata already configured.
                #
                if (
                    Test-ValidSha256 `
                        -Value $existingHash
                ) {

                    $metadataHash = (
                        $existingHash.ToUpperInvariant()
                    )

                    if ($metadataHash -ne $localHash) {
                        throw (
                            'Existing approved metadata hash does not ' +
                            'match the current artifact. ' +
                            "Metadata='$metadataHash'; " +
                            "Actual='$localHash'."
                        )
                    }

                    $results += [PSCustomObject]@{
                        Component    = $componentId
                        Package      = $artifact.PackageKey
                        Container    = $artifact.Container
                        BlobName     = $artifact.BlobName
                        Integrity    = 'Automatic'
                        MetadataHash = $metadataHash
                        LocalHash    = $localHash
                        Action       = 'AlreadyConfigured'
                        Error        = ''
                    }

                    if (
                        Test-PlaceholderSha256 `
                            -Value $artifact.Sha256
                    ) {
                        $manifestsToClean += (
                            $manifestFile.FullName
                        )
                    }

                    continue
                }


                #
                # Audit mode.
                #
                if (-not $Apply) {

                    $results += [PSCustomObject]@{
                        Component    = $componentId
                        Package      = $artifact.PackageKey
                        Container    = $artifact.Container
                        BlobName     = $artifact.BlobName
                        Integrity    = 'Pending'
                        MetadataHash = ''
                        LocalHash    = $localHash
                        Action       = 'WouldSetMetadata'
                        Error        = ''
                    }

                    continue
                }


                #
                # Apply approved SHA-256 metadata.
                #
                Set-BlobSha256Metadata `
                    -AccountName $StorageAccountName `
                    -ContainerName $artifact.Container `
                    -BlobName $artifact.BlobName `
                    -MetadataName $MetadataKey `
                    -Hash $localHash


                #
                # Verify metadata after write.
                #
                $verifiedMetadata = Get-BlobMetadata `
                    -AccountName $StorageAccountName `
                    -ContainerName $artifact.Container `
                    -BlobName $artifact.BlobName

                $verifiedHash = ''

                if (
                    $verifiedMetadata.ContainsKey($MetadataKey)
                ) {
                    $verifiedHash = [string](
                        $verifiedMetadata[$MetadataKey]
                    )
                }

                if (-not (
                    Test-ValidSha256 `
                        -Value $verifiedHash
                )) {
                    throw (
                        "Metadata '$MetadataKey' was not written correctly."
                    )
                }

                if (
                    $verifiedHash.ToUpperInvariant() -ne
                    $localHash
                ) {
                    throw (
                        'Blob metadata verification failed. ' +
                        "Expected='$localHash'; " +
                        "Metadata='$verifiedHash'."
                    )
                }


                $results += [PSCustomObject]@{
                    Component    = $componentId
                    Package      = $artifact.PackageKey
                    Container    = $artifact.Container
                    BlobName     = $artifact.BlobName
                    Integrity    = 'Automatic'
                    MetadataHash = $verifiedHash.ToUpperInvariant()
                    LocalHash    = $localHash
                    Action       = 'MetadataCreated'
                    Error        = ''
                }


                if (
                    Test-PlaceholderSha256 `
                        -Value $artifact.Sha256
                ) {
                    $manifestsToClean += (
                        $manifestFile.FullName
                    )
                }
            }
            catch {

                $results += [PSCustomObject]@{
                    Component    = $componentId
                    Package      = $artifact.PackageKey
                    Container    = $artifact.Container
                    BlobName     = $artifact.BlobName
                    Integrity    = 'Failed'
                    MetadataHash = ''
                    LocalHash    = ''
                    Action       = 'None'
                    Error        = $_.Exception.Message
                }
            }
            finally {

                #
                # IMPORTANT:
                # Delete each downloaded artifact immediately after use.
                #
                if (-not $KeepDownloadedArtifacts) {
                    Remove-DirectorySafely `
                        -Path $artifactTempDirectory
                }
            }
        }
    }


    # =====================================================================
    # CLEAN MANIFESTS
    # =====================================================================

    if ($Apply) {

        Write-Section 'CLEANING MANIFEST SHA256 PLACEHOLDERS'

        $uniqueManifests = @(
            $manifestsToClean |
            Sort-Object -Unique
        )

        foreach ($manifestPath in $uniqueManifests) {

            try {
                $changed = Remove-ManifestPlaceholderSha256 `
                    -Path $manifestPath

                if ($changed) {
                    Write-Host (
                        "Updated manifest: " +
                        (Split-Path `
                            -Path (
                                Split-Path `
                                    -Path $manifestPath `
                                    -Parent
                            ) `
                            -Leaf)
                    )
                }
            }
            catch {
                Write-Warning (
                    "Unable to clean manifest '$manifestPath'. " +
                    $_.Exception.Message
                )
            }
        }
    }
}
finally {

    # =====================================================================
    # GLOBAL CLEANUP
    # =====================================================================

    if (-not $KeepDownloadedArtifacts) {

        Write-Section 'LOCAL TEMP CLEANUP'

        Remove-DirectorySafely `
            -Path $tempRoot
    }
    else {
        Write-Host ''
        Write-Host (
            "Temporary downloads retained at: $tempRoot"
        )
    }
}


# =========================================================================
# REPORT
# =========================================================================

Write-Section 'ARTIFACT INTEGRITY RESULTS'

$results |
    Format-Table `
        Component,
        Package,
        Integrity,
        Action,
        BlobName `
        -Wrap `
        -AutoSize


$totalStorageArtifacts = @(
    $results |
    Where-Object {
        $_.Integrity -in @(
            'Automatic',
            'Pending',
            'Failed'
        )
    }
).Count

$automatic = @(
    $results |
    Where-Object {
        $_.Integrity -eq 'Automatic'
    }
).Count

$pending = @(
    $results |
    Where-Object {
        $_.Integrity -eq 'Pending'
    }
).Count

$notRequired = @(
    $results |
    Where-Object {
        $_.Integrity -eq 'NotRequired'
    }
).Count

$failed = @(
    $results |
    Where-Object {
        $_.Integrity -eq 'Failed'
    }
).Count


Write-Section 'SUMMARY'

Write-Host "Manifests scanned      : $($manifestFiles.Count)"
Write-Host "Storage artifacts      : $totalStorageArtifacts"
Write-Host "Automatic integrity    : $automatic"
Write-Host "Pending initialization : $pending"
Write-Host "Not required           : $notRequired"
Write-Host "Failed                 : $failed"

if (-not $Apply) {
    Write-Host ''
    Write-Host (
        'AUDIT MODE - no Blob metadata or manifests were changed.'
    )

    Write-Host (
        'Rerun with -Apply to initialize Blob SHA-256 metadata.'
    )
}


$reportPath = Join-Path `
    -Path $RepositoryRoot `
    -ChildPath 'ImageFactory-ArtifactIntegrity.csv'

$results |
    Export-Csv `
        -LiteralPath $reportPath `
        -NoTypeInformation `
        -Encoding UTF8

Write-Host ''
Write-Host "Report: $reportPath"


if ($failed -gt 0) {
    Write-Warning (
        "$failed artifact(s) failed integrity processing."
    )

    exit 1
}

exit 0