<#
.SYNOPSIS
Validates the eDiscoTECH installation.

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
        -Message 'Starting eDiscoTECH validation.'

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        throw (
            "eDiscoTECH installation directory was not found: " +
            "'$installDirectory'."
        )
    }

    #
    # Licence file.
    #
    if ($component.Validation.RequireLicenseFile) {
        $licensePath = Join-Path `
            $installDirectory `
            $component.License.FileName

        if (-not (
            Test-Path `
                -LiteralPath $licensePath `
                -PathType Leaf
        )) {
            throw (
                "eDiscoTECH licence file was not found: " +
                "'$licensePath'."
            )
        }

        if ((Get-Item -LiteralPath $licensePath).Length -le 0) {
            throw 'eDiscoTECH licence file is empty.'
        }

        Assert-ImageFactoryFileHash `
            -Path $licensePath `
            -ExpectedSha256 $component.License.Sha256 |
        Out-Null
    }

    #
    # Registry configuration.
    #
    if ($component.Validation.RequireRegistry) {
        $registryPath = [string](
            $component.Configuration.RegistryPath
        )

        if (-not (
            Test-Path `
                -LiteralPath $registryPath
        )) {
            throw (
                "eDiscoTECH registry path was not found: " +
                "'$registryPath'."
            )
        }

        $registry = Get-ItemProperty `
            -LiteralPath $registryPath `
            -ErrorAction Stop

        $propertyName = [string](
            $component.Configuration.RegistryName
        )

        $property = $registry.PSObject.Properties[
            $propertyName
        ]

        if ($null -eq $property) {
            throw (
                "Registry property '$propertyName' was not found."
            )
        }

        $actualValue = [string]$property.Value
        $expectedValue = [string](
            $component.Configuration.ServiceEndpoint
        )

        if (-not [string]::Equals(
            $actualValue,
            $expectedValue,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Unexpected eDiscoTECH registry value. Expected " +
                "'$expectedValue', found '$actualValue'."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'eDiscoTECH validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'eDiscoTECH validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}