<#
.SYNOPSIS
Removes approved Azure PowerShell module versions.

.DESCRIPTION
Removes configured Azure PowerShell module versions from approved AllUsers
module directories.

By default only the approved versions are removed. Use -RemoveAllVersions
to remove every installed version of the configured modules.

Supports -WhatIf and -Confirm.

.EXITCODES
0  Modules removed, not installed, or WhatIf completed.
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
    [switch]$RemoveAllVersions
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

function Test-ApprovedModulePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ModuleBase,

        [Parameter(Mandatory)]
        [string[]]$ApprovedRoots
    )

    $modulePath = (
        [System.IO.Path]::GetFullPath($ModuleBase)
    ).TrimEnd('\')

    foreach ($root in $ApprovedRoots) {
        $approvedRoot = (
            [System.IO.Path]::GetFullPath($root)
        ).TrimEnd('\')

        if (
            $modulePath.StartsWith(
                "$approvedRoot\",
                [System.StringComparison]::OrdinalIgnoreCase
            )
        ) {
            return $true
        }
    }

    return $false
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    $requiredModules = $component.Configuration.RequiredModules
    $approvedModulePaths = @(
        $component.Installation.ModulePaths
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Azure PowerShell module removal.'

    Assert-ImageFactoryAdministrator

    foreach ($moduleName in $requiredModules.Keys) {
        Remove-Module `
            -Name $moduleName `
            -Force `
            -ErrorAction SilentlyContinue
    }

    foreach ($moduleName in (
        $requiredModules.Keys |
            Sort-Object
    )) {
        $requiredVersion = ConvertTo-ImageFactoryVersion `
            -Value ([string]$requiredModules[$moduleName])

        $installedModules = @(
            Get-Module `
                -ListAvailable `
                -Name $moduleName `
                -ErrorAction SilentlyContinue
        )

        if ($RemoveAllVersions) {
            $modulesToRemove = $installedModules
        }
        else {
            $modulesToRemove = @(
                $installedModules |
                    Where-Object {
                        [version]$_.Version -eq $requiredVersion
                    }
            )
        }

        if ($modulesToRemove.Count -eq 0) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "No targeted installation of '$moduleName' was found."
                )

            continue
        }

        foreach ($module in $modulesToRemove) {
            if (-not (
                Test-ApprovedModulePath `
                    -ModuleBase $module.ModuleBase `
                    -ApprovedRoots $approvedModulePaths
            )) {
                throw (
                    "Refusing to remove '$moduleName' version " +
                    "'$($module.Version)' because path " +
                    "'$($module.ModuleBase)' is not approved."
                )
            }

            if ($PSCmdlet.ShouldProcess(
                $module.ModuleBase,
                "Remove '$moduleName' version '$($module.Version)'"
            )) {
                Remove-Item `
                    -LiteralPath $module.ModuleBase `
                    -Recurse `
                    -Force `
                    -ErrorAction Stop

                Write-ImageFactoryLog `
                    -Level INFO `
                    -Message (
                        "Removed '$moduleName' version " +
                        "'$($module.Version)'."
                    )
            }
        }
    }

    if ($WhatIfPreference) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'WhatIf completed.'

        exit 0
    }

    #
    # Verify targeted versions are gone.
    #
    foreach ($moduleName in $requiredModules.Keys) {
        $requiredVersion = ConvertTo-ImageFactoryVersion `
            -Value ([string]$requiredModules[$moduleName])

        $remaining = @(
            Get-Module `
                -ListAvailable `
                -Name $moduleName `
                -ErrorAction SilentlyContinue |
                Where-Object {
                    $RemoveAllVersions -or
                    [version]$_.Version -eq $requiredVersion
                }
        )

        if ($remaining.Count -gt 0) {
            throw (
                "Targeted versions of '$moduleName' remain installed."
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Azure PowerShell modules removed successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Azure PowerShell module removal failed. ' +
            $_.Exception.Message
        )

    exit 1
}