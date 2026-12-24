<#
.SYNOPSIS
Audits the Azure Enterprise Image Factory repository.

.DESCRIPTION
Scans Image Factory Windows components and produces a consolidated report
showing:

- Repository/component structure
- Component metadata
- Package information
- Dependencies
- Lifecycle script completeness
- Missing/placeholder SHA-256 values
- Multi-package components
- Licensing/Key Vault configuration
- Scheduled-task components
- Desktop-shortcut components
- Platform/baseline components
- Legacy implementation patterns still requiring cleanup
- Overall TODO/remediation summary

The report is displayed in the console and can also be written to Markdown.

.EXAMPLE
.\tools\Get-ImageFactoryInventory.ps1

.EXAMPLE
.\tools\Get-ImageFactoryInventory.ps1 `
    -RepositoryRoot 'D:\Repos\azure-enterprise-image-factory'

.EXAMPLE
.\tools\Get-ImageFactoryInventory.ps1 `
    -RepositoryRoot 'D:\Repos\azure-enterprise-image-factory' `
    -ReportPath 'D:\Temp\ImageFactory-Inventory.md'
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$RepositoryRoot = (
        Split-Path `
            -Path $PSScriptRoot `
            -Parent
    ),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ComponentsPath = 'components\windows',

    [Parameter()]
    [string]$ReportPath = (
        Join-Path `
            -Path (
                Split-Path `
                    -Path $PSScriptRoot `
                    -Parent
            ) `
            -ChildPath 'ImageFactory-Inventory.md'
    ),

    [Parameter()]
    [switch]$SkipSourceScan
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# -------------------------------------------------------------------------
# Helper functions
# -------------------------------------------------------------------------

function Write-Section {
    param(
        [Parameter(Mandatory)]
        [string]$Title
    )

    Write-Host ''
    Write-Host ('=' * 78)
    Write-Host $Title
    Write-Host ('=' * 78)
}


function Get-RelativePath {
    param(
        [Parameter(Mandatory)]
        [string]$BasePath,

        [Parameter(Mandatory)]
        [string]$Path
    )

    $base = (
        [System.IO.Path]::GetFullPath($BasePath)
    ).TrimEnd('\') + '\'

    $target = [System.IO.Path]::GetFullPath($Path)

    $baseUri = [System.Uri]::new($base)
    $targetUri = [System.Uri]::new($target)

    return (
        [System.Uri]::UnescapeDataString(
            $baseUri.MakeRelativeUri($targetUri).ToString()
        ).Replace('/', '\')
    )
}


function Test-ValidSha256 {
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($null -eq $Value) {
        return $false
    }

    $text = [string]$Value

    return $text -match '^[A-Fa-f0-9]{64}$'
}


function Test-PlaceholderSha256 {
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
        $text -match '(?i)REPLACE|PLACEHOLDER|TODO|ACTUAL.*SHA'
    )
}


function Get-FileTree {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [int]$Depth = 3
    )

    $root = Get-Item -LiteralPath $Path

    $lines = [System.Collections.Generic.List[string]]::new()

    $lines.Add($root.Name)

    function Add-TreeLevel {
        param(
            [string]$CurrentPath,
            [string]$Prefix,
            [int]$CurrentDepth
        )

        if ($CurrentDepth -ge $Depth) {
            return
        }

        $children = @(
            Get-ChildItem `
                -LiteralPath $CurrentPath `
                -Force `
                -ErrorAction SilentlyContinue |
            Sort-Object `
                @{ Expression = { -not $_.PSIsContainer } },
                Name
        )

        for ($i = 0; $i -lt $children.Count; $i++) {
            $child = $children[$i]

            $isLast = $i -eq ($children.Count - 1)

            if ($isLast) {
                $branch = '└── '
                $nextPrefix = "$Prefix    "
            }
            else {
                $branch = '├── '
                $nextPrefix = "$Prefix│   "
            }

            $lines.Add(
                "$Prefix$branch$($child.Name)"
            )

            if ($child.PSIsContainer) {
                Add-TreeLevel `
                    -CurrentPath $child.FullName `
                    -Prefix $nextPrefix `
                    -CurrentDepth ($CurrentDepth + 1)
            }
        }
    }

    Add-TreeLevel `
        -CurrentPath $root.FullName `
        -Prefix '' `
        -CurrentDepth 0

    return $lines
}


function Get-PackageRecords {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Collections.IDictionary]$Manifest
    )

    $records = @()

    #
    # Single-package component.
    #
    if ($Manifest.Contains('Package')) {
        $package = $Manifest.Package

        $packageType = ''

        if (
            $package.Contains('PackageType') -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$package.PackageType
            )
        ) {
            $packageType = [string]$package.PackageType
        }
        elseif (
            $package.Contains('InstallerType') -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$package.InstallerType
            )
        ) {
            $packageType = [string]$package.InstallerType
        }

        $blobName = ''

        if ($package.Contains('BlobName')) {
            $blobName = [string]$package.BlobName
        }

        $sourceType = ''

        if ($package.Contains('SourceType')) {
            $sourceType = [string]$package.SourceType
        }

        $sha256 = ''

        if ($package.Contains('Sha256')) {
            $sha256 = [string]$package.Sha256
        }

        $expectedPublisher = ''

        if ($package.Contains('ExpectedPublisher')) {
            $expectedPublisher = [string](
                $package.ExpectedPublisher
            )
        }

        $records += [PSCustomObject]@{
            Key               = 'Package'
            BlobName          = $blobName
            PackageType       = $packageType
            SourceType        = $sourceType
            Sha256            = $sha256
            ExpectedPublisher = $expectedPublisher
        }
    }

    #
    # Multi-package component.
    #
    if ($Manifest.Contains('Packages')) {
        foreach ($key in $Manifest.Packages.Keys) {
            $package = $Manifest.Packages[$key]

            $packageType = ''

            if (
                $package.Contains('PackageType') -and
                -not [string]::IsNullOrWhiteSpace(
                    [string]$package.PackageType
                )
            ) {
                $packageType = [string]$package.PackageType
            }
            elseif (
                $package.Contains('InstallerType') -and
                -not [string]::IsNullOrWhiteSpace(
                    [string]$package.InstallerType
                )
            ) {
                $packageType = [string]$package.InstallerType
            }

            $blobName = ''

            if ($package.Contains('BlobName')) {
                $blobName = [string]$package.BlobName
            }

            $sourceType = ''

            if ($package.Contains('SourceType')) {
                $sourceType = [string]$package.SourceType
            }

            $sha256 = ''

            if ($package.Contains('Sha256')) {
                $sha256 = [string]$package.Sha256
            }

            $expectedPublisher = ''

            if ($package.Contains('ExpectedPublisher')) {
                $expectedPublisher = [string](
                    $package.ExpectedPublisher
                )
            }

            $records += [PSCustomObject]@{
                Key               = [string]$key
                BlobName          = $blobName
                PackageType       = $packageType
                SourceType        = $sourceType
                Sha256            = $sha256
                ExpectedPublisher = $expectedPublisher
            }
        }
    }

    return @($records)
}


# -------------------------------------------------------------------------
# Validate repository
# -------------------------------------------------------------------------

$RepositoryRoot = (
    Resolve-Path `
        -LiteralPath $RepositoryRoot
).Path

