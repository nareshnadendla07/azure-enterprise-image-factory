<#
.SYNOPSIS
    Builds disabled application catalogue drafts from Component-Inventory JSON.

.DESCRIPTION
    Uses the existing Image Factory repository. Only SelfServiceCandidate
    records qualify. Verifies that the inventory's manifest and lifecycle
    script hashes still match the source files. No component scripts run.

    Preview is the default. -Apply creates new JSON drafts in the existing
    catalog/applications folder. Existing entries are always preserved.
    No application is approved, published, enabled or installed.

.EXAMPLE
    .\scripts\software-centre\New-SoftwareCentreApplicationCatalogue.ps1 `
        -InventoryPath 'C:\Temp\Component-Inventory.json'

.EXAMPLE
    .\scripts\software-centre\New-SoftwareCentreApplicationCatalogue.ps1 `
        -InventoryPath 'C:\Temp\Component-Inventory.json' -Apply
#>
#Requires -Version 5.1

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$InventoryPath,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$RepositoryRoot = (Join-Path $PSScriptRoot '..\..'),

    [Parameter()]
    [switch]$Apply
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-InventoryHash {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Expected
    )

    if ($Expected -notmatch '\A[A-Fa-f0-9]{64}\z') {
        throw "Invalid inventory SHA-256 for '$Path'."
    }

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Source file does not exist: '$Path'."
    }

    $actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    if ($actual -ne $Expected) {
        throw "Source file changed after inventory: '$Path'. Rerun the inventory."
    }
}

$root = (Resolve-Path -LiteralPath $RepositoryRoot).ProviderPath
$cataloguePath = Join-Path $root 'catalog\applications'
$schemaPath = Join-Path $root 'software-centre\contracts\application.schema.json'

foreach ($path in @($cataloguePath, $schemaPath, $InventoryPath)) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Required path not found: '$path'. Use the existing repository layout."
    }
}

if (-not (Test-Path -LiteralPath $cataloguePath -PathType Container)) {
    throw "Catalogue path is not a directory: '$cataloguePath'."
}

$inventory = @(Get-Content -LiteralPath $InventoryPath -Raw | ConvertFrom-Json)

if ($inventory.Count -eq 0) {
    throw 'Inventory is empty; no catalogue changes made.'
}

$duplicates = @($inventory | Group-Object ComponentId | Where-Object Count -gt 1)
if ($duplicates.Count -gt 0) {
    throw 'Duplicate component IDs in inventory. Resolve duplicates before continuing.'
}

$candidates = @(
    $inventory |
        Where-Object { $_.Classification -eq 'SelfServiceCandidate' } |
        Sort-Object ComponentId
)

if ($candidates.Count -eq 0) {
    throw 'No SelfServiceCandidate records found. Check the inventory report.'
}

# Full schema validation when Test-Json with -SchemaFile is available.
# Windows PowerShell 5.1 uses the explicit checks below; validate JSON with
# the schema in PowerShell 7 or CI before committing the drafts.
$testJson = Get-Command Test-Json -ErrorAction SilentlyContinue
$canValidateSchema = $null -ne $testJson -and
    $testJson.Parameters.ContainsKey('SchemaFile')

if (-not $canValidateSchema) {
    Write-Warning 'Test-Json -SchemaFile is unavailable. Full schema validation must be performed separately.'
}

