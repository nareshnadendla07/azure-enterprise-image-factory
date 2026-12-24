<#
.SYNOPSIS
Applies the approved Windows platform baseline.

.DESCRIPTION
Applies approved .NET Framework and browser policy registry settings
defined in component.psd1.

.EXITCODES
0  Baseline applied successfully or already compliant.
1  Baseline configuration failed.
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

function Set-BaselineRegistrySetting {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Type,

        [Parameter(Mandatory)]
        [object]$Value
    )

    #
    # Create the registry path when required.
    #
    if (-not (
        Test-Path `
            -LiteralPath $Path
    )) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Creating registry path '$Path'."
            )

        New-Item `
            -Path $Path `
            -Force `
            -ErrorAction Stop |
        Out-Null
    }

    New-ItemProperty `
        -Path $Path `
        -Name $Name `
        -PropertyType $Type `
        -Value $Value `
        -Force `
        -ErrorAction Stop |
    Out-Null

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Configured registry setting '$Path\$Name'."
        )
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Starting Windows platform baseline configuration.'
        )

    Assert-ImageFactoryAdministrator

    #
    # Existing compliance check.
    #
    if ($component.Behaviour.ValidateBeforeInstall) {
        $isCompliant = Test-ImageFactoryComponentCompliance `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters @{
                ManifestPath = $ManifestPath
            }

        if ($isCompliant) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    'Windows platform baseline is already compliant.'
                )

            exit 0
        }
    }

    #
    # .NET Framework strong cryptography.
    #
    if (
        $component.Configuration.DotNetStrongCryptography.Enabled
    ) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Configuring .NET Framework strong cryptography.'
            )

        foreach (
            $setting in
            @(
                $component.Configuration.
                    DotNetStrongCryptography.RegistrySettings
            )
        ) {
            Set-BaselineRegistrySetting `
                -Path $setting.Path `
                -Name $setting.Name `
                -Type $setting.Type `
                -Value $setting.Value
        }
    }

    #
    # Browser download policies.
    #
    if (
        $component.Configuration.BrowserDownloadPolicies.Enabled
    ) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Configuring enterprise browser download policies.'
            )

        foreach (
            $setting in
            @(
                $component.Configuration.
                    BrowserDownloadPolicies.RegistrySettings
            )
        ) {
            Set-BaselineRegistrySetting `
                -Path $setting.Path `
                -Name $setting.Name `
                -Type $setting.Type `
                -Value $setting.Value

            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "$($setting.Product) download prompt policy enabled."
                )
        }
    }

    #
    # Post-configuration validation.
    #
    if ($component.Behaviour.ValidateAfterInstall) {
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
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Windows platform baseline configured successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Windows platform baseline configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}