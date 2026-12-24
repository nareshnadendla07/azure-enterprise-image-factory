[CmdletBinding()]
param([string]$Path = (Join-Path (Split-Path $PSScriptRoot -Parent) '.env'))
$ErrorActionPreference = 'Stop'
$allowed = @('STORAGEACCOUNT', 'KEYVAULTNAME', 'IMAGE_FACTORY_ARTIFACT_SELECTION')
$seen = @{}
$parsed = @{}
$number = 0
foreach ($line in Get-Content -LiteralPath $Path -Encoding UTF8) {
    $number++
    if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) { continue }
    if ($line -cnotmatch '^\s*([A-Z_][A-Z0-9_]*)=(.*)$') { throw "Invalid environment line $number." }
    $name = $Matches[1]
    $value = $Matches[2].Trim()
    if ($name -cnotin $allowed) { throw "Unsupported environment name on line $number." }
    if ($seen.ContainsKey($name)) { throw "Duplicate environment name on line $number." }
    $seen[$name] = $true
    if (-not $value) { continue }
    if ($value.Contains('"') -or $value.Contains("'")) { throw "Use unquoted values on line $number." }
    if ($name -eq 'IMAGE_FACTORY_ARTIFACT_SELECTION' -and (-not [IO.Path]::IsPathRooted($value) -or -not (Test-Path -LiteralPath $value -PathType Leaf))) {
        throw "Selection path on line $number must be an existing absolute file path."
    }
    $parsed[$name] = $value
}
foreach ($name in $parsed.Keys) {
    if ([string]::IsNullOrEmpty([Environment]::GetEnvironmentVariable($name, 'Process'))) {
        [Environment]::SetEnvironmentVariable($name, $parsed[$name], 'Process')
        Write-Verbose "Loaded $name into this process."
    } else { Write-Verbose "Existing process value for $name retained." }
}
