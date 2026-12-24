<#
.SYNOPSIS
Removes Nuix Cloud Asia.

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
        -Message 'Starting Nuix Cloud Asia removal.'

    Assert-ImageFactoryAdministrator

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Nuix Cloud Asia is not installed.'

        exit 0
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
        $productCode = [string](
            $installation.ProductCode
        )

        if (
            [string]::IsNullOrWhiteSpace($productCode) -or
            $productCode -notmatch '^\{[0-9A-Fa-f-]{36}\}$'
        ) {
            throw (
                "A valid MSI product code was not found for " +
                "'$($installation.DisplayName)'."
            )
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall Nuix Cloud Asia'
        )) {
            $result = Invoke-ImageFactoryMsiUninstall `
                -ProductCode $productCode `
                -LogPath (
                    'C:\ProgramData\ImageFactory\Logs\' +
                    'nuix-cloud-asia-msi-uninstall.log'
                )

            if ($result.RebootRequired) {
                $rebootRequired = $true
            }
        }
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if (
        -not $rebootRequired -and
        $remaining.Count -gt 0
    ) {
        throw (
            'Nuix Cloud Asia remains registered after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Nuix Cloud Asia removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix Cloud Asia removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}