$componentRoot = Join-Path `
    -Path $RepositoryRoot `
    -ChildPath $ComponentsPath

if (-not (
    Test-Path `
        -LiteralPath $componentRoot `
        -PathType Container
)) {
    throw (
        "Windows components directory was not found: '$componentRoot'."
    )
}


# -------------------------------------------------------------------------
# Discover components
# -------------------------------------------------------------------------

$componentDirectories = @(
    Get-ChildItem `
        -LiteralPath $componentRoot `
        -Directory `
        -ErrorAction Stop |
    Sort-Object Name
)

$componentResults = @()
$packageResults = @()
$issues = [System.Collections.Generic.List[object]]::new()


foreach ($directory in $componentDirectories) {

    $manifestPath = Join-Path `
        $directory.FullName `
        'component.psd1'

    $installPath = Join-Path `
        $directory.FullName `
        'install.ps1'

    $validatePath = Join-Path `
        $directory.FullName `
        'validate.ps1'

    $uninstallPath = Join-Path `
        $directory.FullName `
        'uninstall.ps1'

    $hasManifest = Test-Path `
        -LiteralPath $manifestPath `
        -PathType Leaf

    $hasInstall = Test-Path `
        -LiteralPath $installPath `
        -PathType Leaf

    $hasValidate = Test-Path `
        -LiteralPath $validatePath `
        -PathType Leaf

    $hasUninstall = Test-Path `
        -LiteralPath $uninstallPath `
        -PathType Leaf


    if (-not $hasManifest) {
        $issues.Add(
            [PSCustomObject]@{
                Severity  = 'ERROR'
                Component = $directory.Name
                Issue     = 'component.psd1 is missing.'
            }
        )

        continue
    }


    try {
        $manifest = Import-PowerShellDataFile `
            -LiteralPath $manifestPath `
            -ErrorAction Stop
    }
    catch {
        $issues.Add(
            [PSCustomObject]@{
                Severity  = 'ERROR'
                Component = $directory.Name
                Issue     = (
                    'Unable to parse component.psd1: ' +
                    $_.Exception.Message
                )
            }
        )

        continue
    }


    $componentId = if (
        $manifest.ContainsKey('Component')
    ) {
        [string]$manifest.Component.Id
    }
    else {
        ''
    }

    $displayName = if (
        $manifest.ContainsKey('Component')
    ) {
        [string]$manifest.Component.DisplayName
    }
    else {
        ''
    }

    $category = if (
        $manifest.ContainsKey('Component')
    ) {
        [string]$manifest.Component.Category
    }
    else {
        ''
    }

    $publisher = if (
        $manifest.ContainsKey('Component')
    ) {
        [string]$manifest.Component.Publisher
    }
    else {
        ''
    }

    $releaseVersion = if (
        $manifest.ContainsKey('Release')
    ) {
        [string]$manifest.Release.Version
    }
    else {
        ''
    }

    $dependencies = @()

    if ($manifest.ContainsKey('Dependencies')) {
        $dependencies = @($manifest.Dependencies)
    }


    $packages = @(
        Get-PackageRecords `
            -Manifest $manifest
    )


    foreach ($package in $packages) {

        $shaState = 'Not required'

        if (
            $package.SourceType -eq 'AzureStorage' -or
            -not [string]::IsNullOrWhiteSpace($package.BlobName)
        ) {

            if (Test-ValidSha256 -Value $package.Sha256) {
                $shaState = 'Valid'
            }
            elseif (Test-PlaceholderSha256 -Value $package.Sha256) {
                $shaState = 'Missing'
            }
            else {
                $shaState = 'Invalid'
            }
        }

        $packageResults += [PSCustomObject]@{
            Component    = $componentId
            Package      = $package.Key
            BlobName     = $package.BlobName
            PackageType  = $package.PackageType
            SourceType   = $package.SourceType
            Sha256Status = $shaState
            Publisher    = $package.ExpectedPublisher
        }

        if ($shaState -eq 'Missing') {
            $issues.Add(
                [PSCustomObject]@{
                    Severity  = 'TODO'
                    Component = $componentId
                    Issue     = (
                        "SHA-256 is missing for '$($package.BlobName)'."
                    )
                }
            )
        }

        if ($shaState -eq 'Invalid') {
            $issues.Add(
                [PSCustomObject]@{
                    Severity  = 'ERROR'
                    Component = $componentId
                    Issue     = (
                        "SHA-256 is invalid for '$($package.BlobName)'."
                    )
                }
            )
        }
    }


    $hasScheduledTask = $manifest.ContainsKey(
        'ScheduledTask'
    )

    $hasLicensing = (
        $manifest.ContainsKey('Licensing') -or
        $manifest.ContainsKey('Registration')
    )

    $isDesktopShortcut = (
        $manifest.ContainsKey('Configuration') -and
        $manifest.Configuration.ContainsKey('Shortcuts')
    )

    $isPlatformComponent = (
        $category -like '*Windows*' -or
        $componentId -like 'windows-*'
    )


    $componentResults += [PSCustomObject]@{
        Id              = $componentId
        Folder          = $directory.Name
        DisplayName     = $displayName
        Version         = $releaseVersion
        Category        = $category
        Publisher       = $publisher
        PackageCount    = $packages.Count
        Dependencies    = ($dependencies -join ', ')
        Install         = $hasInstall
        Validate        = $hasValidate
        Uninstall       = $hasUninstall
        ScheduledTask   = $hasScheduledTask
        Licensing       = $hasLicensing
        DesktopShortcut = $isDesktopShortcut
        Platform        = $isPlatformComponent
    }


    if (-not $hasInstall) {
        $issues.Add(
            [PSCustomObject]@{
                Severity  = 'ERROR'
                Component = $componentId
                Issue     = 'install.ps1 is missing.'
            }
        )
    }

    if (-not $hasValidate) {
        $issues.Add(
            [PSCustomObject]@{
                Severity  = 'ERROR'
                Component = $componentId
                Issue     = 'validate.ps1 is missing.'
            }
        )
    }

    if (-not $hasUninstall) {
        $issues.Add(
            [PSCustomObject]@{
                Severity  = 'WARN'
                Component = $componentId
                Issue     = 'uninstall.ps1 is missing.'
            }
        )
    }
}


