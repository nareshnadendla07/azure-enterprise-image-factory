# Requires AWS.Tools.S3 and credentials from the AWS SDK credential chain.
# DestinationDirectory must be an existing trusted filesystem directory.
# Key is an opaque S3 key; FileName is a separate safe, flat local name.
# ExpectedSha256 is required. Existing destinations are not overwritten.
# Component installers must opt in; this helper does not change their source selection.
function Get-ImageFactoryS3Artifact {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$BucketName,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Key,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Region,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$DestinationDirectory,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$FileName,
        [Parameter(Mandatory)][ValidatePattern('\A[A-Fa-f0-9]{64}\z')][string]$ExpectedSha256
    )
    if ([string]::IsNullOrWhiteSpace($BucketName) -or [string]::IsNullOrWhiteSpace($Key) -or [string]::IsNullOrWhiteSpace($Region)) { throw 'S3 bucket, key and region are required.' }
    if ($FileName.Length -gt 200 -or $FileName -notmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\z' -or $FileName.EndsWith('.') -or $FileName -match '\A(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)') { throw 'FileName must be a safe flat file name.' }
    if (-not (Get-Command -Name Read-S3Object -ErrorAction SilentlyContinue)) { throw 'Read-S3Object is unavailable. Install AWS.Tools.S3 before using S3.' }
    $directory = Get-Item -LiteralPath $DestinationDirectory -ErrorAction Stop
    if (-not $directory.PSIsContainer -or $directory.PSProvider.Name -ne 'FileSystem') { throw 'DestinationDirectory must be an existing filesystem directory.' }
    $destinationPath = Join-Path $directory.FullName $FileName
    $tempPath = Join-Path $directory.FullName ('.imagefactory-' + [guid]::NewGuid().ToString('N') + '.tmp')
    $stream = [System.IO.File]::Open($tempPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    $stream.Dispose()
    try {
        Read-S3Object -BucketName $BucketName -Key $Key -Region $Region -File $tempPath -ErrorAction Stop | Out-Null
        $actualHash = (Get-FileHash -LiteralPath $tempPath -Algorithm SHA256 -ErrorAction Stop).Hash
        if ($actualHash -ne $ExpectedSha256) { throw 'S3 artifact SHA-256 mismatch.' }
        [System.IO.File]::Move($tempPath, $destinationPath)
        [pscustomobject]@{ LocalPath = $destinationPath }
    } finally {
        if (Test-Path -LiteralPath $tempPath -PathType Leaf) { Remove-Item -LiteralPath $tempPath -Force -ErrorAction Stop }
    }
}
