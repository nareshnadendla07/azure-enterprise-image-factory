<#
.SYNOPSIS
Validates the RDCMan installation.

.DESCRIPTION
Validates the application directory, executable, optional version and
signature requirements, and Public Desktop shortcut.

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
        -Message 'Starting RDCMan validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        throw (
            "RDCMan installation directory was not found: " +
            "'$installDirectory'."
        )
    }

    $executablePath = Join-Path `
        $installDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "RDCMan executable was not found: '$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'RDCMan executable is empty.'
    }

    #
    # Optional signature validation.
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
    # Optional version validation.
    #
    $minimumVersion = [string](
        $component.Validation.MinimumVersion
    )

    if (-not [string]::IsNullOrWhiteSpace($minimumVersion)) {
        $detectedVersion = [string](
            $file.VersionInfo.FileVersion
        )

        if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
            $detectedVersion = [string](
                $file.VersionInfo.ProductVersion
            )
        }

        if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
            throw 'Unable to determine RDCMan version.'
        }

        Assert-ImageFactoryMinimumVersion `
            -Name $component.Component.DisplayName `
            -ActualVersion $detectedVersion `
            -MinimumVersion $minimumVersion |
        Out-Null
    }

    #
    # Shortcut.
    #
    if ($component.Validation.RequireShortcut) {
        $shortcutPath = [string](
            $component.Installation.ShortcutPath
        )

        if (-not (
            Test-Path `
                -LiteralPath $shortcutPath `
                -PathType Leaf
        )) {
            throw (
                "RDCMan Public Desktop shortcut was not found: " +
                "'$shortcutPath'."
            )
        }

        $shell = $null
        $shortcut = $null

        try {
            $shell = New-Object `
                -ComObject WScript.Shell

            $shortcut = $shell.CreateShortcut(
                $shortcutPath
            )

            $actualTarget = (
                [System.IO.Path]::GetFullPath(
                    $shortcut.TargetPath
                )
            )

            $expectedTarget = (
                [System.IO.Path]::GetFullPath(
                    $executablePath
                )
            )

            if (-not [string]::Equals(
                $actualTarget,
                $expectedTarget,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                throw (
                    "RDCMan shortcut target is '$actualTarget'; " +
                    "expected '$expectedTarget'."
                )
            }

            $actualWorkingDirectory = (
                [System.IO.Path]::GetFullPath(
                    $shortcut.WorkingDirectory
                )
            ).TrimEnd('\')

            $expectedWorkingDirectory = (
                [System.IO.Path]::GetFullPath(
                    $installDirectory
                )
            ).TrimEnd('\')

            if (-not [string]::Equals(
                $actualWorkingDirectory,
                $expectedWorkingDirectory,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                throw (
                    'RDCMan shortcut working directory is incorrect.'
                )
            }
        }
        finally {
            if ($null -ne $shortcut) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                    $shortcut
                )
            }

            if ($null -ne $shell) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                    $shell
                )
            }
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'RDCMan validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'RDCMan validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}