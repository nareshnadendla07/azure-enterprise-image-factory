function Remove-ImageFactoryTemporaryFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Path
    )

    foreach ($item in $Path) {
        if ([string]::IsNullOrWhiteSpace($item)) {
            continue
        }

        if (-not (
            Test-Path `
                -LiteralPath $item
        )) {
            continue
        }

        try {
            Remove-Item `
                -LiteralPath $item `
                -Recurse `
                -Force `
                -ErrorAction Stop
        }
        catch {
            throw (
                "Failed to remove temporary path '$item'. " +
                $_.Exception.Message
            )
        }
    }
}