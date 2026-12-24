<#
.SYNOPSIS
Removes Microsoft AzCopy.

.DESCRIPTION
Stops active AzCopy processes only when explicitly allowed, removes the
approved installation directory, removes the directory from machine PATH,
and verifies removal.

Supports -WhatIf and -Confirm.

.EXITCODES
0  AzCopy removed, not installed, or WhatIf completed.
1  Removal failed.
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

function Remove-FromPath {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$PathValue,

        [Parameter(Mandatory)]
        [string]$Directory
    )

    $expected = (
        [System.IO.Path]::GetFullPath($Directory)
    ).TrimEnd('\')

    $entries = foreach ($entry in @($PathValue -split ';')) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }

        try {
            $normalized = (
                [System.IO.Path]::GetFullPath($entry.Trim())
            ).TrimEnd('\')
        }
        catch {
            $normalized = $entry.Trim().TrimEnd('\')
        }

        if (-not [string]::Equals(
            $normalized,
            $expected,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            $entry.Trim()
        }
    }

    return (
        $entries |
            Select-Object -Unique
    ) -join ';'
}

function Test-PathEntry {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$PathValue,

        [Parameter(Mandatory)]
        [string]$Directory
    )

    $updated = Remove-FromPath `
        -PathValue $PathValue `
        -Directory $Directory

    return $updated -ne $PathValue
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    $installDirectory = (
        [System.IO.Path]::GetFullPath(
            $component.Installation.InstallDirectory
        )
    ).TrimEnd('\')

    $programFiles = (
        [System.IO.Path]::GetFullPath(
            $env:ProgramFiles
        )
    ).TrimEnd('\')

    #
    # Safety: never recursively remove outside Program Files.
    #
    if (
        $installDirectory -eq $programFiles -or
        -not $installDirectory.StartsWith(
            "$programFiles\",
            [System.StringComparison]::OrdinalIgnoreCase
        )
    ) {
        throw (
            "Refusing to remove unapproved installation directory " +
            "'$installDirectory'."
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Microsoft AzCopy removal.'

    Assert-ImageFactoryAdministrator

    #
    # Protect active transfers.
    #
    $runningProcesses = @(
        Get-Process `
            -Name azcopy `
            -ErrorAction SilentlyContinue
    )

    if (
        $runningProcesses.Count -gt 0 -and
        -not $AllowProcessTermination
    ) {
        $ids = (
            $runningProcesses.Id |
                Sort-Object
        ) -join ', '

        throw (
            "AzCopy is currently running with process ID(s): $ids. " +
            'Wait for active transfers or use -AllowProcessTermination.'
        )
    }

    if ($runningProcesses.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess(
            'AzCopy processes',
            'Terminate active transfers'
        )) {
            $runningProcesses |
                Stop-Process `
                    -Force `
                    -ErrorAction Stop
        }
    }

    #
    # Remove installation directory.
    #
    if (
        (Test-Path `
            -LiteralPath $installDirectory `
            -PathType Container) -and
        $PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove Microsoft AzCopy'
        )
    ) {
        Remove-Item `
            -LiteralPath $installDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    #
    # Remove machine PATH entry.
    #
    $machinePath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    if (
        Test-PathEntry `
            -PathValue $machinePath `
            -Directory $installDirectory
    ) {
        if ($PSCmdlet.ShouldProcess(
            $installDirectory,
            'Remove from machine PATH'
        )) {
            $updatedMachinePath = Remove-FromPath `
                -PathValue $machinePath `
                -Directory $installDirectory

            [Environment]::SetEnvironmentVariable(
                'Path',
                $updatedMachinePath,
                [EnvironmentVariableTarget]::Machine
            )

            $env:Path = Remove-FromPath `
                -PathValue $env:Path `
                -Directory $installDirectory
        }
    }

    #
    # Skip verification under WhatIf.
    #
    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    #
    # Verify.
    #
    if (Test-Path -LiteralPath $installDirectory) {
        throw (
            "AzCopy installation directory remains: " +
            "'$installDirectory'."
        )
    }

    $remainingProcesses = @(
        Get-Process `
            -Name azcopy `
            -ErrorAction SilentlyContinue
    )

    if ($remainingProcesses.Count -gt 0) {
        throw 'One or more AzCopy processes remain active.'
    }

    $machinePathAfter = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    if (
        Test-PathEntry `
            -PathValue $machinePathAfter `
            -Directory $installDirectory
    ) {
        throw 'AzCopy remains configured in the machine PATH.'
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Microsoft AzCopy removed successfully.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft AzCopy removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}