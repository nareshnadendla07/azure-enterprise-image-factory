function Assert-ImageFactoryFileHash {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidatePattern('^[A-Fa-f0-9]{64}$')]
        [string]$ExpectedSha256
    )

    if (-not (
        Test-Path `
            -LiteralPath $Path `
            -PathType Leaf
    )) {
        throw "File not found: '$Path'."
    }

    $actualSha256 = (
        Get-FileHash `
            -LiteralPath $Path `
            -Algorithm SHA256 `
            -ErrorAction Stop
    ).Hash.ToUpperInvariant()

    $expectedSha256 = $ExpectedSha256.ToUpperInvariant()

    if ($actualSha256 -ne $expectedSha256) {
        throw (
            "SHA-256 validation failed for '$Path'. " +
            "Expected '$expectedSha256' but found '$actualSha256'."
        )
    }

    return $true
}