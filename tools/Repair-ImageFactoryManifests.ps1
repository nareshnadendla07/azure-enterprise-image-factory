<#
.SYNOPSIS
Repairs Image Factory component.psd1 files so they remain valid static
PowerShell data files.

.DESCRIPTION
Scans all component.psd1 files under components\windows and fixes common
patterns that cause Import-PowerShellDataFile to reject the manifest.

Currently repairs:
- Parenthesized string concatenation:
      (
          'abc' +
          'def'
      )
  becomes:
      'abcdef'

- Parenthesized single strings:
      (
          'abc'
      )
  becomes:
      'abc'

Creates a .bak copy before changing a file.

A repaired manifest is written only if Import-PowerShellDataFile succeeds
after conversion.

.EXAMPLE
.\tools\Repair-ImageFactoryManifests.ps1

.EXAMPLE
.\tools\Repair-ImageFactoryManifests.ps1 -WhatIf

.EXAMPLE
.\tools\Repair-ImageFactoryManifests.ps1 -RepositoryRoot 'D:\Repos\image-factory'
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$RepositoryRoot = (
        Split-Path -Path $PSScriptRoot -Parent
    )
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-Manifest {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    try {
        Import-PowerShellDataFile `
            -LiteralPath $Path `
            -ErrorAction Stop |
        Out-Null

        return $true
    }
    catch {
        return $false
    }
}

function Convert-StaticStringExpressions {
    param(
        [Parameter(Mandatory)]
        [string]$Content
    )

    $result = $Content

    #
    # Repeatedly collapse:
    #
    # (
    #     'text1' +
    #     'text2'
    # )
    #
    # into:
    #
    # 'text1text2'
    #
    # Supports two or more concatenated single-quoted strings.
    #
    $pattern = @'
(?ms)
\(
\s*
(
    '(?:[^']|'')*'
    (?:
        \s*\+\s*
        '(?:[^']|'')*'
    )+
)
\s*
\)
'@

    $regex = [regex]::new(
        $pattern,
        [System.Text.RegularExpressions.RegexOptions]::IgnorePatternWhitespace
    )

    while ($regex.IsMatch($result)) {
        $result = $regex.Replace(
            $result,
            {
                param($match)

                $expression = $match.Groups[1].Value

                $parts = [regex]::Matches(
                    $expression,
                    "'((?:[^']|'')*)'"
                )

                $combined = ''

                foreach ($part in $parts) {
                    $value = $part.Groups[1].Value

                    #
                    # PowerShell single-quoted string escaping.
                    #
                    $value = $value.Replace("''", "'")

                    $combined += $value
                }

                #
                # Escape apostrophes again for PSD1.
                #
                $combined = $combined.Replace("'", "''")

                return "'$combined'"
            }
        )
    }

    #
    # Collapse parenthesized single literal strings:
    #
    # (
    #     'abc'
    # )
    #
    # to:
    #
    # 'abc'
    #
    $singleStringPattern = @'
(?ms)
\(
\s*
(
    '(?:[^']|'')*'
)
\s*
\)
'@

    $singleRegex = [regex]::new(
        $singleStringPattern,
        [System.Text.RegularExpressions.RegexOptions]::IgnorePatternWhitespace
    )

    while ($singleRegex.IsMatch($result)) {
        $result = $singleRegex.Replace(
            $result,
            '$1'
        )
    }

    return $result
}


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


