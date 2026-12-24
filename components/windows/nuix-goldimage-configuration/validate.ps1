[CmdletBinding()]
param(
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    )
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Nuix gold image validation.'

    if (-not (
        Test-Path `
            -LiteralPath $component.Installation.NuixProgramDataDirectory `
            -PathType Container
    )) {
        throw 'Nuix ProgramData directory is missing.'
    }

    if (-not (
        Test-Path `
            -LiteralPath $component.Installation.NuixEngineDirectory `
            -PathType Container
    )) {
        throw 'Nuix Engine directory is missing.'
    }

    foreach ($destination in $component.Installation.FfmpegDestinations) {
        foreach ($name in @(
            'ffmpeg.exe'
            'ffplay.exe'
            'ffprobe.exe'
        )) {
            $path = Join-Path $destination $name

            if (-not (
                Test-Path `
                    -LiteralPath $path `
                    -PathType Leaf
            )) {
                throw "Required multimedia tool is missing: '$path'."
            }
        }
    }

    foreach ($directory in $component.Installation.DataDirectories) {
        if (-not (
            Test-Path `
                -LiteralPath $directory `
                -PathType Container
        )) {
            throw "Required data directory is missing: '$directory'."
        }
    }

    if (-not (
        Test-Path `
            -LiteralPath (
                $component.Installation.AutomateConfigDestination
            ) `
            -PathType Leaf
    )) {
        throw 'Nuix Automate config.yml is missing.'
    }

    foreach ($serviceName in $component.Automate.Services) {
        $service = Get-CimInstance `
            -ClassName Win32_Service `
            -Filter "Name='$serviceName'" `
            -ErrorAction Stop

        if (-not [string]::Equals(
            [string]$service.StartName,
            [string]$component.Automate.GmsaAccount,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw (
                "Service '$serviceName' is using '$($service.StartName)' " +
                "instead of '$($component.Automate.GmsaAccount)'."
            )
        }

        if ($service.State -ne 'Running') {
            throw "Service '$serviceName' is not running."
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Nuix gold image validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix gold image validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}