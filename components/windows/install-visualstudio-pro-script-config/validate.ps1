<#
.SYNOPSIS
Validates Visual Studio 2022 Professional.

.DESCRIPTION
Validates the Visual Studio installation directory, devenv.exe,
Authenticode publisher, registered Visual Studio instance and required
workloads when vswhere.exe is available.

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
        -Message (
            'Starting Visual Studio 2022 Professional validation.'
        )

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        throw (
            "Visual Studio installation directory was not found: " +
            "'$installDirectory'."
        )
    }

    $devenvPath = Join-Path `
        $installDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $devenvPath `
            -PathType Leaf
    )) {
        throw (
            "Visual Studio devenv.exe was not found: '$devenvPath'."
        )
    }

    $devenv = Get-Item `
        -LiteralPath $devenvPath `
        -ErrorAction Stop

    if ($devenv.Length -le 0) {
        throw 'Visual Studio devenv.exe is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $devenvPath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Visual Studio executable version: " +
            "'$($devenv.VersionInfo.FileVersion)'."
        )

    #
    # Locate vswhere.exe.
    #
    $vsWhereCandidates = @(
        (
            'C:\Program Files (x86)\Microsoft Visual Studio\' +
            'Installer\vswhere.exe'
        )
        (
            'C:\Program Files\Microsoft Visual Studio\' +
            'Installer\vswhere.exe'
        )
    )

    $vsWherePath = $vsWhereCandidates |
        Where-Object {
            Test-Path `
                -LiteralPath $_ `
                -PathType Leaf
        } |
        Select-Object -First 1

    if ($vsWherePath) {
        $requiredComponents = @(
            $component.Validation.RequiredWorkloads
        )

        $vsWhereArguments = @(
            '-products'
            '*'
            '-installationPath'
            $installDirectory
        )

        foreach ($workload in $requiredComponents) {
            $vsWhereArguments += @(
                '-requires'
                $workload
            )
        }

        $vsWhereArguments += @(
            '-property'
            'installationPath'
        )

        $output = @(
            & $vsWherePath @vsWhereArguments 2>&1
        )

        if ($LASTEXITCODE -ne 0) {
            throw (
                "vswhere.exe returned exit code '$LASTEXITCODE'."
            )
        }

        $detectedInstallation = (
            $output |
                ForEach-Object {
                    [string]$_
                } |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_)
                } |
                Select-Object -First 1
        )

        if ([string]::IsNullOrWhiteSpace(
            $detectedInstallation
        )) {
            throw (
                'Visual Studio was found, but the required ' +
                'workloads were not confirmed by vswhere.'
            )
        }

        $expectedPath = (
            [System.IO.Path]::GetFullPath(
                $installDirectory
            )
        ).TrimEnd('\')

        $actualPath = (
            [System.IO.Path]::GetFullPath(
                $detectedInstallation
            )
        ).TrimEnd('\')

        if (-not [string]::Equals(
            $actualPath,
            $expectedPath,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected Visual Studio installation path. " +
                "Expected '$expectedPath', detected '$actualPath'."
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Visual Studio required workloads were validated.'
            )
    }
    else {
        Write-ImageFactoryLog `
            -Level WARN `
            -Message (
                'vswhere.exe was not found. Visual Studio workload ' +
                'validation could not be performed.'
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Visual Studio 2022 Professional validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Visual Studio 2022 Professional validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}