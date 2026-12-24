function Invoke-ImageFactoryMsiInstall {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateScript({
            Test-Path -LiteralPath $_ -PathType Leaf
        })]
        [string]$Path,

        [Parameter()]
        [string[]]$ArgumentList = @(),

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$LogPath,

        [Parameter()]
        [int[]]$SuccessExitCodes = @(
            0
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
            -not (Test-Path -LiteralPath $logDirectory)
        ) {
            New-Item `
                -Path $logDirectory `
                -ItemType Directory `
                -Force |
            Out-Null
        }
    }

    $msiArguments = @(
        '/i'
        "`"$Path`""
        '/qn'
        '/norestart'
    )

    if ($ArgumentList.Count -gt 0) {
        $msiArguments += $ArgumentList
    }

    if (-not [string]::IsNullOrWhiteSpace($LogPath)) {
        $msiArguments += @(
            '/L*v'
            "`"$LogPath`""
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Installing MSI package '$Path'."
        )

    return Invoke-ImageFactoryProcess `
        -FilePath $msiexecPath `
        -ArgumentList $msiArguments `
        -SuccessExitCodes $SuccessExitCodes `
        -RebootExitCodes $RebootExitCodes `
        -TimeoutSeconds $TimeoutSeconds
}