# -------------------------------------------------------------------------
# Source-code legacy pattern scan
# -------------------------------------------------------------------------

$sourceFindings = @()

if (-not $SkipSourceScan) {

    $scriptFiles = @(
        Get-ChildItem `
            -LiteralPath $componentRoot `
            -Filter '*.ps1' `
            -File `
            -Recurse `
            -ErrorAction SilentlyContinue
    )

    $patterns = @(
        @{
            Name    = 'Raw Connect-AzAccount'
            Pattern = '\bConnect-AzAccount\b'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Raw Azure Storage download'
            Pattern = '\bGet-AzStorageBlobContent\b'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Legacy C:\installers path'
            Pattern = 'C:\\installers'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Raw Start-Process'
            Pattern = '\bStart-Process\b'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Invoke-Expression'
            Pattern = '\bInvoke-Expression\b'
            Severity = 'HIGH'
        }

        @{
            Name    = 'Write-Host'
            Pattern = '\bWrite-Host\b'
            Severity = 'INFO'
        }

        @{
            Name    = 'Raw Get-AuthenticodeSignature'
            Pattern = '\bGet-AuthenticodeSignature\b'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Raw Get-FileHash'
            Pattern = '\bGet-FileHash\b'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Local Write-Log function'
            Pattern = 'function\s+Write-Log\b'
            Severity = 'REVIEW'
        }

        @{
            Name    = 'Local administrator test'
            Pattern = 'WindowsBuiltInRole.*Administrator'
            Severity = 'REVIEW'
        }
    )


    foreach ($file in $scriptFiles) {

        $content = Get-Content `
            -LiteralPath $file.FullName `
            -Raw `
            -ErrorAction SilentlyContinue

        if ($null -eq $content) {
            continue
        }

        foreach ($definition in $patterns) {

            $matches = @(
                [regex]::Matches(
                    $content,
                    $definition.Pattern,
                    [System.Text.RegularExpressions.RegexOptions]::
                        IgnoreCase
                )
            )

            if ($matches.Count -gt 0) {
                $sourceFindings += [PSCustomObject]@{
                    Severity = $definition.Severity
                    Finding  = $definition.Name
                    File     = Get-RelativePath `
                        -BasePath $RepositoryRoot `
                        -Path $file.FullName
                    Count    = $matches.Count
                }
            }
        }
    }
}