$manifestFiles = @(
    Get-ChildItem `
        -LiteralPath $componentsRoot `
        -Filter 'component.psd1' `
        -File `
        -Recurse `
        -ErrorAction Stop |
    Sort-Object FullName
)

Write-Host ''
Write-Host "Repository     : $RepositoryRoot"
Write-Host "Components root: $componentsRoot"
Write-Host "Manifests found: $($manifestFiles.Count)"
Write-Host ''


$results = @()

foreach ($manifestFile in $manifestFiles) {

    $relativePath = $manifestFile.FullName.Substring(
        $RepositoryRoot.TrimEnd('\').Length
    ).TrimStart('\')

    $wasValid = Test-Manifest `
        -Path $manifestFile.FullName

    if ($wasValid) {
        $results += [PSCustomObject]@{
            Manifest = $relativePath
            Before   = 'Valid'
            Action   = 'None'
            After    = 'Valid'
        }

        continue
    }

    Write-Host "Repairing: $relativePath"

    $originalContent = Get-Content `
        -LiteralPath $manifestFile.FullName `
        -Raw `
        -ErrorAction Stop

    $updatedContent = Convert-StaticStringExpressions `
        -Content $originalContent

    if ($updatedContent -eq $originalContent) {
        $results += [PSCustomObject]@{
            Manifest = $relativePath
            Before   = 'Invalid'
            Action   = 'No automatic fix found'
            After    = 'Invalid'
        }

        continue
    }

    if (-not $PSCmdlet.ShouldProcess(
        $manifestFile.FullName,
        'Repair component manifest'
    )) {
        $results += [PSCustomObject]@{
            Manifest = $relativePath
            Before   = 'Invalid'
            Action   = 'WhatIf'
            After    = 'Not tested'
        }

        continue
    }

    #
    # Save candidate to temporary file first.
    #
    $temporaryPath = (
        $manifestFile.FullName + '.repair.tmp'
    )

    Set-Content `
        -LiteralPath $temporaryPath `
        -Value $updatedContent `
        -Encoding UTF8 `
        -ErrorAction Stop

    $candidateValid = Test-Manifest `
        -Path $temporaryPath

    if (-not $candidateValid) {
        Remove-Item `
            -LiteralPath $temporaryPath `
            -Force `
            -ErrorAction SilentlyContinue

        $results += [PSCustomObject]@{
            Manifest = $relativePath
            Before   = 'Invalid'
            Action   = 'Candidate rejected'
            After    = 'Invalid'
        }

        continue
    }

    #
    # Backup original.
    #
    $backupPath = (
        $manifestFile.FullName + '.bak'
    )

    Copy-Item `
        -LiteralPath $manifestFile.FullName `
        -Destination $backupPath `
        -Force `
        -ErrorAction Stop

    #
    # Replace original with validated candidate.
    #
    Move-Item `
        -LiteralPath $temporaryPath `
        -Destination $manifestFile.FullName `
        -Force `
        -ErrorAction Stop

    $finalValid = Test-Manifest `
        -Path $manifestFile.FullName

    if (-not $finalValid) {
        Copy-Item `
            -LiteralPath $backupPath `
            -Destination $manifestFile.FullName `
            -Force

        throw (
            "Unexpected validation failure after repairing " +
            "'$relativePath'. Original file restored."
        )
    }

    $results += [PSCustomObject]@{
        Manifest = $relativePath
        Before   = 'Invalid'
        Action   = 'Repaired'
        After    = 'Valid'
    }
}


Write-Host ''
Write-Host '============================================================'
Write-Host 'MANIFEST REPAIR SUMMARY'
Write-Host '============================================================'
Write-Host ''

$results |
    Format-Table `
        Manifest,
        Before,
        Action,
        After `
        -AutoSize


$validCount = @(
    $results |
        Where-Object {
            $_.After -eq 'Valid'
        }
).Count

$repairedCount = @(
    $results |
        Where-Object {
            $_.Action -eq 'Repaired'
        }
).Count

$remainingInvalid = @(
    $results |
        Where-Object {
            $_.After -eq 'Invalid'
        }
).Count

Write-Host ''
Write-Host "Total manifests     : $($results.Count)"
Write-Host "Valid manifests     : $validCount"
Write-Host "Repaired manifests  : $repairedCount"
Write-Host "Remaining invalid   : $remainingInvalid"
Write-Host ''


if ($remainingInvalid -gt 0) {
    Write-Warning (
        "$remainingInvalid manifest(s) still require manual review."
    )

    exit 1
}

Write-Host 'All component manifests are valid PowerShell data files.'
exit 0