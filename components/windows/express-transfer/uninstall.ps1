<#
.SYNOPSIS
Removes Express Transfer.

.DESCRIPTION
Stops Express Transfer only when explicitly permitted, executes the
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
        -Message 'Starting Express Transfer removal.'

    Assert-ImageFactoryAdministrator

    #
    # Find installed application first.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Express Transfer is not installed.'

        exit 0
    }

    $rebootRequired = $false

    foreach ($installation in $installations) {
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

        if ($match.Success) {
            $uninstaller = $match.Groups[1].Value
            $arguments = $match.Groups[2].Value
        }
        else {
            $match = [regex]::Match(
                $uninstallCommand,
                '^\s*(.+?\.exe)\s*(.*)$',
                [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
            )

            if (-not $match.Success) {
                throw (
                    'Unable to parse the registered Express Transfer ' +
                    'uninstall command.'
                )
            }

            $uninstaller = $match.Groups[1].Value.Trim()
            $arguments = $match.Groups[2].Value.Trim()
        }

        if (
            $arguments -notmatch
            '(?i)/silent|/verysilent|/quiet'
        ) {
            $arguments = (
                "$arguments /VERYSILENT /SUPPRESSMSGBOXES /NORESTART"
            ).Trim()
        }

        if ($PSCmdlet.ShouldProcess(
            $installation.DisplayName,
            'Uninstall Express Transfer'
        )) {
            $result = Invoke-ImageFactoryProcess `
                -FilePath $uninstaller `
                -ArgumentList @(
                    $arguments
                ) `
                -SuccessExitCodes @(0) `
                -RebootExitCodes @(3010)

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
            'Express Transfer remains registered after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Express Transfer removal completed successfully.'

    if ($rebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Express Transfer removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}