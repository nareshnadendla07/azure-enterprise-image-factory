function ConvertTo-ImageFactoryVersion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Value
    )

    $parts = @(
        $Value.Trim() -split '[,\.\s]+' |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            }
    )

    if ($parts.Count -eq 0) {
        throw "Unable to parse version '$Value'."
    }

    foreach ($part in $parts) {
        if ($part -notmatch '^\d+$') {
            throw (
                "Version '$Value' contains unsupported " +
                "version component '$part'."
            )
        }
    }

    if ($parts.Count -gt 4) {
        throw (
            "Version '$Value' contains more than four components."
        )
    }

    if ($parts.Count -eq 1) {
        $parts += '0'
    }

    $normalizedVersion = $parts -join '.'

    try {
        return [version]$normalizedVersion
    }
    catch {
        throw (
            "Version '$Value' could not be converted to a " +
            "valid version value."
        )
    }
}