# -------------------------------------------------------------------------
# Dependency validation
# -------------------------------------------------------------------------

$knownComponentIds = @(
    $componentResults.Id |
        Where-Object {
            -not [string]::IsNullOrWhiteSpace($_)
        }
)

foreach ($component in $componentResults) {

    if ([string]::IsNullOrWhiteSpace(
        $component.Dependencies
    )) {
        continue
    }

    foreach (
        $dependency in
        ($component.Dependencies -split ',\s*')
    ) {
        if (
            -not [string]::IsNullOrWhiteSpace($dependency) -and
            $dependency -notin $knownComponentIds
        ) {
            $issues.Add(
                [PSCustomObject]@{
                    Severity  = 'WARN'
                    Component = $component.Id
                    Issue     = (
                        "Dependency '$dependency' does not match " +
                        'a discovered component ID.'
                    )
                }
            )
        }
    }
}


# -------------------------------------------------------------------------
# Duplicate component IDs
# -------------------------------------------------------------------------

$duplicateIds = @(
    $componentResults |
        Group-Object Id |
        Where-Object {
            $_.Name -and
            $_.Count -gt 1
        }
)

foreach ($duplicate in $duplicateIds) {
    $issues.Add(
        [PSCustomObject]@{
            Severity  = 'ERROR'
            Component = $duplicate.Name
            Issue     = (
                "Duplicate component ID found in $($duplicate.Count) folders."
            )
        }
    )
}


