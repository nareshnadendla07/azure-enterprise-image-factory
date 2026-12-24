<#
.SYNOPSIS
Extracts the approved offline AVD Configuration package.

.DESCRIPTION
Validates the staged Configuration.zip and extracts it into the configured
AVD configuration directory.

Existing extracted content is replaced by default to prevent stale files.

.EXITCODES
0  Extraction and validation succeeded.
1  Extraction or validation failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    ),

    [Parameter()]
    [switch]$PreserveExistingFiles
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

    $destinationDirectory = (
        $component.Installation.ExtractedDirectory
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting AVD configuration package extraction.'

    #
    # Validate package before extraction.
    #
    Invoke-ImageFactoryValidation `
        -ValidationScriptPath (
            Join-Path `
                $component.ManifestDirectory `
                $component.Scripts.Validate
        ) `
        -Parameters @{
            ManifestPath = $ManifestPath
        } |
    Out-Null

    if (-not (
        Test-Path `
            -LiteralPath $zipPath `
            -PathType Leaf
    )) {
        throw "Configuration package was not found: '$zipPath'."
    }

    if (
        (Test-Path `
            -LiteralPath $destinationDirectory `
            -PathType Container) -and
        -not $PreserveExistingFiles
    ) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Removing existing extraction directory " +
                "'$destinationDirectory'."
            )

        Remove-Item `
            -LiteralPath $destinationDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    New-Item `
        -Path $destinationDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Extracting '$zipPath' to '$destinationDirectory'."
        )

    Expand-Archive `
        -LiteralPath $zipPath `
        -DestinationPath $destinationDirectory `
        -Force `
        -ErrorAction Stop

    #
    # Validate resulting extracted content.
    #
    Invoke-ImageFactoryValidation `
        -ValidationScriptPath (
            Join-Path `
                $component.ManifestDirectory `
                $component.Scripts.Validate
        ) `
        -Parameters @{
            ManifestPath          = $ManifestPath
            ValidateExtractedFiles = $true
        } |
    Out-Null

    $extractedFiles = @(
        Get-ChildItem `
            -LiteralPath $destinationDirectory `
            -File `
            -Recurse `
            -ErrorAction Stop
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'AVD configuration package extracted successfully. ' +
            "Files extracted: $($extractedFiles.Count)."
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'AVD configuration package extraction failed. ' +
            $_.Exception.Message
        )

    exit 1
}