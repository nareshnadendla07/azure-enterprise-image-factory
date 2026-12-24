<#
.SYNOPSIS
Validates IBM Aspera Connect.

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
        -Message 'Starting IBM Aspera Connect validation.'

    $executablePath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "IBM Aspera Connect executable was not found: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'IBM Aspera Connect executable is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $executablePath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    $detectedVersion = [string](
        $file.VersionInfo.FileVersion
    )

    if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
        $detectedVersion = [string](
            $file.VersionInfo.ProductVersion
        )
    }

    if (
        -not [string]::IsNullOrWhiteSpace(
            $component.Validation.MinimumVersion
        )
    ) {
        if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
            throw (
                'Unable to determine IBM Aspera Connect version.'
            )
        }

        Assert-ImageFactoryMinimumVersion `
            -Name 'IBM Aspera Connect' `
            -ActualVersion $detectedVersion `
            -MinimumVersion (
                $component.Validation.MinimumVersion
            ) |
        Out-Null
    }

    #
    # Shortcut.
    #
    if ($component.Validation.RequireShortcut) {
        $shortcutPath = [string](
            $component.Shortcut.Path
        )

        if (-not (
            Test-Path `
                -LiteralPath $shortcutPath `
                -PathType Leaf
        )) {
            throw (
                "IBM Aspera Connect shortcut was not found: " +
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
                    "IBM Aspera Connect shortcut targets " +
                    "'$actualTarget', expected '$expectedTarget'."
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
        -Message (
            'IBM Aspera Connect validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'IBM Aspera Connect validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}