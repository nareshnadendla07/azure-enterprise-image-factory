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
    ),

    [Parameter()]
    [hashtable]$ComponentSnapshot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

throw 'Draft only; do not run.'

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
    if ($PSBoundParameters.ContainsKey('ComponentSnapshot')) {
        if ($null -eq $ComponentSnapshot) { throw 'Component snapshot is required.' }
        $component = $ComponentSnapshot
        $useSelection = $true
    } else {
        $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath
        $useSelection = -not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION) -and
            $component.Package -is [hashtable] -and
            $component.Package.ContainsKey('SelectionSources') -and
            $component.Package.SelectionSources
    }
    $selectedVersion = $null
    if ($useSelection) {
        $versionText = [string]$component.Release.Version
        if ($versionText -notmatch '^\d+(\.\d+){1,3}$') {
            throw 'Selected AzCopy version must have 2 to 4 numeric components.'
        }
        $parts = @($versionText.Split('.'))
        while ($parts.Count -lt 4) { $parts += '0' }
        $selectedVersion = ConvertTo-ImageFactoryVersion -Value ($parts -join '.')
    }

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

    if ($useSelection) {
        $actualParts = @($installedVersion.Split('.'))
        while ($actualParts.Count -lt 4) { $actualParts += '0' }
        $actualVersion = ConvertTo-ImageFactoryVersion -Value ($actualParts -join '.')
        if ($actualVersion -ne $selectedVersion) {
            throw "AzCopy version '$installedVersion' does not match selected version '$versionText'."
        }
    }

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