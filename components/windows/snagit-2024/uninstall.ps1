<#
.SYNOPSIS
Removes TechSmith Snagit 2024.

.DESCRIPTION
Removes only the Snagit installation managed by this component.

Microsoft Edge WebView2 Runtime is intentionally retained because it may be
shared by other installed applications.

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
        -Message 'Starting Snagit 2024 removal.'

    Assert-ImageFactoryAdministrator

    #
    # Protect running Snagit applications.
    #
    $runningProcesses = @(
        Get-Process `
            -Name (
                'Snagit32',
                'SnagitEditor',
                'SnagitCapture',
                'Snagit'
            ) `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        $processIds = (
            $runningProcesses.Id |
                Sort-Object -Unique
        ) -join ', '

        throw (
            'Snagit is currently running. ' +
            "Process IDs: $processIds. Close Snagit or use " +
            '-AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'Snagit processes',
            'Terminate'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    #
    # Find Snagit installations.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName |
        Where-Object {
            $_.DisplayName -like '*Snagit*'
        }
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Snagit is not installed.'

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
            "$($installation.DisplayName) " +
            "$($installation.DisplayVersion)",
            'Uninstall Snagit'
        )) {
            $result = Invoke-ImageFactoryMsiUninstall `
                -ProductCode $productCode `
                -LogPath (
                    'C:\ProgramData\ImageFactory\Logs\' +
                    'snagit-2024-msi-uninstall.log'
                )

            if ($result.RebootRequired) {
                $rebootRequired = $true
            }
        }
    }

    #
    # WhatIf must not run post-removal verification.
    #
    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    #
    # Verify Snagit removal.
    #
    $remainingInstallations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName |
        Where-Object {
            $_.DisplayName -like '*Snagit*'
        }
    )

    if (
        -not $rebootRequired -and
        $remainingInstallations.Count -gt 0
    ) {
        $remaining = (
            $remainingInstallations |
                ForEach-Object {
                    "$($_.DisplayName) [$($_.DisplayVersion)]"
                }
        ) -join ', '

        throw (
            'Snagit remains registered after removal. ' +
            "Detected: $remaining"
        )
    }

    #
    # Verify running processes are gone when we explicitly terminated them.
    #
    if ($AllowProcessTermination) {
        $remainingProcesses = @(
            Get-Process `
                -Name (
                    'Snagit32',
                    'SnagitEditor',
                    'SnagitCapture',
                    'Snagit'
                ) `
                -ErrorAction SilentlyContinue
        )

        if ($remainingProcesses.Count -gt 0) {
            throw (
                'One or more Snagit processes remain active ' +
                'after removal.'
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Snagit 2024 removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Snagit 2024 removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}