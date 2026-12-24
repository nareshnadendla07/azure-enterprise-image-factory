function Connect-ImageFactoryAzure {
    [CmdletBinding()]
    param(
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$AccountId
    )

    $connectParameters = @{
        Identity    = $true
        ErrorAction = 'Stop'
    }

    # AccountId is used when a specific user-assigned
    # managed identity must be selected.
    if (-not [string]::IsNullOrWhiteSpace($AccountId)) {
        $connectParameters.AccountId = $AccountId
    }

    try {
        $context = Connect-AzAccount @connectParameters

        if ($null -eq $context) {
            throw 'Azure authentication returned no context.'
        }

        return $context
    }
    catch {
        throw (
            'Failed to authenticate to Azure using Managed Identity. ' +
            $_.Exception.Message
        )
    }
}