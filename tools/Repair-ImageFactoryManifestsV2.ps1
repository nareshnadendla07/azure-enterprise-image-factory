<#
.SYNOPSIS
Repairs static string concatenations in Image Factory component.psd1 files.

.DESCRIPTION
Scans every components\windows\*\component.psd1.

For invalid PSD1 files, safely converts expressions such as:

    Description = (
        'Some text ' +
        'continued text.'
    )

to:

    Description = 'Some text continued text.'

Only concatenations consisting entirely of single-quoted or double-quoted
literal strings are changed.

The script:
- backs up changed manifests
- validates a temporary candidate first
- replaces the original only when Import-PowerShellDataFile succeeds
- reports any manifests that still contain unsupported dynamic expressions

It does NOT execute or dot-source the manifests.
#>

[CmdletBinding(
    SupportsShouldProcess = $true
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


function Test-Psd1Manifest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    try {
        Import-PowerShellDataFile `
            -LiteralPath $Path `
            -ErrorAction Stop |
        Out-Null

        return [PSCustomObject]@{
            Valid = $true
            Error = ''
        }
    }
    catch {
        return [PSCustomObject]@{
            Valid = $false
            Error = $_.Exception.Message
        }
    }
}


function Convert-LiteralConcatenations {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Content
    )

    $result = $Content
    $changed = $false

    #
    # Handles:
    #
    # (
    #     'abc' +
    #     'def'
    # )
    #
    # and:
    #
    # 'abc' + 'def'
    #
    # Only literal strings are allowed in the expression.
    #

    $pattern = @'
(?msx)
(?<Expression>
    \(?
    \s*
    (?<First>
        '(?:[^']|'')*'
        |
        "(?:[^"`]|`.)*"
    )
    (?:
        \s*\+\s*
        (?<Next>
            '(?:[^']|'')*'
            |
            "(?:[^"`]|`.)*"
        )
    )+
    \s*
    \)?
)
'@

    $regex = [regex]::new($pattern)

    $iterations = 0

    while (
        $regex.IsMatch($result) -and
        $iterations -lt 500
    ) {
        $iterations++

        $before = $result

        $result = $regex.Replace(
            $result,
            {
                param($match)

                $expression = $match.Groups['Expression'].Value

                $literalMatches = [regex]::Matches(
                    $expression,
                    @'
'(?:[^']|'')*'|"(?:[^"`]|`.)*"
'@
                )

                if ($literalMatches.Count -lt 2) {
                    return $match.Value
                }

                $combined = ''

                foreach ($literalMatch in $literalMatches) {
                    $literal = $literalMatch.Value

                    if ($literal.StartsWith("'")) {
                        $value = $literal.Substring(
                            1,
                            $literal.Length - 2
                        )

                        $value = $value.Replace(
                            "''",
                            "'"
                        )
                    }
                    else {
                        $value = $literal.Substring(
                            1,
                            $literal.Length - 2
                        )

                        #
                        # We only support ordinary escaped characters here.
                        # Reject interpolation.
                        #
                        if ($value -match '\$\(' -or $value -match '\$\{') {
                            return $match.Value
                        }

                        $value = $value.Replace(
                            '``',
                            '`'
                        )

                        $value = $value.Replace(
                            '`"',
                            '"'
                        )
                    }

                    $combined += $value
                }

                #
                # Store result as a safe single-quoted PSD1 string.
                #
                $combined = $combined.Replace(
                    "'",
                    "''"
                )

                return "'$combined'"
            }
        )

        if ($result -eq $before) {
            break
        }

        $changed = $true
    }

    return [PSCustomObject]@{
        Content = $result
        Changed = $changed
    }
}


function Get-DynamicExpressionDetails {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $tokens = $null
    $parseErrors = $null

    $ast = [System.Management.Automation.Language.Parser]::ParseFile(
        $Path,
        [ref]$tokens,
        [ref]$parseErrors
    )

    $findings = @()

    #
    # Find binary + expressions.
    #
    $binaryExpressions = $ast.FindAll(
        {
            param($node)

            $node -is [System.Management.Automation.Language.BinaryExpressionAst] -and
            $node.Operator -eq 'Plus'
        },
        $true
    )

    foreach ($expression in $binaryExpressions) {
        $findings += [PSCustomObject]@{
            Type = 'Binary expression'
            Line = $expression.Extent.StartLineNumber
            Text = $expression.Extent.Text.Trim()
        }
    }

    #
    # Find command expressions.
    #
    $commands = $ast.FindAll(
        {
            param($node)

            $node -is [System.Management.Automation.Language.CommandAst]
        },
        $true
    )

    foreach ($command in $commands) {
        $findings += [PSCustomObject]@{
            Type = 'Command expression'
            Line = $command.Extent.StartLineNumber
            Text = $command.Extent.Text.Trim()
        }
    }

    #
    # Include parser errors if any exist.
    #
    foreach ($parseError in @($parseErrors)) {
        $findings += [PSCustomObject]@{
            Type = 'Parser error'
            Line = $parseError.Extent.StartLineNumber
            Text = $parseError.Message
        }
    }

    return @($findings)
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
        "Components directory not found: '$componentsRoot'."
    )
}


$manifestFiles = @(
    Get-ChildItem `
        -LiteralPath $componentsRoot `
        -Filter 'component.psd1' `
        -File `
        -Recurse |
    Sort-Object FullName
)


Write-Host ''
Write-Host '============================================================'
Write-Host 'IMAGE FACTORY PSD1 REPAIR'
Write-Host '============================================================'
Write-Host ''
Write-Host "Manifests found : $($manifestFiles.Count)"
Write-Host ''


