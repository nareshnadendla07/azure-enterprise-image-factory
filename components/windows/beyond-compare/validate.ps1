<#
.SYNOPSIS
Validates the Beyond Compare 5 installation.

.DESCRIPTION
Validates the executable, exact approved version, Authenticode publisher,
licence file and optional File Explorer context-menu configuration.

The licence contents are never read or written to logs.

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
        -Message 'Starting Beyond Compare 5 validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    $executablePath = Join-Path `
        $installDirectory `
        $component.Installation.ExecutableName

    $licensePath = Join-Path `
        $installDirectory `
        $component.License.FileName

    #
    # Executable.
    #
    if (-not (
        Test-Path `
            -LiteralPath $executablePath `
            -PathType Leaf
    )) {
        throw (
            "Beyond Compare executable was not found: " +
            "'$executablePath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $executablePath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'Beyond Compare executable is empty.'
    }

    #
    # Publisher.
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
    # Exact version.
    #
    $detectedVersion = [string](
        $file.VersionInfo.FileVersion
    )

    if ([string]::IsNullOrWhiteSpace($detectedVersion)) {
        throw (
            'Unable to determine the Beyond Compare file version.'
        )
    }

    $actualVersion = ConvertTo-ImageFactoryVersion `
        -Value $detectedVersion

    $requiredVersion = ConvertTo-ImageFactoryVersion `
        -Value $component.Validation.RequiredVersion

    if ($actualVersion -ne $requiredVersion) {
        throw (
            "Unexpected Beyond Compare version. Required " +
            "'$requiredVersion', detected '$actualVersion'."
        )
    }

    #
    # Licence integrity.
    #
    if (-not (
        Test-Path `
            -LiteralPath $licensePath `
            -PathType Leaf
    )) {
        throw (
            "Beyond Compare licence file was not found: " +
            "'$licensePath'."
        )
    }

    if ((Get-Item -LiteralPath $licensePath).Length -le 0) {
        throw 'Beyond Compare licence file is empty.'
    }

    Assert-ImageFactoryFileHash `
        -Path $licensePath `
        -ExpectedSha256 $component.License.Sha256 |
    Out-Null

    #
    # Context menu.
    #
    if ($component.Validation.RequireContextMenu) {
        $contextMenuPath = (
            $component.ContextMenu.RegistryPath
        )

        $commandPath = Join-Path `
            $contextMenuPath `
            'command'

        if (-not (Test-Path -LiteralPath $contextMenuPath)) {
            throw (
                'Beyond Compare context-menu registry key ' +
                'was not found.'
            )
        }

        if (-not (Test-Path -LiteralPath $commandPath)) {
            throw (
                'Beyond Compare context-menu command key ' +
                'was not found.'
            )
        }

        $menu = Get-ItemProperty `
            -LiteralPath $contextMenuPath `
            -ErrorAction Stop

        if ($menu.MUIVerb -ne $component.ContextMenu.Label) {
            throw (
                "Unexpected context-menu label '$($menu.MUIVerb)'."
            )
        }

        if (-not [string]::Equals(
            [string]$menu.Icon,
            $executablePath,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected context-menu icon '$($menu.Icon)'."
            )
        }

        $commandKey = Get-Item `
            -LiteralPath $commandPath `
            -ErrorAction Stop

        $actualCommand = [string](
            $commandKey.GetValue('')
        )

        $expectedCommand = (
            "`"$executablePath`" /options"
        )

        if (-not [string]::Equals(
            $actualCommand,
            $expectedCommand,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected context-menu command. Expected " +
                "'$expectedCommand', detected '$actualCommand'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Beyond Compare 5 validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Beyond Compare 5 validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}