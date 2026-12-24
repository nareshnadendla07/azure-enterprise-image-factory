<#
.SYNOPSIS
Validates the PuTTY installation.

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
        -Message 'Starting PuTTY validation.'

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        throw (
            'PuTTY was not found in the uninstall registry.'
        )
    }

    $installation = $installations |
        Where-Object {
            -not [string]::IsNullOrWhiteSpace(
                [string]$_.DisplayVersion
            )
        } |
        Sort-Object {
            ConvertTo-ImageFactoryVersion `
                -Value $_.DisplayVersion
        } -Descending |
        Select-Object -First 1

    if (-not $installation) {
        throw (
            'PuTTY was detected, but no readable version was available.'
        )
    }

    Assert-ImageFactoryMinimumVersion `
        -Name $installation.DisplayName `
        -ActualVersion $installation.DisplayVersion `
        -MinimumVersion (
            $component.Validation.MinimumVersion
        ) |
    Out-Null

    $puttyPath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $puttyPath `
            -PathType Leaf
    )) {
        throw (
            "PuTTY executable was not found: '$puttyPath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $puttyPath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'PuTTY executable is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $puttyPath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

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
                "PuTTY Public Desktop shortcut was not found: " +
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
                    $puttyPath
                )
            )

            if (-not [string]::Equals(
                $actualTarget,
                $expectedTarget,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                throw (
                    "PuTTY shortcut target is '$actualTarget'; " +
                    "expected '$expectedTarget'."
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
            "Validated PuTTY version '$($installation.DisplayVersion)'."
        )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'PuTTY validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'PuTTY validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}