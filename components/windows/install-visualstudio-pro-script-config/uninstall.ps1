<#
.SYNOPSIS
Removes Visual Studio 2022 Professional.

.DESCRIPTION
Uses the Visual Studio Installer to remove the configured Visual Studio
Professional instance.

Supports -WhatIf and -Confirm.

.EXITCODES
0     Removal succeeded, Visual Studio was absent, or WhatIf completed.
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
        -Message (
            'Starting Visual Studio 2022 Professional removal.'
        )

    Assert-ImageFactoryAdministrator

    $installDirectory = [string](
        $component.Installation.InstallDirectory
    )

    if (-not (
        Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container
    )) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Visual Studio 2022 Professional is not installed.'
            )

        exit 0
    }

    $installerCandidates = @(
        (
            'C:\Program Files (x86)\Microsoft Visual Studio\' +
            'Installer\setup.exe'
        )
        (
            'C:\Program Files\Microsoft Visual Studio\' +
            'Installer\setup.exe'
        )
    )

    $installerPath = $installerCandidates |
        Where-Object {
            Test-Path `
                -LiteralPath $_ `
                -PathType Leaf
        } |
        Select-Object -First 1

    if (-not $installerPath) {
        throw (
            'Visual Studio Installer setup.exe was not found. ' +
            'Removal has been blocked.'
        )
    }

    if ($PSCmdlet.ShouldProcess(
        $installDirectory,
        'Remove Visual Studio 2022 Professional'
    )) {
        $result = Invoke-ImageFactoryProcess `
            -FilePath $installerPath `
            -ArgumentList @(
                'uninstall'
                '--installPath'
                $installDirectory
                '--quiet'
                '--norestart'
            ) `
            -SuccessExitCodes @(0) `
            -RebootExitCodes @(
                1641
                3010
            ) `
            -TimeoutSeconds 14400
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    if (
        -not $result.RebootRequired -and
        (Test-Path -LiteralPath $installDirectory)
    ) {
        throw (
            'Visual Studio installation directory remains ' +
            'after removal.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Visual Studio 2022 Professional removal ' +
            'completed successfully.'
        )

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Visual Studio 2022 Professional removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}