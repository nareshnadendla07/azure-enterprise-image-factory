<#
.SYNOPSIS
Removes Microsoft Power BI Desktop.

.DESCRIPTION
Stops Power BI Desktop only when explicitly permitted, executes the
registered uninstaller and verifies removal.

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
    ),

    [Parameter()]
    [switch]$AllowProcessTermination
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
        -Message 'Starting Microsoft Power BI Desktop removal.'

    Assert-ImageFactoryAdministrator

    $runningProcesses = @(
        Get-Process `
            -Name 'PBIDesktop' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        throw (
            'Power BI Desktop is currently running. ' +
            'Close it or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'Power BI Desktop processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Microsoft Power BI Desktop is not installed.'

        exit 0
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
        $productCode = [string](
            $installation.ProductCode
        )

        #
        # Use MSI uninstall when the registration provides a product code.
        #
        if (
            -not [string]::IsNullOrWhiteSpace($productCode) -and
            $productCode -match '^\{[0-9A-Fa-f-]{36}\}$'
        ) {
            if ($PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Uninstall Microsoft Power BI Desktop'
            )) {
                $result = Invoke-ImageFactoryMsiUninstall `
                    -ProductCode $productCode `
                    -LogPath (
                        'C:\ProgramData\ImageFactory\Logs\' +
                        'power-bi-desktop-uninstall.log'
                    )

                if ($result.RebootRequired) {
                    $rebootRequired = $true
                }
            }

            continue
        }

        #
        # Fall back to registered uninstall command.
        #
        $uninstallCommand = if (
            -not [string]::IsNullOrWhiteSpace(
                [string]$installation.QuietUninstallString
            )
        ) {
            [string]$installation.QuietUninstallString
        }
        else {
            [string]$installation.UninstallString
        }

        if ([string]::IsNullOrWhiteSpace($uninstallCommand)) {
            throw (
                "No uninstall command was found for " +
                "'$($installation.DisplayName)'."
            )
        }

        $match = [regex]::Match(
            $uninstallCommand,
            '^\s*"([^"]+)"\s*(.*)$'
        )

        if (-not $match.Success) {
            throw (
                'Unable to parse the registered Power BI Desktop ' +
                'uninstall command.'
            )
        }

        $uninstaller = $match.Groups[1].Value
        $arguments   = $match.Groups[2].Value

        if ($arguments -notmatch '(?i)quiet') {
            $arguments = (
                "$arguments -quiet -norestart"
            ).Trim()
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall Microsoft Power BI Desktop'
        )) {
            $result = Invoke-ImageFactoryProcess `
                -FilePath $uninstaller `
                -ArgumentList @(
                    $arguments
                ) `
                -SuccessExitCodes @(0) `
                -RebootExitCodes @(
                    1641
                    3010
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
            'Microsoft Power BI Desktop remains registered after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Microsoft Power BI Desktop removal completed successfully.'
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
            'Microsoft Power BI Desktop removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}