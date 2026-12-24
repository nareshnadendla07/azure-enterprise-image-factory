<#
.SYNOPSIS
Validates the TechSmith Snagit 2024 installation.

.DESCRIPTION
Validates the Snagit installation registration and Microsoft Edge WebView2
Runtime dependency.

The licence key is never read, displayed, or written to logs.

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
        -Message 'Starting Snagit 2024 validation.'

    #
    # Validate Snagit registration.
    #
    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        throw (
            'TechSmith Snagit was not found in the uninstall registry.'
        )
    }

    $snagitInstallations = @(
        $installations |
            Where-Object {
                $_.DisplayName -like '*Snagit*'
            }
    )

    if ($snagitInstallations.Count -eq 0) {
        throw (
            'A matching TechSmith Snagit installation was not found.'
        )
    }

    if (
        -not $component.Behaviour.AllowSideBySide -and
        $snagitInstallations.Count -gt 1
    ) {
        $detected = (
            $snagitInstallations |
                ForEach-Object {
                    "$($_.DisplayName) [$($_.DisplayVersion)]"
                }
        ) -join ', '

        throw (
            'Multiple Snagit installations were detected while ' +
            "side-by-side installation is disabled. Detected: $detected"
        )
    }

    $installation = $snagitInstallations |
        Where-Object {
            -not [string]::IsNullOrWhiteSpace(
                [string]$_.DisplayVersion
            )
        } |
        Sort-Object {
            ConvertTo-ImageFactoryVersion `
                -Value $_.DisplayVersion
        } -Descending |
        Select-Object -First 1

    if (-not $installation) {
        throw (
            'Snagit was detected, but no readable installed version ' +
            'was available.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Detected '$($installation.DisplayName)' version " +
            "'$($installation.DisplayVersion)'."
        )

    #
    # Validate publisher when registered.
    #
    if (
        -not [string]::IsNullOrWhiteSpace(
            [string]$installation.Publisher
        ) -and
        $installation.Publisher -notlike (
            "*$($component.Validation.ExpectedPublisher)*"
        )
    ) {
        throw (
            "Unexpected Snagit publisher. Expected a value containing " +
            "'$($component.Validation.ExpectedPublisher)', but found " +
            "'$($installation.Publisher)'."
        )
    }

    #
    # Validate WebView2 Runtime dependency.
    #
    if ($component.Validation.RequireWebView2) {
        $webViewInstallations = @(
            Get-ImageFactoryInstalledApplication `
                -Name 'Microsoft Edge WebView2 Runtime'
        )

        if ($webViewInstallations.Count -eq 0) {
            throw (
                'Microsoft Edge WebView2 Runtime was not found.'
            )
        }

        $webView = $webViewInstallations |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace(
                    [string]$_.DisplayVersion
                )
            } |
            Sort-Object {
                ConvertTo-ImageFactoryVersion `
                    -Value $_.DisplayVersion
            } -Descending |
            Select-Object -First 1

        if ($webView) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "Microsoft Edge WebView2 Runtime version " +
                    "'$($webView.DisplayVersion)' validated."
                )
        }
        else {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    'Microsoft Edge WebView2 Runtime registration validated.'
                )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Snagit 2024 validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Snagit 2024 validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}