# -------------------------------------------------------------------------
# Console output
# -------------------------------------------------------------------------

Write-Section 'IMAGE FACTORY REPOSITORY'

Write-Host "Repository : $RepositoryRoot"
Write-Host "Components : $componentRoot"
Write-Host "Report     : $ReportPath"


Write-Section 'COMPONENT TREE'

Get-FileTree `
    -Path $componentRoot `
    -Depth 2 |
ForEach-Object {
    Write-Host $_
}


Write-Section 'COMPONENT SUMMARY'

$componentResults |
    Format-Table `
        Id,
        Version,
        Category,
        PackageCount,
        Install,
        Validate,
        Uninstall `
        -AutoSize


Write-Section 'PACKAGE SUMMARY'

$packageResults |
    Format-Table `
        Component,
        Package,
        PackageType,
        BlobName,
        Sha256Status `
        -AutoSize


Write-Section 'SPECIAL COMPONENTS'

Write-Host (
    'Scheduled task components : {0}' -f
    @($componentResults | Where-Object ScheduledTask).Count
)

Write-Host (
    'Licensing components      : {0}' -f
    @($componentResults | Where-Object Licensing).Count
)

Write-Host (
    'Desktop shortcut sets     : {0}' -f
    @($componentResults | Where-Object DesktopShortcut).Count
)

Write-Host (
    'Platform components       : {0}' -f
    @($componentResults | Where-Object Platform).Count
)

Write-Host (
    'Multi-package components  : {0}' -f
    @($componentResults | Where-Object { $_.PackageCount -gt 1 }).Count
)


Write-Section 'ISSUES / TODO'

if ($issues.Count -eq 0) {
    Write-Host 'No manifest/lifecycle issues detected.'
}
else {
    $issues |
        Sort-Object Severity, Component |
        Format-Table `
            Severity,
            Component,
            Issue `
            -Wrap `
            -AutoSize
}


if (-not $SkipSourceScan) {
    Write-Section 'LEGACY / SOURCE REVIEW'

    if ($sourceFindings.Count -eq 0) {
        Write-Host 'No legacy implementation patterns detected.'
    }
    else {
        $sourceFindings |
            Sort-Object Severity, Finding, File |
            Format-Table `
                Severity,
                Finding,
                Count,
                File `
                -Wrap `
                -AutoSize
    }
}


