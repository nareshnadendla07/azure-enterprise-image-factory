#Requires -Version 5.1

[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Get-Location).Path,

    [string]$ReportDirectory = (
        Join-Path $env:TEMP 'SoftwareCentre-Assessment'
    )
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# STEP 1 - VALIDATE REPOSITORY
# ============================================================

$RepositoryRoot = (Resolve-Path -LiteralPath $RepositoryRoot).Path

$requiredDirectories = @(
    'catalog'
    'components'
    'docs'
    'manifests'
    'monitoring'
    'operations'
    'orchestration'
    'packer'
    'pipelines'
    'releases'
    'schemas'
    'scripts'
    'security'
    'shared'
    'terraform'
    'tests'
)

$extendedDirectories = @(
    'catalog/applications'
    'catalog/entitlements'

    'docs/software-centre'

    'operations/software-centre/runbooks'

    'pipelines/software-centre'

    'software-centre'
    'software-centre/agent'
    'software-centre/api'
    'software-centre/portal'
    'software-centre/contracts'
    'software-centre/installer-engine'

    'terraform/software-centre'
    'terraform/software-centre/modules'
    'terraform/software-centre/environments/dev'
    'terraform/software-centre/environments/test'
    'terraform/software-centre/environments/prod'

    'tests/software-centre/unit'
    'tests/software-centre/integration'
    'tests/software-centre/security'
    'tests/software-centre/smoke'
)

Write-Host ''
Write-Host ('=' * 75) -ForegroundColor Cyan
Write-Host 'ENTERPRISE SOFTWARE CENTRE - REPOSITORY VALIDATION'
Write-Host ('=' * 75) -ForegroundColor Cyan

Write-Host "Repository : $RepositoryRoot"
Write-Host "Date       : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"

# ============================================================
# STEP 2 - CHECK DIRECTORY STRUCTURE
# ============================================================

$results = @(
    foreach ($category in @('Existing', 'Extended')) {

        if ($category -eq 'Existing') {
            $directories = $requiredDirectories
        }
        else {
            $directories = $extendedDirectories
        }

        foreach ($directory in $directories) {

            $path = Join-Path $RepositoryRoot $directory

            $exists = Test-Path `
                -LiteralPath $path `
                -PathType Container

            $status = 'MISSING'

            if ($exists) {
                $status = 'PASS'
            }

            [PSCustomObject]@{
                Category  = $category
                Directory = $directory
                Exists    = $exists
                Status    = $status
                FullPath  = $path
            }
        }
    }
)

# ============================================================
# STEP 3 - DISPLAY EXISTING STRUCTURE
# ============================================================

Write-Host ''
Write-Host 'EXISTING REPOSITORY STRUCTURE' -ForegroundColor Cyan
Write-Host ('-' * 75)

$results |
    Where-Object Category -eq 'Existing' |
    Format-Table Directory, Status -AutoSize

# ============================================================
# STEP 4 - DISPLAY EXTENDED STRUCTURE
# ============================================================

Write-Host ''
Write-Host 'EXTENDED SOFTWARE CENTRE STRUCTURE' -ForegroundColor Cyan
Write-Host ('-' * 75)

foreach ($result in $results) {

    if ($result.Category -ne 'Extended') {
        continue
    }

    if ($result.Exists) {
        Write-Host "[PASS]    $($result.Directory)" `
            -ForegroundColor Green
    }
    else {
        Write-Host "[MISSING] $($result.Directory)" `
            -ForegroundColor Red
    }
}

# ============================================================
# STEP 5 - GENERATE DIRECTORY TREE
# ============================================================

Write-Host ''
Write-Host 'SOFTWARE CENTRE DIRECTORY TREE' -ForegroundColor Cyan
Write-Host ('-' * 75)

$treeRoots = @(
    'catalog/applications'
    'catalog/entitlements'
    'docs/software-centre'
    'operations/software-centre'
    'pipelines/software-centre'
    'software-centre'
    'terraform/software-centre'
    'tests/software-centre'
)

