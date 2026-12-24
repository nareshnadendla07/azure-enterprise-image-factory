<#
.SYNOPSIS
Removes eDiscoTECH.

.DESCRIPTION
Runs the registered application uninstaller when available, removes residual
application files and eDiscoTECH registry configuration, and verifies removal.

Supports -WhatIf and -Confirm.

.EXITCODES
0     Removed, not installed, or WhatIf completed.
3010  Removal succeeded and reboot is required.
1     Removal failed.
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'High'
)]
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
        -Message 'Starting eDiscoTECH removal.'

    Assert-ImageFactoryAdministrator

    $rebootRequired = $false

    #
    # Registered installation.
    #
    $installation = Get-ImageFactoryInstalledApplication `
        -Name 'eDiscoTECH' |
        Select-Object -First 1

    if ($installation) {
        $productCode = [string](
            $installation.ProductCode
        )

        if ($productCode -match '^\{[0-9A-Fa-f-]{36}\}$') {
            if ($PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Uninstall eDiscoTECH'
            )) {
                $result = Invoke-ImageFactoryMsiUninstall `
                    -ProductCode $productCode `
                    -LogPath (
                        'C:\ProgramData\ImageFactory\Logs\' +
                        'edisco-tech-msi-uninstall.log'
                    )

                if ($result.RebootRequired) {
                    $rebootRequired = $true
                }
            }
        }
        else {
            throw (
                'eDiscoTECH is registered, but a valid MSI ' +
                'product code was not found.'
            )
        }
    }

    #
    # Residual application directory.
    #
    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (
        (Test-Path -LiteralPath $installDirectory) -and
        $PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove residual eDiscoTECH files'
        )
    ) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    #
    # Registry configuration.
    #
    $registryPath = [string](
        $component.Configuration.RegistryPath
    )

    $registryName = [string](
        $component.Configuration.RegistryName
    )

    if (
        (Test-Path -LiteralPath $registryPath) -and
        $PSCmdlet.ShouldProcess(
            "$registryPath\$registryName",
            'Remove eDiscoTECH registry configuration'
        )
    ) {
        Remove-ItemProperty `
            -LiteralPath $registryPath `
            -Name $registryName `
            -Force `
            -ErrorAction SilentlyContinue
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    if (
        -not $rebootRequired -and
        (Test-Path -LiteralPath $installDirectory)
    ) {
        throw 'eDiscoTECH installation directory remains.'
    }

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name 'eDiscoTECH'
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw 'eDiscoTECH remains registered after removal.'
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'eDiscoTECH removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'eDiscoTECH removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}