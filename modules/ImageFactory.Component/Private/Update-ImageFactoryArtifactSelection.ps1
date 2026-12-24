function Update-ImageFactoryArtifactSelection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$Component,
        [Parameter(Mandatory)][string]$SelectionPath
    )
    $catalog = Import-PowerShellDataFile -LiteralPath $SelectionPath -ErrorAction Stop
    $id = [string]$Component.Component.Id
    if (-not $catalog.ContainsKey($id)) { if ($Component['Package'] -is [hashtable] -and $Component.Package['SelectionSources']) { throw "No artifact selection for $id." }; return }
    $entry = $catalog[$id]
    if ($entry -isnot [hashtable]) { throw "Artifact selection for '$id' must be a hashtable." }
    if ($Component.Package -isnot [hashtable] -or $Component.Release -isnot [hashtable]) { throw "Component '$id' has no package or release section." }
    # Optional latest means highest numeric version among supplied, approved tuples.
    if ($entry -is [hashtable] -and $entry.ContainsKey('Mode')) {
        if ($entry.Count -ne 2 -or -not $entry.ContainsKey('Candidates') -or $entry.Mode -ne 'Latest' -or $entry.Candidates -isnot [array] -or $entry.Candidates.Count -eq 0) { throw "Invalid latest selection for '$id'." }
        $best = $null; $bestVersion = $null; $seen = @{}
        foreach ($candidate in $entry.Candidates) {
            if ($candidate -isnot [hashtable]) { throw "Invalid latest candidate for '$id'." }
            $candidateSource = $candidate.SourceType
            if ($candidateSource -isnot [string] -or $candidateSource -notin @('AzureStorage', 'S3') -or $candidateSource -notin $Component.Package.SelectionSources) { throw "Source is not enabled for '$id'." }
            $candidateFields = if ($candidateSource -eq 'AzureStorage') { @('Container', 'BlobName') } else { @('BucketName', 'Key', 'Region', 'FileName') }
            $allowed = @('SourceType', 'Version', 'Sha256') + $candidateFields
            foreach ($key in $candidate.Keys) { if ($key -notin $allowed) { throw "Unexpected latest candidate field '$key'." } }
            foreach ($key in $allowed) { if ($candidate[$key] -isnot [string] -or [string]::IsNullOrWhiteSpace($candidate[$key])) { throw "Latest candidate for '$id' requires '$key'." } }
            if ($candidate.Sha256 -notmatch '\A[0-9a-fA-F]{64}\z') { throw "Latest candidate for '$id' requires a SHA-256." }
            if ($candidate.Version -notmatch '\A[0-9]+(?:\.[0-9]+){1,3}\z') { throw "Latest candidate for '$id' requires a numeric version." }
            try { $parsed = [version]$candidate.Version } catch { throw "Invalid latest version for '$id'." }
            $build = if ($parsed.Build -lt 0) { 0 } else { $parsed.Build }
            $revision = if ($parsed.Revision -lt 0) { 0 } else { $parsed.Revision }
            $normalized = [version]::new($parsed.Major, $parsed.Minor, $build, $revision)
            if ($seen.ContainsKey($normalized.ToString())) { throw "Duplicate latest version for '$id'." }
            $seen[$normalized.ToString()] = $true
            if ($null -eq $bestVersion -or $normalized -gt $bestVersion) { $bestVersion = $normalized; $best = $candidate }
        }
        $entry = $best
    }
    foreach ($key in @('SourceType', 'Version', 'Sha256')) {
        if ($entry[$key] -isnot [string] -or [string]::IsNullOrWhiteSpace($entry[$key])) { throw "Artifact selection for '$id' requires '$key'." }
    }
    $source = $entry['SourceType']
    if ($source -notin @('AzureStorage', 'S3') -or $source -notin @($Component.Package['SelectionSources'])) { throw "Source '$source' is not enabled for '$id'." }
    $fields = if ($source -eq 'AzureStorage') { @('Container', 'BlobName') } else { @('BucketName', 'Key', 'Region', 'FileName') }
    $allowed = @('SourceType', 'Version', 'Sha256') + $fields
    foreach ($key in $entry.Keys) { if ($key -notin $allowed) { throw "Unexpected artifact selection field '$key' for '$id'." } }
    foreach ($key in $fields) {
        if ($entry[$key] -isnot [string] -or [string]::IsNullOrWhiteSpace($entry[$key])) { throw "Artifact selection for '$id' requires '$key'." }
    }
    if ($entry['Sha256'] -notmatch '\A[0-9a-fA-F]{64}\z') { throw "Artifact selection for '$id' requires a SHA-256." }
    foreach ($key in @('Container', 'BlobName', 'BucketName', 'Key', 'Region', 'FileName')) { $Component.Package.Remove($key) }
    $Component.Package['SourceType'] = $source
    $Component.Package['Sha256'] = $entry['Sha256']
    $Component.Release['Version'] = $entry['Version']
    foreach ($key in $fields) { $Component.Package[$key] = $entry[$key] }
}