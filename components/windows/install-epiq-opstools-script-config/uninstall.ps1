<#
.SYNOPSIS
Validates the Epiq Nuix Ops Tools deployment.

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
        -Message 'Starting Epiq Nuix Ops Tools validation.'

    $nuixDirectory = [string](
        $component.Installation.NuixDestination
    )

    $opsToolsDirectory = [string](
        $component.Installation.OpsToolsDestination
    )

    #
    # Nuix ProgramData content.
    #
    if (-not (
        Test-Path `
            -LiteralPath $nuixDirectory `
            -PathType Container
    )) {
        throw (
            "Nuix ProgramData directory was not found: " +
            "'$nuixDirectory'."
        )
    }

    $nuixFiles = @(
        Get-ChildItem `
            -LiteralPath $nuixDirectory `
            -File `
            -Recurse `
            -ErrorAction Stop
    )

    if ($nuixFiles.Count -eq 0) {
        throw (
            'Nuix ProgramData directory contains no files.'
        )
    }

    foreach (
        $requiredFile in
        @($component.Validation.RequiredNuixFiles)
    ) {
        if ([string]::IsNullOrWhiteSpace($requiredFile)) {
            continue
        }

        $requiredPath = Join-Path `
            $nuixDirectory `
            $requiredFile

        if (-not (
            Test-Path `
                -LiteralPath $requiredPath `
                -PathType Leaf
        )) {
            throw (
                "Required Nuix file was not found: " +
                "'$requiredPath'."
            )
        }
    }

    #
    # Program Files Ops Tools content.
    #
    if (-not (
        Test-Path `
            -LiteralPath $opsToolsDirectory `
            -PathType Container
    )) {
        throw (
            "Ops Tools directory was not found: " +
            "'$opsToolsDirectory'."
        )
    }

    $opsFiles = @(
        Get-ChildItem `
            -LiteralPath $opsToolsDirectory `
            -File `
            -Recurse `
            -ErrorAction Stop
    )

    if ($opsFiles.Count -eq 0) {
        throw (
            'Ops Tools installation directory contains no files.'
        )
    }

    foreach (
        $requiredFile in
        @($component.Validation.RequiredOpsToolsFiles)
    ) {
        if ([string]::IsNullOrWhiteSpace($requiredFile)) {
            continue
        }

        $requiredPath = Join-Path `
            $opsToolsDirectory `
            $requiredFile

        if (-not (
            Test-Path `
                -LiteralPath $requiredPath `
                -PathType Leaf
        )) {
            throw (
                "Required Ops Tools file was not found: " +
                "'$requiredPath'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Nuix files: $($nuixFiles.Count); " +
            "Ops Tools files: $($opsFiles.Count)."
        )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Epiq Nuix Ops Tools validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Epiq Nuix Ops Tools validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}