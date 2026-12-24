function Assert-ImageFactorySignature {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ExpectedPublisher
    )

    if (-not (
        Test-Path `
            -LiteralPath $Path `
            -PathType Leaf
    )) {
        throw "File not found: '$Path'."
    }

    $signature = Get-AuthenticodeSignature `
        -LiteralPath $Path `
        -ErrorAction Stop

    if (
        $signature.Status -ne
        [System.Management.Automation.SignatureStatus]::Valid
    ) {
        throw (
            "Authenticode signature validation failed for '$Path'. " +
            "Status: '$($signature.Status)'."
        )
    }

    if ($null -eq $signature.SignerCertificate) {
        throw (
            "No signer certificate was found for '$Path'."
        )
    }

    $publisher = $signature.SignerCertificate.Subject

    if (
        $publisher.IndexOf(
            $ExpectedPublisher,
            [System.StringComparison]::OrdinalIgnoreCase
        ) -lt 0
    ) {
        throw (
            "Unexpected publisher for '$Path'. " +
            "Expected a signer containing '$ExpectedPublisher', " +
            "but detected '$publisher'."
        )
    }

    return $true
}