function Assert-ImageFactoryMinimumVersion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ActualVersion,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$MinimumVersion,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Name = 'Application'
    )

    $actual = ConvertTo-ImageFactoryVersion `
        -Value $ActualVersion

    $minimum = ConvertTo-ImageFactoryVersion `
        -Value $MinimumVersion

    if ($actual -lt $minimum) {
        throw (
            "$Name version '$actual' is below required " +
            "minimum version '$minimum'."
        )
    }

    return $true
}