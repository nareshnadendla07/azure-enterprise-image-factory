<#
.SYNOPSIS
Validates the Python 3.14 installation.

.DESCRIPTION
Validates the Python executable, installed version, Authenticode publisher,
pip and Python launcher.

.EXITCODES
0  Validation succeeded.
1  Validation failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    )
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Python 3.14 validation.'

    $pythonPath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $pythonPath `
            -PathType Leaf
    )) {
        throw (
            "Python executable was not found: '$pythonPath'."
        )
    }

    $pythonFile = Get-Item `
        -LiteralPath $pythonPath `
        -ErrorAction Stop

    if ($pythonFile.Length -le 0) {
        throw 'Python executable is empty.'
    }

    #
    # Signature.
    #
    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $pythonPath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    #
    # Runtime version.
    #
    $versionOutput = & $pythonPath `
        --version 2>&1

    if ($LASTEXITCODE -ne 0) {
        throw (
            "python.exe --version returned exit code '$LASTEXITCODE'."
        )
    }

    $versionText = (
        $versionOutput |
            ForEach-Object {
                [string]$_
            }
    ) -join ' '

    $versionMatch = [regex]::Match(
        $versionText,
        '\d+(?:\.\d+){1,3}'
    )

    if (-not $versionMatch.Success) {
        throw (
            "Unable to determine Python version from '$versionText'."
        )
    }

    Assert-ImageFactoryMinimumVersion `
        -Name 'Python' `
        -ActualVersion $versionMatch.Value `
        -MinimumVersion (
            $component.Validation.MinimumVersion
        ) |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Python version '$($versionMatch.Value)' validated."
        )

    #
    # pip.
    #
    if ($component.Validation.RequirePip) {
        $pipOutput = & $pythonPath `
            -m pip --version 2>&1

        if ($LASTEXITCODE -ne 0) {
            throw (
                'Python pip validation failed.'
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Python pip validated successfully.'
    }

    #
    # Python launcher.
    #
    if ($component.Validation.RequireLauncher) {
        $launcherCandidates = @(
            'C:\Windows\py.exe'
            'C:\Windows\System32\py.exe'
        )

        $launcherPath = $launcherCandidates |
            Where-Object {
                Test-Path `
                    -LiteralPath $_ `
                    -PathType Leaf
            } |
            Select-Object -First 1

        if (-not $launcherPath) {
            throw (
                'Python launcher was not found.'
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Python launcher validated: '$launcherPath'."
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Python 3.14 validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Python 3.14 validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}