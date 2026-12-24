<#
.SYNOPSIS
Silently uninstalls Adobe Acrobat Pro 2020.

.DESCRIPTION
Discovers installed Adobe Acrobat Pro 2020 MSI registrations, optionally
terminates active Acrobat processes, removes the application through
msiexec, and verifies removal.

Common logging, administrative validation and process execution are
provided by the ImageFactory.Component module.

The script does not use Win32_Product and does not delete user data.

.EXITCODES
0     Acrobat was removed, was not installed, or WhatIf completed.
3010  Removal succeeded and a reboot is required.
1     Removal failed.
#>

[CmdletBinding(SupportsShouldProcess)]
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

function Get-RegistryPropertyValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$RegistryItem,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$PropertyName
    )

    $property = $RegistryItem.PSObject.Properties[$PropertyName]

    if ($null -eq $property) {
        return $null
    }

    return $property.Value
}

function Get-AcrobatInstallations {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProductName
    )

    $registryPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $entries = Get-ItemProperty `
        -Path $registryPaths `
        -ErrorAction SilentlyContinue

    foreach ($entry in $entries) {
        $displayName = [string](
            Get-RegistryPropertyValue `
                -RegistryItem $entry `
                -PropertyName 'DisplayName'
        )

        if (
            [string]::IsNullOrWhiteSpace($displayName) -or
            $displayName -match 'Reader' -or
            $displayName -notlike "*$ProductName*"
        ) {
            continue
        }

        [PSCustomObject]@{
            DisplayName = $displayName

            DisplayVersion = [string](
                Get-RegistryPropertyValue `
                    -RegistryItem $entry `
                    -PropertyName 'DisplayVersion'
            )

            Publisher = [string](
                Get-RegistryPropertyValue `
                    -RegistryItem $entry `
                    -PropertyName 'Publisher'
            )

            InstallLocation = [string](
                Get-RegistryPropertyValue `
                    -RegistryItem $entry `
                    -PropertyName 'InstallLocation'
            )

            ProductCode = [string]$entry.PSChildName
            RegistryPath = [string]$entry.PSPath
        }
    }
}

