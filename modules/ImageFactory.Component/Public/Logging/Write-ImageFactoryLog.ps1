function Write-ImageFactoryLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('INFO', 'WARN', 'ERROR', 'DEBUG')]
        [string]$Level,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$LogPath
    )

    $timestamp = (Get-Date).ToUniversalTime().ToString(
        'yyyy-MM-dd HH:mm:ssZ'
    )

    $entry = '{0} [{1}] {2}' -f $timestamp, $Level, $Message

    Write-Output $entry

    if ([string]::IsNullOrWhiteSpace($LogPath)) {
        return
    }

    $logDirectory = Split-Path `
        -Path $LogPath `
        -Parent

    if (-not [string]::IsNullOrWhiteSpace($logDirectory)) {
        if (-not (
            Test-Path `
                -LiteralPath $logDirectory `
                -PathType Container
        )) {
            New-Item `
                -Path $logDirectory `
                -ItemType Directory `
                -Force `
                -ErrorAction Stop |
            Out-Null
        }
    }

    Add-Content `
        -LiteralPath $LogPath `
        -Value $entry `
        -Encoding UTF8 `
        -ErrorAction Stop
}