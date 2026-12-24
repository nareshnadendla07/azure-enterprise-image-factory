#Requires -Version 5.1
<#
.SYNOPSIS
    Enterprise App Store component inventory v2.0 (report only).
.DESCRIPTION
    Reads PSD1 metadata and parses scripts without executing them.
    Does not download packages, approve applications or modify components.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Get-Location).Path,
    [string]$ReportDirectory = (Join-Path ([IO.Path]::GetTempPath()) 'EnterpriseAppStore-Inventory')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$componentRoot = Join-Path $root 'components/windows'
if (-not (Test-Path -LiteralPath $componentRoot -PathType Container)) { throw "Missing $componentRoot" }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null

function Get-Value {
    param($Data, [string[]]$Paths, $Default = $null)
    foreach ($path in $Paths) {
        $v = $Data
        foreach ($key in ($path -split '\.')) {
            if ($v -is [System.Collections.IDictionary] -and $v.Contains($key)) { $v = $v[$key] }
            else { $v = $null; break }
        }
        if ($null -ne $v -and -not ($v -is [string] -and [string]::IsNullOrWhiteSpace($v))) { return , $v }
    }
    return , $Default
}
function Get-Classification {
    param([string]$Name)
    $n = ($Name.ToLowerInvariant() -replace '[^a-z0-9]', '')
    switch -Regex ($n) {
        '^(sysprep|intuneblocker|nuixgoldimage)' { return 'ImageBuildOnly' }
        '^(desktopshortcuts|install.*config|avdconfiguration|allcustodianpaths|browserdownloadpath|fslogix|strongcrypto|dotnet35|enabledotnet35|enabledontnet35|windowsfeatures|windowsplatformbaseline|updated?explorer|updatewindowsexplorer)|logon$' { return 'PlatformManaged' }
        '^(beyondcompare|bulkrenameutility|bru|snagit|treesize|filezillapro|acrobatpro|edisco|expresstransfer|outlookpstviewer)' { return 'LicenceReview' }
        '^(nuix|oracleclient|openssl|powershell|azmodules|ibmasperaconnect|custom|remotedesktop)' { return 'AdministratorControlled' }
        '^(7zip|putty|rdcman|powerbidesktop|git|vscode|azurecli|azcopy|ssms|python(launcher|[0-9]+)?|notepadplusplus)$' { return 'SelfServiceCandidate' }
        default { return 'ManualReview' }
    }
}
$rules = [ordered]@{
    Restart            = '(?i)\b(Restart-Computer|Stop-Computer|shutdown(?:\.exe)?)\b'
    ScheduledTask      = '(?i)\b(Register-ScheduledTask|Unregister-ScheduledTask|schtasks(?:\.exe)?)\b'
    ServiceChange      = '(?i)\b(New-Service|Set-Service|Stop-Service|Restart-Service|sc\.exe)\b'
    RegistryChange     = '(?i)\b(Set-ItemProperty|New-ItemProperty|Remove-ItemProperty|reg\.exe)\b'
    SecurityChange     = '(?i)\b(Set-MpPreference|Add-MpPreference|Set-NetFirewallProfile|Disable-NetFirewallRule|Add-LocalGroupMember|Remove-LocalGroupMember)\b'
    DynamicExecution   = '(?i)\b(Invoke-Expression|iex)\b'
    RecursiveDeletion  = '(?im)\bRemove-Item\b[^\r\n]*-Recurse'
    ExternalDownload   = '(?i)\b(Invoke-WebRequest|Invoke-RestMethod|Start-BitsTransfer|curl(?:\.exe)?)\b'
    UserProfile        = '(?i)(HKCU:|HKEY_CURRENT_USER|USERPROFILE|APPDATA)'
    ProcessTermination = '(?i)\b(Stop-Process|taskkill(?:\.exe)?)\b'
    ImagePreparation   = '(?i)\bsysprep(?:\.exe)?\b'
    WindowsFeature     = '(?i)\b(Enable-WindowsOptionalFeature|Disable-WindowsOptionalFeature|Install-WindowsFeature|dism(?:\.exe)?)\b'
    AzureDependency    = '(?i)\b(Get-AzStorage\w*|New-AzStorageContext|Connect-AzAccount|Get-AzKeyVaultSecret)\b|blob\.core\.windows\.net'
    AWSDependency      = '(?i)\b(Read-S3Object|Get-S3Object|aws\s+s3)\b'
    GCPDependency      = '(?i)\b(gsutil|gcloud\s+storage)\b'
}
function Test-ScriptFile {
    param([string]$Folder, [string]$RelativePath)
    $r = [ordered]@{ Path = $RelativePath; Exists = $false; SyntaxValid = $false; SHA256 = $null; Signature = 'NotChecked'; Errors = @(); Indicators = @() }
    try {
        if ([IO.Path]::IsPathRooted($RelativePath) -or $RelativePath -match '(^|[\\/])\.\.([\\/]|$)|:') { throw 'Unsafe script path' }
        $p = [IO.Path]::GetFullPath((Join-Path $Folder $RelativePath))
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw 'Script missing' }
        # Reject reparse points in the script path, including intermediate directories.
        $item = Get-Item -LiteralPath $p -Force
        $cursor = $item
        while ($null -ne $cursor) {
            if ($cursor.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Reparse point requires manual review' }
            if ($cursor.FullName -eq $Folder) { break }
            if ($cursor -is [IO.FileInfo]) { $cursor = $cursor.Directory } else { $cursor = $cursor.Parent }
        }
        $r.Exists = $true
        $tokens = $null; $errors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($p, [ref]$tokens, [ref]$errors)
        $r.Errors = @($errors | ForEach-Object { $_.Message })
        $r.SyntaxValid = ($r.Errors.Count -eq 0)
        $r.SHA256 = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
        try { $r.Signature = (Get-AuthenticodeSignature -LiteralPath $p).Status.ToString() } catch { $r.Signature = 'CheckUnavailable' }
        $content = Get-Content -LiteralPath $p -Raw
        $r.Indicators = @($rules.Keys | Where-Object { $content -match $rules[$_] })
    }
    catch { $r.Errors += $_.Exception.Message }
    [pscustomobject]$r
}
$folders = @(Get-ChildItem -LiteralPath $componentRoot -Directory -Force | Sort-Object Name)
if ($folders.Count -eq 0) { throw 'No component directories found' }
$results = @(foreach ($folder in $folders) {
        Write-Host "Assessing $($folder.Name)"
        $issues = [System.Collections.Generic.List[string]]::new()
        $m = @{}; $valid = $false; $manifestHash = $null
        $mp = Join-Path $folder.FullName 'component.psd1'
        try {
            if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Component directory is a reparse point' }
            $mi = Get-Item -LiteralPath $mp -Force
            if ($mi.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Manifest is a reparse point' }
            $m = Import-PowerShellDataFile -LiteralPath $mp
            $manifestHash = (Get-FileHash -LiteralPath $mp -Algorithm SHA256).Hash
            $valid = $true
        }
        catch { $issues.Add("Manifest: $($_.Exception.Message)") }
        $id = [string](Get-Value $m @('Component.Id', 'Id', 'ComponentId') $folder.Name)
        $name = [string](Get-Value $m @('Component.DisplayName', 'DisplayName', 'Name') $folder.Name)
        $version = [string](Get-Value $m @('Release.Version', 'Version', 'Component.Version') 'Unknown')
        $publisher = [string](Get-Value $m @('Component.Publisher', 'Publisher', 'Package.ExpectedPublisher') 'Unknown')
        $class = Get-Classification $id
        if ($class -eq 'ManualReview') { $class = Get-Classification $folder.Name }
        $scripts = [ordered]@{}
        foreach ($action in @('Install', 'Uninstall', 'Validate', 'Update')) {
            $default = if ($action -eq 'Update') { '' } else { "$($action.ToLowerInvariant()).ps1" }
            $path = [string](Get-Value $m @("Scripts.$action") $default)
            if ($path -and -not ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                $scripts[$action] = Test-ScriptFile $folder.FullName $path
            }
            else { $scripts[$action] = [pscustomobject]@{Path = $path; Exists = $false; SyntaxValid = $false; SHA256 = $null; Signature = 'NotChecked'; Errors = @(); Indicators = @() } }
            if ($action -ne 'Update' -or $path) {
                if (-not $scripts[$action].SyntaxValid) { $issues.Add("$action script missing or invalid") }
                if ($scripts[$action].Signature -ne 'Valid') { $issues.Add("$action signature not validated") }
            }
        }
        $indicators = @($scripts.Values | ForEach-Object { $_.Indicators } | Sort-Object -Unique)
        $source = [string](Get-Value $m @('Package.SourceType', 'Package.Provider') 'Unknown')
        $repository = [string](Get-Value $m @('Package.Repository') '')
        $artifact = [string](Get-Value $m @('Package.ArtifactPath', 'Package.BlobName', 'Package.ObjectKey', 'Package.Key') '')
        $hash = [string](Get-Value $m @('Package.SHA256', 'Package.ExpectedSHA256', 'Package.Hash.SHA256', 'Package.Hash') '')
        $hashStatus = if (-not $hash) { 'Missing' } elseif ($hash -match '^[a-fA-F0-9]{64}$') { 'DeclaredFormatValid' } else { 'InvalidFormat' }
        if ($hashStatus -ne 'DeclaredFormatValid') { $issues.Add("Package SHA256: $hashStatus") }
        $provider = switch -Regex ($source) {
            'azure|blob' { 'Azure'; break }
            'aws|s3' { 'S3Compatible'; break }
            'gcp|google|gcs' { 'GCP'; break }
            'local|file|smb|unc' { 'FileSystem'; break }
            'https|http' { 'HTTP'; break }
            default { if ($repository -and $artifact) { 'LogicalRepository' } else { 'Unknown' } }
        }
        $cloudIndicators = @($indicators | Where-Object { $_ -match 'Dependency$' })
        $portability = if ($cloudIndicators.Count -gt 0) { 'ScriptAdapterReview' } elseif ($provider -eq 'LogicalRepository') { 'LogicalReferenceReview' } elseif ($provider -eq 'Unknown') { 'Unknown' } else { 'PackageResolverRequired' }
        if ($portability -ne 'LogicalReferenceReview') { $issues.Add("Portability: $portability") }
        if ($version -eq 'Unknown') { $issues.Add('Version missing') }
        if ($publisher -eq 'Unknown') { $issues.Add('Publisher missing') }
        $platforms = Get-Value $m @('SupportedPlatforms') @()
        $reboot = Get-Value $m @('Installation.RebootExitCodes') @()
        $high = @($indicators | Where-Object { $_ -in @('Restart', 'SecurityChange', 'DynamicExecution', 'RecursiveDeletion', 'ImagePreparation') }).Count -gt 0
        $risk = if ($high -or $class -in @('PlatformManaged', 'ImageBuildOnly', 'AdministratorControlled')) { 'High' } elseif ($indicators.Count) { 'Medium' } else { 'Unassessed' }
        $readiness = if ($class -in @('PlatformManaged', 'ImageBuildOnly')) { 'ExcludedFromStore' } elseif (-not $valid -or -not $scripts.Install.SyntaxValid -or -not $scripts.Validate.SyntaxValid) { 'Blocked' } elseif ($risk -eq 'High') { 'SecurityReviewRequired' } elseif ($class -eq 'LicenceReview') { 'LicenceReviewRequired' } else { 'ReviewRequired' }
        [pscustomobject][ordered]@{
            ComponentId = $id; ComponentFolder = $folder.Name; DisplayName = $name; Version = $version; Publisher = $publisher
            Category = (Get-Value $m @('Component.Category', 'Category') 'Unclassified')
            Description = (Get-Value $m @('Component.Description', 'Description') '')
            Classification = $class; RiskLevel = $risk; CatalogueStatus = $readiness; DuplicateId = $false
            ManifestValid = $valid; ManifestPath = "components/windows/$($folder.Name)/component.psd1"; ManifestSHA256 = $manifestHash
            SupportedPlatforms = $platforms; Dependencies = (Get-Value $m @('Dependencies', 'Component.Dependencies', 'Requirements.Dependencies') @())
            PackageSourceType = $source; PackageProvider = $provider; PackageRepository = $repository; ArtifactPath = $artifact
            PackageContainer = (Get-Value $m @('Package.Container', 'Package.Bucket') '')
            InstallerType = (Get-Value $m @('Package.InstallerType') 'Unknown'); PackageSHA256 = $hash; PackageHashStatus = $hashStatus; PackageIntegrityVerified = $false
            PortabilityStatus = $portability; RebootExitCodes = $reboot; RestartDetected = ('Restart' -in $indicators); ScheduledTaskDetected = ('ScheduledTask' -in $indicators)
            InstallValid = $scripts.Install.SyntaxValid; UninstallValid = $scripts.Uninstall.SyntaxValid; ValidateValid = $scripts.Validate.SyntaxValid; UpdateScriptValid = $scripts.Update.SyntaxValid
            UpdateCapability = $(if ($scripts.Update.SyntaxValid) { 'ExplicitScriptReview' } else { 'UpgradeViaInstallNotVerified' })
            Scripts = $scripts; RiskIndicators = $indicators; Issues = $issues.ToArray()
            Approved = $false; Published = $false; Enabled = $false; AllowInstall = $false; AllowUninstall = $false; AllowUpdate = $false; PersonalAVDApproved = $false; PooledAVDApproved = $false
        }
    })
foreach ($group in @($results | Group-Object ComponentId | Where-Object Count -gt 1)) {
    foreach ($r in $group.Group) { $r.DuplicateId = $true; $r.CatalogueStatus = 'Blocked'; $r.Issues += 'Duplicate component ID' }
}
$summary = [pscustomobject]@{
    InventoryVersion = '2.0'; AssessmentDate = (Get-Date).ToString('o'); TotalComponents = $results.Count
    ValidManifests = @($results | Where-Object ManifestValid).Count
    ValidInstallScripts = @($results | Where-Object InstallValid).Count
    ValidUninstallScripts = @($results | Where-Object UninstallValid).Count
    ValidValidationScripts = @($results | Where-Object ValidateValid).Count
    DuplicateIdRecords = @($results | Where-Object DuplicateId).Count
    DeclaredValidHashFormat = @($results | Where-Object PackageHashStatus -eq 'DeclaredFormatValid').Count
    ApprovedApplications = 0; PublishedApplications = 0
    Classification = @($results | Group-Object Classification | Select-Object Name, Count)
    Readiness = @($results | Group-Object CatalogueStatus | Select-Object Name, Count)
    PackageProviders = @($results | Group-Object PackageProvider | Select-Object Name, Count)
}
$json = Join-Path $ReportDirectory "Component-Inventory-$stamp.json"
ConvertTo-Json -InputObject $results -Depth 20 | Set-Content -LiteralPath $json -Encoding UTF8
$results | Select-Object ComponentId, ComponentFolder, DisplayName, Version, Publisher, Category, Classification, RiskLevel, CatalogueStatus, DuplicateId, ManifestValid, InstallValid, UninstallValid, ValidateValid, UpdateScriptValid, UpdateCapability, PackageProvider, PackageHashStatus, PortabilityStatus, Approved, Published, Enabled, AllowInstall, AllowUninstall, AllowUpdate, PersonalAVDApproved, PooledAVDApproved, @{n = 'RiskIndicators'; e = { $_.RiskIndicators -join '; ' } }, @{n = 'Issues'; e = { $_.Issues -join '; ' } } | Export-Csv -LiteralPath (Join-Path $ReportDirectory "Component-Review-$stamp.csv") -NoTypeInformation -Encoding UTF8
$results | Select-Object ComponentId, PackageSourceType, PackageProvider, PackageRepository, PackageContainer, ArtifactPath, InstallerType, PackageHashStatus, PortabilityStatus | Export-Csv -LiteralPath (Join-Path $ReportDirectory "Package-Portability-$stamp.csv") -NoTypeInformation -Encoding UTF8
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $ReportDirectory "Component-Summary-$stamp.json") -Encoding UTF8
$summary | Format-List
Write-Host "Reports: $ReportDirectory"
Write-Host 'Inventory only. No application approved, published or installed.'
if ($hashStatus -ne 'DeclaredFormatValid') { $issues.Add("Package SHA256: $hashStatus") }
$provider = switch -Regex ($source) {
    'azure|blob' { 'Azure'; break }
    'aws|s3' { 'S3Compatible'; break }
    'gcp|google|gcs' { 'GCP'; break }
    'local|file|smb|unc' { 'FileSystem'; break }
    'https|http' { 'HTTP'; break }
    default { if ($repository -and $artifact) { 'LogicalRepository' } else { 'Unknown' } }
}
$cloudIndicators = @($indicators | Where-Object { $_ -match 'Dependency$' })
$portability = if ($cloudIndicators.Count -gt 0) { 'ScriptAdapterReview' } elseif ($provider -eq 'LogicalRepository') { 'LogicalReferenceReview' } elseif ($provider -eq 'Unknown') { 'Unknown' } else { 'PackageResolverRequired' }
if ($portability -ne 'LogicalReferenceReview') { $issues.Add("Portability: $portability") }
if ($version -eq 'Unknown') { $issues.Add('Version missing') }
if ($publisher -eq 'Unknown') { $issues.Add('Publisher missing') }
$platforms = Get-Value $m @('SupportedPlatforms') @()
$reboot = Get-Value $m @('Installation.RebootExitCodes') @()
$high = @($indicators | Where-Object { $_ -in @('Restart', 'SecurityChange', 'DynamicExecution', 'RecursiveDeletion', 'ImagePreparation') }).Count -gt 0
$risk = if ($high -or $class -in @('PlatformManaged', 'ImageBuildOnly', 'AdministratorControlled')) { 'High' } elseif ($indicators.Count) { 'Medium' } else { 'Unassessed' }
$readiness = if ($class -in @('PlatformManaged', 'ImageBuildOnly')) { 'ExcludedFromStore' } elseif (-not $valid -or -not $scripts.Install.SyntaxValid -or -not $scripts.Validate.SyntaxValid) { 'Blocked' } elseif ($risk -eq 'High') { 'SecurityReviewRequired' } elseif ($class -eq 'LicenceReview') { 'LicenceReviewRequired' } else { 'ReviewRequired' }
[pscustomobject][ordered]@{
    ComponentId = $id; ComponentFolder = $folder.Name; DisplayName = $name; Version = $version; Publisher = $publisher
    Category = (Get-Value $m @('Component.Category', 'Category') 'Unclassified')
    Description = (Get-Value $m @('Component.Description', 'Description') '')
    Classification = $class; RiskLevel = $risk; CatalogueStatus = $readiness; DuplicateId = $false
    ManifestValid = $valid; ManifestPath = "components/windows/$($folder.Name)/component.psd1"; ManifestSHA256 = $manifestHash
    SupportedPlatforms = $platforms; Dependencies = (Get-Value $m @('Dependencies', 'Component.Dependencies', 'Requirements.Dependencies') @())
    PackageSourceType = $source; PackageProvider = $provider; PackageRepository = $repository; ArtifactPath = $artifact
    PackageContainer = (Get-Value $m @('Package.Container', 'Package.Bucket') '')
    InstallerType = (Get-Value $m @('Package.InstallerType') 'Unknown'); PackageSHA256 = $hash; PackageHashStatus = $hashStatus; PackageIntegrityVerified = $false
    PortabilityStatus = $portability; RebootExitCodes = $reboot; RestartDetected = ('Restart' -in $indicators); ScheduledTaskDetected = ('ScheduledTask' -in $indicators)
    InstallValid = $scripts.Install.SyntaxValid; UninstallValid = $scripts.Uninstall.SyntaxValid; ValidateValid = $scripts.Validate.SyntaxValid; UpdateScriptValid = $scripts.Update.SyntaxValid
    UpdateCapability = $(if ($scripts.Update.SyntaxValid) { 'ExplicitScriptReview' } else { 'UpgradeViaInstallNotVerified' })
    Scripts = $scripts; RiskIndicators = $indicators; Issues = $issues.ToArray()
    Approved = $false; Published = $false; Enabled = $false; AllowInstall = $false; AllowUninstall = $false; AllowUpdate = $false; PersonalAVDApproved = $false; PooledAVDApproved = $false
}

