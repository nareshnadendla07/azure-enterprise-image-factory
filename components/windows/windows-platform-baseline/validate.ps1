<#
.SYNOPSIS
Validates the Windows platform baseline.

.DESCRIPTION
Validates approved .NET Framework and browser policy registry settings
defined in component.psd1.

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

function Assert-BaselineRegistrySetting {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Mandatory)]
        [object]$ExpectedValue
    )

    if (-not (
        Test-Path `
            -LiteralPath $Path
    )) {
        throw (
            "Required registry path was not found: '$Path'."
        )
    }

    $registry = Get-ItemProperty `
        -LiteralPath $Path `
        -Name $Name `
        -ErrorAction Stop

    $actualValue = $registry.$Name

    if ($null -eq $actualValue) {
        throw (
            "Registry value '$Name' was not found under '$Path'."
        )
    }

    if (
        [string]$actualValue -ne
        [string]$ExpectedValue
    ) {
        throw (
            "Registry setting '$Name' under '$Path' has value " +
            "'$actualValue'; expected '$ExpectedValue'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Validated registry setting '$Path\$Name' = " +
            "'$actualValue'."
        )
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Starting Windows platform baseline validation.'
        )

    #
    # Validate .NET Framework strong cryptography.
    #
    if (
        $component.Configuration.DotNetStrongCryptography.Enabled
    ) {
        foreach (
            $setting in
            @(
                $component.Configuration.
                    DotNetStrongCryptography.RegistrySettings
            )
        ) {
            Assert-BaselineRegistrySetting `
                -Path $setting.Path `
                -Name $setting.Name `
                -ExpectedValue $setting.Value
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                '.NET Framework strong cryptography validated.'
            )
    }

    #
    # Validate browser download policies.
    #
    if (
        $component.Configuration.BrowserDownloadPolicies.Enabled
    ) {
        foreach (
            $setting in
            @(
                $component.Configuration.
                    BrowserDownloadPolicies.RegistrySettings
            )
        ) {
            Assert-BaselineRegistrySetting `
                -Path $setting.Path `
                -Name $setting.Name `
                -ExpectedValue $setting.Value

            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "$($setting.Product) download policy validated."
                )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Windows platform baseline validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Windows platform baseline validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}