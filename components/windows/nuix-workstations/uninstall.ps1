<#
.SYNOPSIS
Removes the Nuix workstation versions managed by this component.

.DESCRIPTION
Removes only approved Nuix versions declared in component.psd1 and the
managed Nuix Engine directory.

Supports -WhatIf and -Confirm.

.EXITCODES
0     Removed, already absent, or WhatIf completed.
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
        -Message 'Starting managed Nuix workstation removal.'

    Assert-ImageFactoryAdministrator

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductPattern
    )

    $rebootRequired = $false

    foreach ($workstation in @(
        $component.Installation.Workstations
    )) {
        $requiredVersion = ConvertTo-ImageFactoryVersion `
            -Value $workstation.MinimumVersion

        $targets = @(
            $installations |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace(
                        [string]$_.DisplayVersion
                    ) -and
                    (
                        ConvertTo-ImageFactoryVersion `
                            -Value $_.DisplayVersion
                    ) -eq $requiredVersion
                }
        )

        foreach ($installation in $targets) {
            $productCode = [string](
                $installation.ProductCode
            )

            if (
                [string]::IsNullOrWhiteSpace($productCode) -or
                $productCode -notmatch
                '^\{[0-9A-Fa-f-]{36}\}$'
            ) {
                throw (
                    "A valid MSI product code was not found for " +
                    "'$($installation.DisplayName)' " +
                    "version '$($installation.DisplayVersion)'."
                )
            }

            if ($PSCmdlet.ShouldProcess(
                "$($installation.DisplayName) " +
                "$($installation.DisplayVersion)",
                'Uninstall managed Nuix workstation'
            )) {
                $result = Invoke-ImageFactoryMsiUninstall `
                    -ProductCode $productCode `
                    -LogPath (
                        'C:\ProgramData\ImageFactory\Logs\' +
                        "$($workstation.Id.ToLowerInvariant())-" +
                        'uninstall.log'
                    )

                if ($result.RebootRequired) {
                    $rebootRequired = $true
                }
            }
        }
    }

    #
    # Remove managed Engine content.
    #
    $engineDirectory = [string](
        $component.Installation.EngineDirectory
    )

    if (
        (Test-Path -LiteralPath $engineDirectory) -and
        $PSCmdlet.ShouldProcess(
            $engineDirectory,
            'Remove managed Nuix Engine files'
        )
    ) {
        Remove-Item `
            -LiteralPath $engineDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    #
    # Verify each targeted version is gone.
    #
    $remaining = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductPattern
    )

    if (-not $rebootRequired) {
        foreach ($workstation in @(
            $component.Installation.Workstations
        )) {
            $requiredVersion = ConvertTo-ImageFactoryVersion `
                -Value $workstation.MinimumVersion

            $stillInstalled = $remaining |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace(
                        [string]$_.DisplayVersion
                    ) -and
                    (
                        ConvertTo-ImageFactoryVersion `
                            -Value $_.DisplayVersion
                    ) -eq $requiredVersion
                } |
                Select-Object -First 1

            if ($stillInstalled) {
                throw (
                    "Managed Nuix version '$requiredVersion' " +
                    'remains installed.'
                )
            }
        }

        if (Test-Path -LiteralPath $engineDirectory) {
            throw (
                'Managed Nuix Engine directory remains after removal.'
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Managed Nuix workstation removal completed successfully.'
        )

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix workstation removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}