function Invoke-ImageFactoryMsiUninstall {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('^\{[0-9A-Fa-f-]{36}\}$')]
        [string]$ProductCode,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$LogPath,

        [Parameter()]
        [int[]]$SuccessExitCodes = @(
            0
            1605
            1614
        ),

        [Parameter()]
        [int[]]$RebootExitCodes = @(
            1641
            3010
        ),

        [Parameter()]
        [ValidateRange(1, 86400)]
        [int]$TimeoutSeconds = 3600
    )

    $msiexecPath = Join-Path `
        $env:SystemRoot `
        'System32\msiexec.exe'

    if (-not (
        Test-Path `
            -LiteralPath $msiexecPath `
            -PathType Leaf
    )) {
        throw "msiexec.exe was not found at '$msiexecPath'."
    }

    if (-not [string]::IsNullOrWhiteSpace($LogPath)) {
        $logDirectory = Split-Path `
            -Path $LogPath `
            -Parent

        if (
            -not [string]::IsNullOrWhiteSpace($logDirectory) -and
            -not (
                Test-Path `
                    -LiteralPath $logDirectory `
                    -PathType Container
            )
        ) {
            New-Item `
                -Path $logDirectory `
                -ItemType Directory `
                -Force |
            Out-Null
        }
    }

    $arguments = @(
        '/x'
        $ProductCode
        '/qn'
        '/norestart'
    )

    if (-not [string]::IsNullOrWhiteSpace($LogPath)) {
        $arguments += @(
            '/L*v'
            "`"$LogPath`""
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Uninstalling MSI product '$ProductCode'."
        )

    return Invoke-ImageFactoryProcess `
        -FilePath $msiexecPath `
        -ArgumentList $arguments `
        -SuccessExitCodes $SuccessExitCodes `
        -RebootExitCodes $RebootExitCodes `
        -TimeoutSeconds $TimeoutSeconds
}