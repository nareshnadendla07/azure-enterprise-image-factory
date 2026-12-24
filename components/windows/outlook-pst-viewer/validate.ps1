<#
.SYNOPSIS
Validates the Outlook PST Viewer installation.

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
        -Message 'Starting Outlook PST Viewer validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        throw (
            "Outlook PST Viewer installation directory was not found: " +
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
            "Outlook PST Viewer executable was not found: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'Outlook PST Viewer executable is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $executablePath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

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
            throw (
                'Unable to determine Outlook PST Viewer version.'
            )
        }

        Assert-ImageFactoryMinimumVersion `
            -Name $component.Component.DisplayName `
            -ActualVersion $detectedVersion `
            -MinimumVersion $minimumVersion |
        Out-Null
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Outlook PST Viewer validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Outlook PST Viewer validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}