# -------------------------------------------------------------------------
# Overall metrics
# -------------------------------------------------------------------------

$totalComponents = $componentResults.Count

$completeLifecycle = @(
    $componentResults |
        Where-Object {
            $_.Install -and
            $_.Validate -and
            $_.Uninstall
        }
).Count

$missingHashes = @(
    $packageResults |
        Where-Object {
            $_.Sha256Status -eq 'Missing'
        }
).Count

$invalidHashes = @(
    $packageResults |
        Where-Object {
            $_.Sha256Status -eq 'Invalid'
        }
).Count


Write-Section 'OVERALL STATUS'

Write-Host "Components discovered       : $totalComponents"
Write-Host "Complete lifecycle          : $completeLifecycle / $totalComponents"
Write-Host "Packages discovered         : $($packageResults.Count)"
Write-Host "Missing approved SHA-256    : $missingHashes"
Write-Host "Invalid SHA-256             : $invalidHashes"
Write-Host "Issues / TODOs              : $($issues.Count)"
Write-Host "Source review findings      : $($sourceFindings.Count)"


# -------------------------------------------------------------------------
# Markdown report
# -------------------------------------------------------------------------

$report = [System.Collections.Generic.List[string]]::new()

$report.Add('# Azure Enterprise Image Factory Inventory')
$report.Add('')
$report.Add(
    "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
)
$report.Add('')
$report.Add("Repository: ``$RepositoryRoot``")
$report.Add('')

$report.Add('## Current Status')
$report.Add('')
$report.Add('| Metric | Value |')
$report.Add('|---|---:|')
$report.Add("| Components | $totalComponents |")
$report.Add(
    "| Complete lifecycle | $completeLifecycle / $totalComponents |"
)
$report.Add("| Packages | $($packageResults.Count) |")
$report.Add("| Missing SHA-256 | $missingHashes |")
$report.Add("| Invalid SHA-256 | $invalidHashes |")
$report.Add("| Issues / TODOs | $($issues.Count) |")
$report.Add('')


$report.Add('## Component Tree')
$report.Add('')
$report.Add('```text')

foreach (
    $line in
    Get-FileTree -Path $componentRoot -Depth 2
) {
    $report.Add($line)
}

$report.Add('```')
$report.Add('')


$report.Add('## Components')
$report.Add('')
$report.Add(
    '| Component | Version | Category | Packages | Install | Validate | Uninstall |'
)
$report.Add(
    '|---|---|---|---:|---|---|---|'
)

foreach ($component in $componentResults) {
    $report.Add(
        "| $($component.Id) | " +
        "$($component.Version) | " +
        "$($component.Category) | " +
        "$($component.PackageCount) | " +
        "$($component.Install) | " +
        "$($component.Validate) | " +
        "$($component.Uninstall) |"
    )
}

$report.Add('')


$report.Add('## Packages')
$report.Add('')
$report.Add(
    '| Component | Package | Type | Blob | SHA-256 |'
)
$report.Add(
    '|---|---|---|---|---|'
)

foreach ($package in $packageResults) {
    $report.Add(
        "| $($package.Component) | " +
        "$($package.Package) | " +
        "$($package.PackageType) | " +
        "$($package.BlobName) | " +
        "$($package.Sha256Status) |"
    )
}

$report.Add('')


$report.Add('## Dependencies')
$report.Add('')
$report.Add('| Component | Dependencies |')
$report.Add('|---|---|')

foreach (
    $component in
    $componentResults |
        Where-Object {
            -not [string]::IsNullOrWhiteSpace(
                $_.Dependencies
            )
        }
) {
    $report.Add(
        "| $($component.Id) | $($component.Dependencies) |"
    )
}

$report.Add('')


$report.Add('## Special Components')
$report.Add('')

$report.Add(
    "- Scheduled-task components: **$(@(
        $componentResults |
            Where-Object ScheduledTask
    ).Count)**"
)