$treeReport = @(
    foreach ($directory in $treeRoots) {

        $path = Join-Path $RepositoryRoot $directory

        ''
        ('=' * 75)
        $directory
        ('=' * 75)

        if (Test-Path -LiteralPath $path -PathType Container) {

            & tree.com $path /F /A

        }
        else {
            '[DIRECTORY MISSING]'
        }
    }
)

$treeReport | ForEach-Object {
    Write-Host $_
}

# ============================================================
# STEP 6 - CALCULATE SUMMARY
# ============================================================

$existingResults = @(
    $results | Where-Object Category -eq 'Existing'
)

$extendedResults = @(
    $results | Where-Object Category -eq 'Extended'
)

$existingPassed = @(
    $existingResults | Where-Object Exists -eq $true
).Count

$extendedPassed = @(
    $extendedResults | Where-Object Exists -eq $true
).Count

$missing = @(
    $results | Where-Object Exists -eq $false
)

$overallStatus = 'PASS'

if ($missing.Count -gt 0) {
    $overallStatus = 'FAIL'
}

$summary = [PSCustomObject]@{
    Repository        = $RepositoryRoot
    AssessmentDate    = (Get-Date).ToString('o')
    ExistingExpected  = $requiredDirectories.Count
    ExistingPassed    = $existingPassed
    ExtendedExpected  = $extendedDirectories.Count
    ExtendedPassed    = $extendedPassed
    TotalChecked      = $results.Count
    TotalPassed       = ($existingPassed + $extendedPassed)
    TotalMissing      = $missing.Count
    OverallStatus     = $overallStatus
}

# ============================================================
# STEP 7 - EXPORT EVIDENCE
# ============================================================

New-Item `
    -Path $ReportDirectory `
    -ItemType Directory `
    -Force |
    Out-Null

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

$csvPath = Join-Path $ReportDirectory `
    "Repository-Validation-$timestamp.csv"

$jsonPath = Join-Path $ReportDirectory `
    "Repository-Validation-$timestamp.json"

$treePath = Join-Path $ReportDirectory `
    "SoftwareCentre-Tree-$timestamp.txt"

$summaryPath = Join-Path $ReportDirectory `
    "Repository-Summary-$timestamp.txt"

$results |
    Export-Csv `
        -Path $csvPath `
        -NoTypeInformation `
        -Encoding UTF8

[PSCustomObject]@{
    Summary     = $summary
    Directories = $results
} |
    ConvertTo-Json -Depth 10 |
    Set-Content -Path $jsonPath -Encoding UTF8

$treeReport |
    Set-Content -Path $treePath -Encoding UTF8

$summary |
    Format-List |
    Out-String |
    Set-Content -Path $summaryPath -Encoding UTF8

# ============================================================
# STEP 8 - FINAL SUMMARY
# ============================================================

Write-Host ''
Write-Host ('=' * 75) -ForegroundColor Cyan
Write-Host 'VALIDATION SUMMARY'
Write-Host ('=' * 75) -ForegroundColor Cyan

Write-Host "Existing directories : $existingPassed / $($requiredDirectories.Count)"
Write-Host "Extended directories : $extendedPassed / $($extendedDirectories.Count)"
Write-Host "Total checked        : $($results.Count)"
Write-Host "Total missing        : $($missing.Count)"

if ($overallStatus -eq 'PASS') {

    Write-Host 'Overall status       : PASS' `
        -ForegroundColor Green

    Write-Host ''
    Write-Host 'Repository structure validation successful.' `
        -ForegroundColor Green

}
else {

    Write-Host 'Overall status       : FAIL' `
        -ForegroundColor Red

    Write-Host ''
    Write-Host 'Missing directories:' -ForegroundColor Yellow

    $missing |
        Format-Table Category, Directory -AutoSize
}

Write-Host ''
Write-Host 'EVIDENCE REPORTS' -ForegroundColor Cyan
Write-Host "CSV     : $csvPath"
Write-Host "JSON    : $jsonPath"
Write-Host "Tree    : $treePath"
Write-Host "Summary : $summaryPath"

Write-Host ''
Write-Host 'No repository files were modified.'

if ($overallStatus -eq 'PASS') {
    exit 0
}

exit 1