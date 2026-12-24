<#
.SYNOPSIS
Validates the All Custodian Paths application.

.DESCRIPTION
Validates the application directory, executable, optional version and
signature, and the public desktop shortcut.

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

function Get-ShortcutDetails {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    $shell = $null
    $shortcut = $null

    try {
        $shell = New-Object `
            -ComObject WScript.Shell

        $shortcut = $shell.CreateShortcut($Path)

        [PSCustomObject]@{
            TargetPath = [string]$shortcut.TargetPath

            WorkingDirectory = [string](
                $shortcut.WorkingDirectory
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

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting All Custodian Paths validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    $shortcutPath = [string](
        $component.Installation.ShortcutPath
    )

    $executablePath = Join-Path `
        $installDirectory `
        $component.Installation.ExecutableName

    #
    # Application files.
    #
    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        throw (
            "Installation directory does not exist: " +
            "'$installDirectory'."
        )
    }

    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "Application executable does not exist: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'Application executable is empty.'
    }

    #
    # Optional version validation.
    #
    $minimumVersion = [string](
        $component.Validation.MinimumVersion
    )

    $fileVersion = [string](
        $file.VersionInfo.FileVersion
    )

    if (-not [string]::IsNullOrWhiteSpace($minimumVersion)) {
        if ([string]::IsNullOrWhiteSpace($fileVersion)) {
            throw (
                'A minimum version is configured, but the ' +
                'executable has no readable version.'
            )
        }

        Assert-ImageFactoryMinimumVersion `
            -Name $component.Component.DisplayName `
            -ActualVersion $fileVersion `
            -MinimumVersion $minimumVersion |
        Out-Null
    }

    #
    # Optional signature validation.
    #
    $expectedPublisher = [string](
        $component.Validation.ExpectedPublisher
    )

    if (
        $component.Validation.RequireValidSignature -or
        -not [string]::IsNullOrWhiteSpace($expectedPublisher)
    ) {
        if ([string]::IsNullOrWhiteSpace($expectedPublisher)) {
            $signature = Get-AuthenticodeSignature `
                -LiteralPath $executablePath `
                -ErrorAction Stop

            if ($signature.Status -ne 'Valid') {
                throw (
                    'The executable does not have a valid ' +
                    "Authenticode signature. Status: $($signature.Status)"
                )
            }
        }
        else {
            Assert-ImageFactorySignature `
                -Path $executablePath `
                -ExpectedPublisher $expectedPublisher |
            Out-Null
        }
    }

    #
    # Shortcut validation.
    #
    if (-not (
        Test-Path `
            -LiteralPath $shortcutPath `
            -PathType Leaf
    )) {
        throw (
            "Public desktop shortcut does not exist: " +
            "'$shortcutPath'."
        )
    }

    $shortcut = Get-ShortcutDetails `
        -Path $shortcutPath

    if ([string]::IsNullOrWhiteSpace($shortcut.TargetPath)) {
        throw 'The shortcut target is empty.'
    }

    $expectedTarget = [System.IO.Path]::GetFullPath(
        $executablePath
    ).TrimEnd('\')

    $actualTarget = [System.IO.Path]::GetFullPath(
        $shortcut.TargetPath
    ).TrimEnd('\')

    if (-not [string]::Equals(
        $actualTarget,
        $expectedTarget,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw (
            "Incorrect shortcut target. Expected '$expectedTarget', " +
            "found '$actualTarget'."
        )
    }

    if ([string]::IsNullOrWhiteSpace(
        $shortcut.WorkingDirectory
    )) {
        throw 'The shortcut working directory is empty.'
    }

    $expectedWorkingDirectory = (
        [System.IO.Path]::GetFullPath(
            $installDirectory
        )
    ).TrimEnd('\')

    $actualWorkingDirectory = (
        [System.IO.Path]::GetFullPath(
            $shortcut.WorkingDirectory
        )
    ).TrimEnd('\')

    if (-not [string]::Equals(
        $actualWorkingDirectory,
        $expectedWorkingDirectory,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw (
            'Incorrect shortcut working directory. ' +
            "Expected '$expectedWorkingDirectory', " +
            "found '$actualWorkingDirectory'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'All Custodian Paths validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'All Custodian Paths validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}