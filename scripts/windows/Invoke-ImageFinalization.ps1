<#
.SYNOPSIS
Finalizes a Windows image before capture.

.DESCRIPTION
Removes known AppX packages that can block Sysprep, optionally configures
the timezone, waits for required Azure guest-agent services, removes stale
Sysprep configuration, runs Sysprep and waits for the image to reach the
generalized OOBE state.

.EXITCODES
0  Image finalization succeeded.
1  Image finalization failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$TimeZoneId = 'GMT Standard Time',

    [Parameter()]
    [ValidateRange(60, 3600)]
    [int]$ServiceTimeoutSeconds = 600,

    [Parameter()]
    [ValidateRange(60, 3600)]
    [int]$SysprepTimeoutSeconds = 1200
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

function Wait-ImageFactoryService {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Mandatory)]
        [int]$TimeoutSeconds
    )

    $service = Get-Service `
        -Name $Name `
        -ErrorAction SilentlyContinue

    if (-not $service) {
        Write-ImageFactoryLog `
            -Level WARN `
            -Message (
                "Service '$Name' was not found. Skipping."
            )

        return
    }

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    while ($service.Status -ne 'Running') {
        if ($stopwatch.Elapsed.TotalSeconds -ge $TimeoutSeconds) {
            throw (
                "Timed out waiting for service '$Name' " +
                "to enter Running state."
            )
        }

        Start-Sleep -Seconds 5

        $service.Refresh()
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Service '$Name' is running."
        )
}

function Remove-ImageFactoryAppxPackage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$NamePattern
    )

    $packages = @(
        Get-AppxPackage `
            -AllUsers `
            -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Name -like $NamePattern -or
            $_.PackageFullName -like $NamePattern
        }
    )

    if ($packages.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "No AppX package matched '$NamePattern'."
            )

        return
    }

    foreach ($package in $packages) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Removing AppX package " +
                "'$($package.PackageFullName)'."
            )

        Remove-AppxPackage `
            -Package $package.PackageFullName `
            -AllUsers `
            -ErrorAction SilentlyContinue
    }
}

try {
    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Windows image finalization.'

    Assert-ImageFactoryAdministrator

    #
    # Time zone.
    #
    if (-not [string]::IsNullOrWhiteSpace($TimeZoneId)) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Setting timezone to '$TimeZoneId'."
            )

        Set-TimeZone `
            -Id $TimeZoneId `
            -ErrorAction Stop
    }

    #
    # Remove AppX packages known to interfere with Sysprep.
    #
    $appxPatterns = @(
        'JAMSoftware.TreeSizeContextMenu*'
        'NotepadPlusPlus*'
        'Microsoft.CommandPalette*'
        'Microsoft.PowerToys.FileLocksmithContextMenu*'
        'Microsoft.PowerToys.ImageResizerContextMenu*'
        'Microsoft.PowerToys.PowerRenameContextMenu*'
        'Microsoft.Ink.Handwriting.Main.en-US*'
    )

    foreach ($pattern in $appxPatterns) {
        Remove-ImageFactoryAppxPackage `
            -NamePattern $pattern
    }

    #
    # Remove provisioned copies where applicable.
    #
    foreach ($pattern in $appxPatterns) {
        $provisionedPackages = @(
            Get-AppxProvisionedPackage `
                -Online `
                -ErrorAction SilentlyContinue |
            Where-Object {
                $_.DisplayName -like $pattern -or
                $_.PackageName -like $pattern
            }
        )

        foreach ($package in $provisionedPackages) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "Removing provisioned AppX package " +
                    "'$($package.PackageName)'."
                )

            Remove-AppxProvisionedPackage `
                -Online `
                -PackageName $package.PackageName `
                -ErrorAction SilentlyContinue |
            Out-Null
        }
    }

    #
    # Wait for Azure guest-agent services before Sysprep.
    #
    Wait-ImageFactoryService `
        -Name 'RdAgent' `
        -TimeoutSeconds $ServiceTimeoutSeconds

    Wait-ImageFactoryService `
        -Name 'WindowsAzureGuestAgent' `
        -TimeoutSeconds $ServiceTimeoutSeconds

    #
    # Remove stale Sysprep unattend file.
    #
    $unattendPath = Join-Path `
        $env:SystemRoot `
        'System32\Sysprep\unattend.xml'

    if (
        Test-Path `
            -LiteralPath $unattendPath `
            -PathType Leaf
    ) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Removing stale Sysprep unattend file " +
                "'$unattendPath'."
            )

        Remove-Item `
            -LiteralPath $unattendPath `
            -Force `
            -ErrorAction Stop
    }

    #
    # Remove stale SysPrepExternal Generalize values.
    #
    $generalizePath = (
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\' +
        'Setup\SysPrepExternal\Generalize'
    )

    if (Test-Path -LiteralPath $generalizePath) {
        $properties = (
            Get-ItemProperty `
                -LiteralPath $generalizePath `
                -ErrorAction SilentlyContinue
        ).PSObject.Properties |
        Where-Object {
            $_.Name -notmatch '^PS'
        }

        foreach ($property in $properties) {
            Remove-ItemProperty `
                -LiteralPath $generalizePath `
                -Name $property.Name `
                -ErrorAction SilentlyContinue
        }
    }

    #
    # Run Sysprep.
    #
    $sysprepPath = Join-Path `
        $env:SystemRoot `
        'System32\Sysprep\Sysprep.exe'

    if (-not (
        Test-Path `
            -LiteralPath $sysprepPath `
            -PathType Leaf
    )) {
        throw (
            "Sysprep executable was not found: '$sysprepPath'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Sysprep.'

    $result = Invoke-ImageFactoryProcess `
        -FilePath $sysprepPath `
        -ArgumentList @(
            '/oobe'
            '/generalize'
            '/quiet'
            '/quit'
        ) `
        -SuccessExitCodes @(0) `
        -TimeoutSeconds $SysprepTimeoutSeconds

    #
    # Wait for generalized OOBE state.
    #
    $statePath = (
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\' +
        'Setup\State'
    )

    $expectedState = (
        'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE'
    )

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    while ($true) {
        $imageState = [string](
            Get-ItemProperty `
                -LiteralPath $statePath `
                -Name 'ImageState' `
                -ErrorAction Stop
        ).ImageState

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Current image state: '$imageState'."
            )

        if ($imageState -eq $expectedState) {
            break
        }

        if (
            $stopwatch.Elapsed.TotalSeconds -ge
            $SysprepTimeoutSeconds
        ) {
            throw (
                'Timed out waiting for Sysprep image state ' +
                "'$expectedState'. Current state: '$imageState'."
            )
        }

        Start-Sleep -Seconds 5
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Windows image finalization and Sysprep completed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Windows image finalization failed. ' +
            $_.Exception.Message
        )

    exit 1
}