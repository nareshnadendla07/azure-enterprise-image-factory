function Invoke-ImageFactoryProcess {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$FilePath,

        [Parameter()]
        [string[]]$ArgumentList = @(),

        [Parameter()]
        [int[]]$SuccessExitCodes = @(0),

        [Parameter()]
        [int[]]$RebootExitCodes = @(1641, 3010),

        [Parameter()]
        [ValidateRange(1, 86400)]
        [int]$TimeoutSeconds = 3600,

        [Parameter()]
        [switch]$NoNewWindow
    )

    if (-not (
        Test-Path `
            -LiteralPath $FilePath `
            -PathType Leaf
    )) {
        $command = Get-Command `
            -Name $FilePath `
            -ErrorAction SilentlyContinue

        if ($null -eq $command) {
            throw "Executable was not found: '$FilePath'."
        }
    }

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    $startProcessParameters = @{
        FilePath     = $FilePath
        ArgumentList = $ArgumentList
        PassThru     = $true
        ErrorAction  = 'Stop'
    }

    if ($NoNewWindow) {
        $startProcessParameters.NoNewWindow = $true
    }

    $process = Start-Process @startProcessParameters

    $completed = $process.WaitForExit(
        $TimeoutSeconds * 1000
    )

    if (-not $completed) {
        try {
            $process.Kill()
        }
        catch {
            # Preserve the timeout error below.
        }

        throw (
            "Process '$FilePath' exceeded the timeout of " +
            "$TimeoutSeconds seconds."
        )
    }

    $stopwatch.Stop()

    $exitCode = $process.ExitCode

    $rebootRequired = $exitCode -in $RebootExitCodes

    $succeeded = (
        $exitCode -in $SuccessExitCodes -or
        $rebootRequired
    )

    if (-not $succeeded) {
        throw (
            "Process '$FilePath' failed with exit code '$exitCode'."
        )
    }

    [PSCustomObject]@{
        FilePath       = $FilePath
        ExitCode       = $exitCode
        Succeeded      = $true
        RebootRequired = $rebootRequired
        DurationSeconds = [Math]::Round(
            $stopwatch.Elapsed.TotalSeconds,
            2
        )
    }
}