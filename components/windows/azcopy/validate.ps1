<#
.SYNOPSIS
Validates the approved Microsoft AzCopy installation.

.DESCRIPTION
Validates executable presence, SHA-256, Authenticode publisher, optional
minimum version, command execution and machine PATH configuration.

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

function Test-MachinePathEntry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Directory
    )

    $expected = (
        [System.IO.Path]::GetFullPath($Directory)
    ).TrimEnd('\')

    $machinePath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    foreach ($entry in @($machinePath -split ';')) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }

        try {
            $actual = (
                [System.IO.Path]::GetFullPath($entry.Trim())
            ).TrimEnd('\')
        }
        catch {
            $actual = $entry.Trim().TrimEnd('\')
        }

        if ([string]::Equals(
            $actual,
            $expected,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            return $true
        }
    }

    return $false
}

function Get-AzCopyVersion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ExecutablePath
    )

    $output = @(
        & $ExecutablePath --version 2>&1
    )

    if ($LASTEXITCODE -ne 0) {
        throw (
            "AzCopy --version returned exit code '$LASTEXITCODE'."
        )
    }

    $text = (
        $output |
            ForEach-Object {
                [string]$_
            }
    ) -join ' '

    $match = [regex]::Match(
        $text,
        '(?<!\d)(\d+\.\d+\.\d+(?:\.\d+)?)(?!\d)'
    )

    if (-not $match.Success) {
        throw (
            "Unable to determine AzCopy version from output '$text'."
        )
    }

    return $match.Groups[1].Value
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Microsoft AzCopy validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    $executablePath = Join-Path `
        $installDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "AzCopy executable was not found: '$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'AzCopy executable is empty.'
    }

    #
    # Approved package hash.
    #
    Assert-ImageFactoryFileHash `
        -Path $executablePath `
        -ExpectedSha256 $component.Package['Sha256'] |
    Out-Null

    #
    # Publisher.
    #
    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $executablePath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    #
    # Functional version check.
    #
    $installedVersion = Get-AzCopyVersion `
        -ExecutablePath $executablePath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message "Detected AzCopy version '$installedVersion'."

    $minimumVersion = [string](
        $component.Validation.MinimumVersion
    )

    if (-not [string]::IsNullOrWhiteSpace($minimumVersion)) {
        Assert-ImageFactoryMinimumVersion `
            -Name 'Microsoft AzCopy' `
            -ActualVersion $installedVersion `
            -MinimumVersion $minimumVersion |
        Out-Null
    }

    #
    # Machine PATH.
    #
    if (
        $component.Validation.RequireMachinePath -and
        -not (
            Test-MachinePathEntry `
                -Directory $installDirectory
        )
    ) {
        throw (
            "AzCopy installation directory is not present in " +
            "machine PATH: '$installDirectory'."
        )
    }

    #
    # Check command resolution.
    #
    $originalPath = $env:Path

    try {
        if (-not (
            Test-MachinePathEntry `
                -Directory $installDirectory
        )) {
            throw 'Machine PATH validation failed.'
        }

        if (
            $env:Path -notlike
            "*$installDirectory*"
        ) {
            $env:Path = "$env:Path;$installDirectory"
        }

        $command = Get-Command `
            -Name 'azcopy.exe' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1
    }
    finally {
        $env:Path = $originalPath
    }

    if (-not $command) {
        throw 'azcopy.exe could not be resolved through PATH.'
    }

    $resolvedCommandPath = if (
        -not [string]::IsNullOrWhiteSpace($command.Path)
    ) {
        $command.Path
    }
    else {
        $command.Source
    }

    $expectedPath = (
        [System.IO.Path]::GetFullPath($executablePath)
    )

    $resolvedPath = (
        [System.IO.Path]::GetFullPath($resolvedCommandPath)
    )

    if (-not [string]::Equals(
        $resolvedPath,
        $expectedPath,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw (
            "azcopy.exe resolves to '$resolvedPath', " +
            "expected '$expectedPath'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Microsoft AzCopy validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft AzCopy validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}