$results = @()

foreach ($manifestFile in $manifestFiles) {

    #
    # Always use directory name so failed imports still have a name.
    #
    $componentName = $manifestFile.Directory.Name

    $initialTest = Test-Psd1Manifest `
        -Path $manifestFile.FullName

    if ($initialTest.Valid) {

        $results += [PSCustomObject]@{
            Component = $componentName
            Before    = 'Valid'
            Action    = 'None'
            After     = 'Valid'
            Details   = ''
        }

        continue
    }


    Write-Host "Invalid: $componentName" `
        -ForegroundColor Yellow


    $originalContent = Get-Content `
        -LiteralPath $manifestFile.FullName `
        -Raw `
        -ErrorAction Stop


    $conversion = Convert-LiteralConcatenations `
        -Content $originalContent


    if (-not $conversion.Changed) {

        $dynamicExpressions = @(
            Get-DynamicExpressionDetails `
                -Path $manifestFile.FullName
        )

        $details = if ($dynamicExpressions.Count -gt 0) {
            (
                $dynamicExpressions |
                    ForEach-Object {
                        "Line $($_.Line): $($_.Type): $($_.Text)"
                    }
            ) -join ' | '
        }
        else {
            $initialTest.Error
        }

        $results += [PSCustomObject]@{
            Component = $componentName
            Before    = 'Invalid'
            Action    = 'Manual review'
            After     = 'Invalid'
            Details   = $details
        }

        continue
    }


    #
    # Create candidate beside source file.
    #
    $temporaryPath = (
        $manifestFile.FullName + '.repair.tmp'
    )

    Set-Content `
        -LiteralPath $temporaryPath `
        -Value $conversion.Content `
        -Encoding UTF8 `
        -ErrorAction Stop


    $candidateTest = Test-Psd1Manifest `
        -Path $temporaryPath


    if (-not $candidateTest.Valid) {

        Remove-Item `
            -LiteralPath $temporaryPath `
            -Force `
            -ErrorAction SilentlyContinue

        $dynamicExpressions = @(
            Get-DynamicExpressionDetails `
                -Path $manifestFile.FullName
        )

        $details = if ($dynamicExpressions.Count -gt 0) {
            (
                $dynamicExpressions |
                    ForEach-Object {
                        "Line $($_.Line): $($_.Type): $($_.Text)"
                    }
            ) -join ' | '
        }
        else {
            $candidateTest.Error
        }

        $results += [PSCustomObject]@{
            Component = $componentName
            Before    = 'Invalid'
            Action    = 'Candidate still invalid'
            After     = 'Invalid'
            Details   = $details
        }

        continue
    }


    if (-not $PSCmdlet.ShouldProcess(
        $manifestFile.FullName,
        'Repair PSD1 manifest'
    )) {

        Remove-Item `
            -LiteralPath $temporaryPath `
            -Force `
            -ErrorAction SilentlyContinue

        $results += [PSCustomObject]@{
            Component = $componentName
            Before    = 'Invalid'
            Action    = 'WhatIf - repair available'
            After     = 'Not changed'
            Details   = ''
        }

        continue
    }


    #
    # Backup.
    #
    $backupPath = (
        $manifestFile.FullName +
        '.bak-' +
        (Get-Date -Format 'yyyyMMddHHmmss')
    )

    Copy-Item `
        -LiteralPath $manifestFile.FullName `
        -Destination $backupPath `
        -ErrorAction Stop


    #
    # Install validated candidate.
    #
    Move-Item `
        -LiteralPath $temporaryPath `
        -Destination $manifestFile.FullName `
        -Force `
        -ErrorAction Stop


    $finalTest = Test-Psd1Manifest `
        -Path $manifestFile.FullName


    if (-not $finalTest.Valid) {

        Copy-Item `
            -LiteralPath $backupPath `
            -Destination $manifestFile.FullName `
            -Force

        throw (
            "Repair validation unexpectedly failed for " +
            "'$componentName'. Original restored."
        )
    }


    Write-Host "Repaired: $componentName" `
        -ForegroundColor Green


    $results += [PSCustomObject]@{
        Component = $componentName
        Before    = 'Invalid'
        Action    = 'Repaired'
        After     = 'Valid'
        Details   = ''
    }
}


Write-Host ''
Write-Host '============================================================'
Write-Host 'RESULT'
Write-Host '============================================================'
Write-Host ''

$results |
    Format-Table `
        Component,
        Before,
        Action,
        After `
        -AutoSize


$stillInvalid = @(
    $results |
        Where-Object {
            $_.After -eq 'Invalid'
        }
)


Write-Host ''
Write-Host "Total manifests : $($results.Count)"

Write-Host (
    "Valid          : $(@(
        $results |
            Where-Object After -eq 'Valid'
    ).Count)"
)

Write-Host (
    "Repaired       : $(@(
        $results |
            Where-Object Action -eq 'Repaired'
    ).Count)"
)

Write-Host "Still invalid   : $($stillInvalid.Count)"


if ($stillInvalid.Count -gt 0) {

    Write-Host ''
    Write-Host '============================================================'
    Write-Host 'REMAINING DYNAMIC EXPRESSIONS'
    Write-Host '============================================================'
    Write-Host ''

    $stillInvalid |
        Select-Object `
            Component,
            Details |
        Format-List

    exit 1
}


Write-Host ''
Write-Host 'All manifests are now valid static PSD1 files.' `
    -ForegroundColor Green

exit 0