$report.Add(
    "- Licensing/secret components: **$(@(
        $componentResults |
            Where-Object Licensing
    ).Count)**"
)

$report.Add(
    "- Desktop shortcut components: **$(@(
        $componentResults |
            Where-Object DesktopShortcut
    ).Count)**"
)

$report.Add(
    "- Windows/platform components: **$(@(
        $componentResults |
            Where-Object Platform
    ).Count)**"
)

$report.Add(
    "- Multi-package components: **$(@(
        $componentResults |
            Where-Object {
                $_.PackageCount -gt 1
            }
    ).Count)**"
)

$report.Add('')


$report.Add('## Issues and Remaining Work')
$report.Add('')

if ($issues.Count -eq 0) {
    $report.Add('No component issues detected.')
}
else {
    $report.Add('| Severity | Component | Issue |')
    $report.Add('|---|---|---|')

    foreach (
        $issue in
        $issues |
            Sort-Object Severity, Component
    ) {
        $safeIssue = (
            [string]$issue.Issue
        ).Replace('|', '\|')

        $report.Add(
            "| $($issue.Severity) | " +
            "$($issue.Component) | " +
            "$safeIssue |"
        )
    }
}

$report.Add('')


if (-not $SkipSourceScan) {

    $report.Add('## Source Code Review')
    $report.Add('')

    if ($sourceFindings.Count -eq 0) {
        $report.Add(
            'No legacy source-code patterns detected.'
        )
    }
    else {
        $report.Add(
            '| Severity | Finding | Count | File |'
        )

        $report.Add(
            '|---|---|---:|---|'
        )

        foreach (
            $finding in
            $sourceFindings |
                Sort-Object Severity, Finding, File
        ) {
            $report.Add(
                "| $($finding.Severity) | " +
                "$($finding.Finding) | " +
                "$($finding.Count) | " +
                "``$($finding.File)`` |"
            )
        }
    }

    $report.Add('')
}


$report.Add('## Recommended Next Steps')
$report.Add('')

$report.Add(
    '1. Resolve all missing or placeholder SHA-256 values.'
)

$report.Add(
    '2. Complete missing install/validate/uninstall lifecycle scripts.'
)

$report.Add(
    '3. Review dependency names against actual component IDs.'
)

$report.Add(
    '4. Remove remaining direct Azure authentication and storage download code from individual components.'
)

$report.Add(
    '5. Replace remaining raw Start-Process calls with ImageFactory.Component process helpers where applicable.'
)

$report.Add(
    '6. Remove any remaining Invoke-Expression usage.'
)

$report.Add(
    '7. Remove remaining C:\installers dependencies from persistent runtime components.'
)

$report.Add(
    '8. Run the complete Pester unit-test suite.'
)

$report.Add(
    '9. Add component-manifest/schema validation.'
)

$report.Add(
    '10. Build standard component templates for MSI, EXE, ZIP, scheduled-task, multi-artifact and configuration components.'
)

$report.Add(
    '11. Create the final Windows component orchestrator.'
)

$report.Add(
    '12. Integrate the component orchestrator into the Packer image-build pipeline.'
)

$report.Add(
    '13. Run final image validation before Sysprep.'
)

$report.Add(
    '14. Run the consolidated Windows image-finalization/Sysprep workflow.'
)


# -------------------------------------------------------------------------
# Save report
# -------------------------------------------------------------------------

$reportDirectory = Split-Path `
    -Path $ReportPath `
    -Parent

if (-not (
    Test-Path `
        -LiteralPath $reportDirectory `
        -PathType Container
)) {
    New-Item `
        -Path $reportDirectory `
        -ItemType Directory `
        -Force |
    Out-Null
}

$report |
    Set-Content `
        -LiteralPath $ReportPath `
        -Encoding UTF8

Write-Host ''
Write-Host (
    "Inventory report generated: $ReportPath"
)