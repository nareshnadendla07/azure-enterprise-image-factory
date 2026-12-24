<#
.SYNOPSIS
Validates the offline AVD Configuration package.

.DESCRIPTION
Validates the approved Configuration.zip package, SHA-256 hash, ZIP integrity,
archive path safety, required archive files, and optionally the extracted
configuration directory.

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
    [switch]$ValidateExtractedFiles
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

function ConvertTo-NormalizedArchivePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    return $Path.Trim().Replace('\', '/').TrimStart('/')
}

function Test-IsUnsafeArchivePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    $normalizedPath = ConvertTo-NormalizedArchivePath `
        -Path $Path

    return (
        $normalizedPath -match '(^|/)\.\.(/|$)' -or
        $normalizedPath -match '^[A-Za-z]:' -or
        $Path.StartsWith('/') -or
        $Path.StartsWith('\')
    )
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    $zipPath = Join-Path `
        $component.Installation.WorkingDirectory `
        $component.Package.BlobName

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting AVD configuration package validation.'

    if (-not (
        Test-Path `
            -LiteralPath $zipPath `
            -PathType Leaf
    )) {
        throw "Configuration package was not found: '$zipPath'."
    }

    $zipFile = Get-Item `
        -LiteralPath $zipPath `
        -ErrorAction Stop

    if ($zipFile.Length -le 0) {
        throw "Configuration package is empty: '$zipPath'."
    }

    if ([string]::IsNullOrWhiteSpace(
        [string]$component.Package['Sha256']
    )) {
        throw 'Approved package SHA-256 is not configured.'
    }

    #
    # Shared SHA-256 validation.
    #
    Assert-ImageFactoryFileHash `
        -Path $zipPath `
        -ExpectedSha256 $component.Package['Sha256'] |
    Out-Null

    #
    # ZIP structure and safety validation.
    #
    Add-Type `
        -AssemblyName System.IO.Compression.FileSystem `
        -ErrorAction Stop

    $archive = $null

    try {
        $archive = [System.IO.Compression.ZipFile]::OpenRead(
            $zipPath
        )

        $entries = @(
            $archive.Entries |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_.Name)
                }
        )

        if ($entries.Count -eq 0) {
            throw (
                'Configuration package does not contain any files.'
            )
        }

        foreach ($entry in $entries) {
            if (Test-IsUnsafeArchivePath -Path $entry.FullName) {
                throw (
                    "Unsafe ZIP archive path detected: " +
                    "'$($entry.FullName)'."
                )
            }
        }

        #
        # Required archive files.
        #
        foreach (
            $requiredFile in
            $component.Validation.RequiredArchiveFiles
        ) {
            if ([string]::IsNullOrWhiteSpace($requiredFile)) {
                continue
            }

            $normalizedRequired = (
                ConvertTo-NormalizedArchivePath `
                    -Path $requiredFile
            )

            $requiredLeaf = [System.IO.Path]::GetFileName(
                $normalizedRequired
            )

            $match = $entries |
                Where-Object {
                    (
                        ConvertTo-NormalizedArchivePath `
                            -Path $_.FullName
                    ) -ieq $normalizedRequired -or
                    $_.Name -ieq $requiredLeaf
                } |
                Select-Object -First 1

            if (-not $match) {
                throw (
                    "Required archive file was not found: " +
                    "'$requiredFile'."
                )
            }
        }
    }
    finally {
        if ($null -ne $archive) {
            $archive.Dispose()
        }
    }

    #
    # Optional extracted-file validation.
    #
    if ($ValidateExtractedFiles) {
        $extractedDirectory = (
            $component.Installation.ExtractedDirectory
        )

        if (-not (
            Test-Path `
                -LiteralPath $extractedDirectory `
                -PathType Container
        )) {
            throw (
                "Extracted directory was not found: " +
                "'$extractedDirectory'."
            )
        }

        $extractedFiles = @(
            Get-ChildItem `
                -LiteralPath $extractedDirectory `
                -File `
                -Recurse `
                -ErrorAction Stop
        )

        if ($extractedFiles.Count -eq 0) {
            throw (
                'The extracted configuration directory is empty.'
            )
        }

        foreach (
            $requiredFile in
            $component.Validation.RequiredExtractedFiles
        ) {
            if ([string]::IsNullOrWhiteSpace($requiredFile)) {
                continue
            }

            $requiredPath = Join-Path `
                $extractedDirectory `
                $requiredFile

            if (-not (
                Test-Path `
                    -LiteralPath $requiredPath `
                    -PathType Leaf
            )) {
                throw (
                    "Required extracted file was not found: " +
                    "'$requiredPath'."
                )
            }
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'AVD configuration package validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'AVD configuration package validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}