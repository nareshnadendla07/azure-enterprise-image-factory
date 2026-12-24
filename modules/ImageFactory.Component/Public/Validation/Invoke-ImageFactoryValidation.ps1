function Invoke-ImageFactoryValidation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ValidationScriptPath,

        [Parameter()]
        [hashtable]$Parameters = @{},

        [Parameter()]
        [int[]]$SuccessExitCodes = @(0)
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
        & $ValidationScriptPath @Parameters

        $exitCode = $LASTEXITCODE

        if ($null -eq $exitCode) {
            $exitCode = 0
        }

        if ($exitCode -notin $SuccessExitCodes) {
            throw (
                "Validation script '$ValidationScriptPath' failed " +
                "with exit code '$exitCode'."
            )
        }

        [PSCustomObject]@{
            ValidationScript = $ValidationScriptPath
            ExitCode         = $exitCode
            Succeeded        = $true
        }
    }
    catch {
        throw (
            "Component validation failed. " +
            $_.Exception.Message
        )
    }
}