# Build and verify every draft before creating any files.
$plan = @(
    foreach ($row in $candidates) {
        $id = [string]$row.ComponentId
        if ($id -cnotmatch '\A[a-z0-9][a-z0-9-]{0,127}\z') {
            throw "Unsafe or invalid component ID: '$id'."
        }

        if ($row.DuplicateId -ne $false -or
            $row.ManifestValid -ne $true -or
            $row.InstallValid -ne $true -or
            $row.ValidateValid -ne $true -or
            $row.UninstallValid -ne $true) {
            throw "Component '$id' has invalid inventory checks."
        }

        if ([string]::IsNullOrWhiteSpace([string]$row.DisplayName) -or
            [string]::IsNullOrWhiteSpace([string]$row.Version)) {
            throw "Component '$id' is missing a display name or release version."
        }

        # The canonical ID need not equal the folder name (e.g. az-copy/azcopy).
        $manifestRelative = ([string]$row.ManifestPath).Replace('\', '/')
        if ($manifestRelative -cnotmatch '\Acomponents/windows/[A-Za-z0-9][A-Za-z0-9._-]*/component\.psd1\z') {
            throw "Unexpected manifest path for '$id': '$manifestRelative'."
        }

        $manifest = Join-Path $root $manifestRelative
        Assert-InventoryHash -Path $manifest -Expected $row.ManifestSHA256
        $componentDirectory = Split-Path -Path $manifest -Parent

        $scriptHashes = [ordered]@{}
        foreach ($verb in @('Install', 'Validate', 'Uninstall', 'Update')) {
            $script = $row.Scripts.$verb
            if ($verb -eq 'Update' -and $script.Exists -ne $true) {
                continue
            }
            $fileName = $verb.ToLowerInvariant() + '.ps1'
            if ($script.Exists -ne $true -or $script.SyntaxValid -ne $true -or
                [string]$script.Path -ne $fileName) {
                throw "Unexpected or invalid $verb script for '$id'."
            }

            Assert-InventoryHash -Path (Join-Path $componentDirectory $fileName) -Expected $script.SHA256
            $scriptHashes[$verb.ToLowerInvariant()] = ([string]$script.SHA256).ToUpperInvariant()
        }

        $platforms = @(
            foreach ($p in @($row.SupportedPlatforms)) {
                $os = ([string]$p.OperatingSystem).ToLowerInvariant()
                $arch = ([string]$p.Architecture).ToLowerInvariant()
                if ($os -notin @('windows', 'linux', 'macos') -or
                    $arch -notin @('x64', 'arm64', 'x86')) {
                    throw "Unsupported platform '$os/$arch' for '$id'."
                }

                [ordered]@{ os = $os; architecture = $arch }
            }
        )
        if ($platforms.Count -eq 0) {
            throw "Component '$id' has no supported platforms."
        }

        $dependencies = @(
            $row.Dependencies | Where-Object { $null -ne $_ } |
                ForEach-Object { [string]$_ } | Sort-Object -Unique
        )
        foreach ($dependency in $dependencies) {
            if ($dependency -cnotmatch '\A[a-z0-9][a-z0-9-]{0,127}\z') {
                throw "Invalid dependency '$dependency' for '$id'."
            }
        }

        # Component versions are not proven vendor product versions.
        # Keep the publication and licence decisions explicitly unresolved.
        $entry = [ordered]@{
            schemaVersion = '1.0'
            id            = $id
            displayName   = [string]$row.DisplayName
            publisher     = [string]$row.Publisher
            category      = [string]$row.Category
            description   = [string]$row.Description
            version       = [ordered]@{
                componentRelease   = [string]$row.Version
                applicationVersion = $null
            }
            component = [ordered]@{
                manifestPath   = $manifestRelative
                manifestSha256 = ([string]$row.ManifestSHA256).ToUpperInvariant()
                scriptHashes   = $scriptHashes
            }
            platforms    = $platforms
            dependencies = $dependencies
            licence = [ordered]@{
                status = 'unreviewed'
                model  = 'unknown'
            }
            access = [ordered]@{
                entitlementIds = @()
                hostModes      = @()
            }
            actions = [ordered]@{
                install   = $false
                uninstall = $false
                update    = $false
            }
            lifecycle = [ordered]@{
                status  = 'draft'
                enabled = $false
            }
            review = [ordered]@{
                classification           = [string]$row.Classification
                riskLevel                = [string]$row.RiskLevel
                packageIntegrityVerified = $false
                portabilityStatus        = [string]$row.PortabilityStatus
                updateCapability         = [string]$row.UpdateCapability
                requiredChecks = @(
                    'ProductMetadataAndVersion'
                    'LicenceAndEntitlements'
                    'ApprovedArtifactIntegrity'
                    'ComponentCodeSigning'
                    'PackageResolverCompatibility'
                    'PersonalAVDCompatibility'
                    'PooledAVDCompatibility'
                    'InstallUninstallUpdateTesting'
                    'SecurityReview'
                )
                inventoryIssues = @(
                    $row.Issues | Where-Object { $null -ne $_ } |
                        ForEach-Object { [string]$_ }
                )
            }
            publication = $null
        }

        $json = $entry | ConvertTo-Json -Depth 20
        if ($canValidateSchema) {
            if (-not (Test-Json -Json $json -SchemaFile $schemaPath -ErrorAction Stop)) {
                throw "Schema validation failed for '$id'."
            }
        }

        $destination = Join-Path $cataloguePath ($id + '.json')
        [PSCustomObject]@{
            Id          = $id
            DisplayName = $entry.displayName
            Destination = $destination
            Json        = $json
        }
    }
)

$created = 0
$preserved = 0
$planned = 0

foreach ($item in $plan) {
    $result = 'Preview'
    if (Test-Path -LiteralPath $item.Destination) {
        # Never replace or reset a manually reviewed catalogue entry.
        $result = 'PreservedExisting'
        $preserved++
    }
    elseif ($Apply -and $PSCmdlet.ShouldProcess($item.Destination, 'Create disabled catalogue draft')) {
        # CreateNew prevents overwriting a file created after the existence check.
        $encoding = [System.Text.UTF8Encoding]::new($false)
        $bytes = $encoding.GetBytes($item.Json + [Environment]::NewLine)
        $stream = [System.IO.File]::Open($item.Destination, [System.IO.FileMode]::CreateNew)
        try {
            $stream.Write($bytes, 0, $bytes.Length)
        }
        finally {
            $stream.Dispose()
        }
        $result = 'CreatedDraft'
        $created++
    }
    else {
        $planned++
        if ($Apply) { $result = 'NotWritten' }
    }

    [PSCustomObject]@{
        ComponentId = $item.Id
        DisplayName = $item.DisplayName
        Result      = $result
        File        = $item.Destination
    }
}

Write-Host ''
Write-Host "Inventory records : $($inventory.Count)"
Write-Host "Draft candidates   : $($candidates.Count)"
Write-Host "Created drafts     : $created"
Write-Host "Preserved existing : $preserved"
Write-Host "Not written        : $planned"
Write-Host 'No applications approved, published, enabled or installed.'