foreach ($group in @($results | Group-Object ComponentId | Where-Object Count -gt 1)) {
    foreach ($r in $group.Group) { $r.DuplicateId = $true; $r.CatalogueStatus = 'Blocked'; $r.Issues += 'Duplicate component ID' }
}
$summary = [pscustomobject]@{
    InventoryVersion = '2.0'; AssessmentDate = (Get-Date).ToString('o'); TotalComponents = $results.Count
    ValidManifests = @($results | Where-Object ManifestValid).Count
    ValidInstallScripts = @($results | Where-Object InstallValid).Count
    ValidUninstallScripts = @($results | Where-Object UninstallValid).Count
    ValidValidationScripts = @($results | Where-Object ValidateValid).Count
    DuplicateIdRecords = @($results | Where-Object DuplicateId).Count
    DeclaredValidHashFormat = @($results | Where-Object PackageHashStatus -eq 'DeclaredFormatValid').Count
    ApprovedApplications = 0; PublishedApplications = 0
    Classification = @($results | Group-Object Classification | Select-Object Name, Count)
    Readiness = @($results | Group-Object CatalogueStatus | Select-Object Name, Count)
    PackageProviders = @($results | Group-Object PackageProvider | Select-Object Name, Count)
}
$json = Join-Path $ReportDirectory "Component-Inventory-$stamp.json"
ConvertTo-Json -InputObject $results -Depth 20 | Set-Content -LiteralPath $json -Encoding UTF8
$results | Select-Object ComponentId, ComponentFolder, DisplayName, Version, Publisher, Category, Classification, RiskLevel, CatalogueStatus, DuplicateId, ManifestValid, InstallValid, UninstallValid, ValidateValid, UpdateScriptValid, UpdateCapability, PackageProvider, PackageHashStatus, PortabilityStatus, Approved, Published, Enabled, AllowInstall, AllowUninstall, AllowUpdate, PersonalAVDApproved, PooledAVDApproved, @{n = 'RiskIndicators'; e = { $_.RiskIndicators -join '; ' } }, @{n = 'Issues'; e = { $_.Issues -join '; ' } } | Export-Csv -LiteralPath (Join-Path $ReportDirectory "Component-Review-$stamp.csv") -NoTypeInformation -Encoding UTF8
$results | Select-Object ComponentId, PackageSourceType, PackageProvider, PackageRepository, PackageContainer, ArtifactPath, InstallerType, PackageHashStatus, PortabilityStatus | Export-Csv -LiteralPath (Join-Path $ReportDirectory "Package-Portability-$stamp.csv") -NoTypeInformation -Encoding UTF8
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $ReportDirectory "Component-Summary-$stamp.json") -Encoding UTF8
$summary | Format-List
Write-Host "Reports: $ReportDirectory"
Write-Host 'Inventory only. No application approved, published or installed.'