<#
.SYNOPSIS
Removes the staged offline AVD Configuration package.

.DESCRIPTION
Removes the staged Configuration.zip and extracted configuration directory.

This does not uninstall the AVD Agent or Boot Loader and does not unregister
the session host.

.EXITCODES
0  Files removed, did not exist, or WhatIf completed.
1  Cleanup failed.
#>

[CmdletBinding(SupportsShouldProcess)]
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

    Assert-ImageFactoryAdministrator

    $zipPath = Join-Path `
        $component.Installation.WorkingDirectory `
        $component.Package.BlobName

    $temporaryPath = "$zipPath.download"

    $extractedDirectory = (
        $component.Installation.ExtractedDirectory
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Starting AVD configuration package cleanup.'
        )

    foreach ($path in @(
        $extractedDirectory
        $temporaryPath
        $zipPath
    )) {
        if (
            (Test-Path -LiteralPath $path) -and
            $PSCmdlet.ShouldProcess(
                $path,
                'Remove staged AVD configuration content'
            )
        ) {
            Remove-Item `
                -LiteralPath $path `
                -Recurse `
                -Force `
                -ErrorAction Stop
        }
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    foreach ($path in @(
        $extractedDirectory
        $temporaryPath
        $zipPath
    )) {
        if (Test-Path -LiteralPath $path) {
            throw (
                "AVD configuration content remains after cleanup: " +
                "'$path'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'AVD configuration package cleanup completed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'AVD configuration package cleanup failed. ' +
            $_.Exception.Message
        )

    exit 1
}