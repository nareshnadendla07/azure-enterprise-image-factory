<#
.SYNOPSIS
Enables approved Windows optional features.

.DESCRIPTION
Enables Windows optional features declared in component.psd1 and validates
the resulting configuration.

.EXITCODES
0     Configuration succeeded or features are already compliant.
3010  Configuration succeeded and reboot is required.
1     Configuration failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    ),

    [Parameter()]
    [string]$SourcePath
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
        -Message 'Starting Windows feature configuration.'

    Assert-ImageFactoryAdministrator

    #
    # Already compliant?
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
                    'Required Windows features are already enabled.'
                )

            exit 0
        }
    }

    $rebootRequired = $false

    foreach (
        $feature in
        @($component.Configuration.Features)
    ) {
        if (-not $feature.Enabled) {
            continue
        }

        $featureName = [string]$feature.Name

        $currentState = Get-WindowsOptionalFeature `
            -Online `
            -FeatureName $featureName `
            -ErrorAction Stop

        if ($currentState.State -eq 'Enabled') {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "Windows feature '$featureName' is already enabled."
                )

            continue
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Enabling Windows feature '$featureName'."
            )

        $parameters = @{
            Online      = $true
            FeatureName = $featureName
            All         = $true
            NoRestart   = $true
            ErrorAction = 'Stop'
        }

        #
        # Optional Features-on-Demand/SxS source.
        #
        if (-not [string]::IsNullOrWhiteSpace($SourcePath)) {
            $parameters.Source = $SourcePath

            #
            # Prevent fallback to Windows Update when an approved
            # offline source has explicitly been supplied.
            #
            $parameters.LimitAccess = $true
        }

        $result = Enable-WindowsOptionalFeature `
            @parameters

        if ($result.RestartNeeded) {
            $rebootRequired = $true
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Windows feature '$featureName' enabled successfully."
            )
    }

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
            'Windows feature configuration completed successfully.'
        )

    if ($rebootRequired) {
        Write-ImageFactoryLog `
            -Level WARN `
            -Message (
                'A reboot is required to complete Windows feature ' +
                'configuration.'
            )

        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Windows feature configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}