function Get-AcrobatExecutable {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$InstallLocation,

        [Parameter(Mandatory)]
        [object[]]$ConfiguredCandidates
    )

    $candidatePaths = @()

    if (-not [string]::IsNullOrWhiteSpace($InstallLocation)) {
        $candidatePaths += Join-Path `
            -Path $InstallLocation `
            -ChildPath 'Acrobat.exe'

        $candidatePaths += Join-Path `
            -Path $InstallLocation `
            -ChildPath 'Acrobat\Acrobat.exe'
    }

    $candidatePaths += @($ConfiguredCandidates)

    $candidatePaths |
        Select-Object -Unique |
        Where-Object {
            Test-Path `
                -LiteralPath $_ `
                -PathType Leaf
        } |
        Select-Object -First 1
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    $expectedProductName = [string](
        $component.Validation.ExpectedProductName
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Adobe Acrobat Pro 2020 removal.'

    Assert-ImageFactoryAdministrator

    #
    # Discover installed Acrobat registrations
    #
    $installations = @(
        Get-AcrobatInstallations `
            -ProductName $expectedProductName
    )

    if ($installations.Count -eq 0) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Adobe Acrobat Pro 2020 is not installed. ' +
                'No action is required.'
            )

        exit 0
    }

    #
    # Protect running Acrobat sessions
    #
    $runningProcesses = @(
        Get-Process `
            -Name 'Acrobat', 'AcroCEF', 'AcroTray' `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        $processNames = (
            $runningProcesses.ProcessName |
                Sort-Object -Unique
        ) -join ', '

        throw (
            "Adobe processes are running: $processNames. " +
            'Close them or rerun with -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        $processNames = (
            $runningProcesses.ProcessName |
                Sort-Object -Unique
        ) -join ', '

        if (
            $PSCmdlet.ShouldProcess(
                $processNames,
                'Terminate Adobe Acrobat processes'
            )
        ) {
            Write-ImageFactoryLog `
                -Level WARN `
                -Message (
                    "Stopping active Adobe Acrobat processes: " +
                    "$processNames."
                )

            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    $rebootRequired = $false

    #
    # Remove each registered Acrobat MSI product
    #
    foreach ($installation in $installations) {
        $productCode = [string]$installation.ProductCode

        if (
            [string]::IsNullOrWhiteSpace($productCode) -or
            $productCode -notmatch '^\{[0-9A-Fa-f-]{36}\}$'
        ) {
            throw (
                "Unable to determine a valid MSI product code for " +
                "'$($installation.DisplayName)'."
            )
        }

        $displayVersion = if (
            [string]::IsNullOrWhiteSpace(
                [string]$installation.DisplayVersion
            )
        ) {
            'Unknown'
        }
        else {
            $installation.DisplayVersion
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Detected '$($installation.DisplayName)', version " +
                "'$displayVersion', product code '$productCode'."
            )

        if (-not (
            $PSCmdlet.ShouldProcess(
                $installation.DisplayName,
                'Uninstall Adobe Acrobat Pro 2020'
            )
        )) {
            continue
        }

        $msiLogPath = (
            'C:\ProgramData\ImageFactory\Logs\' +
            'Adobe-Acrobat-Pro-2020-msiexec-uninstall.log'
        )

        $result = Invoke-ImageFactoryProcess `
            -FilePath "$env:SystemRoot\System32\msiexec.exe" `
            -ArgumentList @(
                '/x'
                $productCode
                '/qn'
                '/norestart'
                '/L*v'
                "`"$msiLogPath`""
            ) `
            -SuccessExitCodes @(
                0
                1605
                1614
            ) `
            -RebootExitCodes @(
                1641
                3010
            )

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Adobe Acrobat uninstall completed with exit code " +
                "'$($result.ExitCode)'."
            )

        if ($result.RebootRequired) {
            $rebootRequired = $true
        }
    }

    #
    # WhatIf must not be treated as a failed uninstall
    #
    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'WhatIf completed. No applications or processes were changed.'
            )

        exit 0
    }

    #
    # Verify uninstall registration
    #
    $remainingInstallations = @(
        Get-AcrobatInstallations `
            -ProductName $expectedProductName
    )

    if (
        -not $rebootRequired -and
        $remainingInstallations.Count -gt 0
    ) {
        $remainingNames = (
            $remainingInstallations.DisplayName |
                Sort-Object -Unique
        ) -join ', '

        throw (
            "Adobe Acrobat remains registered after uninstall: " +
            "$remainingNames"
        )
    }

    if (
        $rebootRequired -and
        $remainingInstallations.Count -gt 0
    ) {
        $remainingNames = (
            $remainingInstallations.DisplayName |
                Sort-Object -Unique
        ) -join ', '

        Write-ImageFactoryLog `
            -Level WARN `
            -Message (
                "Adobe Acrobat remains registered pending reboot: " +
                "$remainingNames"
            )
    }

    #
    # Verify executable removal
    #
    $remainingExecutables = @()

    foreach ($installation in $installations) {
        $remainingExecutable = Get-AcrobatExecutable `
            -InstallLocation $installation.InstallLocation `
            -ConfiguredCandidates (
                $component.Validation.ExecutableCandidates
            )

        if ($remainingExecutable) {
            $remainingExecutables += $remainingExecutable
        }
    }

    $remainingExecutables = @(
        $remainingExecutables |
            Sort-Object -Unique
    )

    if (
        -not $rebootRequired -and
        $remainingExecutables.Count -gt 0
    ) {
        throw (
            "Acrobat executable remains after uninstall: " +
            "$($remainingExecutables -join ', ')"
        )
    }

    if (
        $rebootRequired -and
        $remainingExecutables.Count -gt 0
    ) {
        Write-ImageFactoryLog `
            -Level WARN `
            -Message (
                "Acrobat executable remains pending reboot: " +
                "$($remainingExecutables -join ', ')"
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Adobe Acrobat Pro 2020 was removed successfully.'
        )

    if ($rebootRequired) {
        Write-ImageFactoryLog `
            -Level WARN `
            -Message 'A reboot is required to complete removal.'

        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Adobe Acrobat Pro 2020 removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}