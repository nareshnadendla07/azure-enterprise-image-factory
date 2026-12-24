function Test-ImageFactoryComponentCompliance {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ValidationScriptPath,

        [Parameter()]
        [hashtable]$Parameters = @{}
    )

    if (-not (
        Test-Path `
            -LiteralPath $ValidationScriptPath `
            -PathType Leaf
    )) {
        throw (
            "Validation script was not found: " +
            "'$ValidationScriptPath'."
        )
    }

    try {
        Invoke-ImageFactoryValidation `
            -ValidationScriptPath $ValidationScriptPath `
            -Parameters $Parameters |
        Out-Null

        return $true
    }
    catch {
        Write-ImageFactoryLog `
            -Level DEBUG `
            -Message (
                "Component compliance validation failed: " +
                $_.Exception.Message
            )

        return $false
    }
}