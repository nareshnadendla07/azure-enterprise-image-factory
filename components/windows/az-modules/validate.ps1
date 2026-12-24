<#
.SYNOPSIS
Validates the approved Azure PowerShell modules.

.DESCRIPTION
Validates exact approved module versions, AllUsers installation paths,
successful imports, and required Azure commands.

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

function Test-ModulePath {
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
    $requiredCommands = $component.Configuration.RequiredCommands
    $approvedModulePaths = @(
        $component.Installation.ModulePaths
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Azure PowerShell module validation.'

    if (
        $null -eq $requiredModules -or
        $requiredModules.Count -eq 0
    ) {
        throw 'No approved PowerShell modules are configured.'
    }

    $validatedModules = @()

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

        if ($installedModules.Count -eq 0) {
            throw "Required module '$moduleName' is not installed."
        }

        $approvedModules = @(
            $installedModules |
                Where-Object {
                    [version]$_.Version -eq $requiredVersion
                }
        )

        if ($approvedModules.Count -eq 0) {
            $versions = (
                $installedModules.Version |
                    Sort-Object -Unique -Descending
            ) -join ', '

            throw (
                "'$moduleName' version '$requiredVersion' is not " +
                "installed. Available versions: $versions."
            )
        }

        $approvedModule = $approvedModules |
            Where-Object {
                Test-ModulePath `
                    -ModuleBase $_.ModuleBase `
                    -ApprovedRoots $approvedModulePaths
            } |
            Select-Object -First 1

        if (-not $approvedModule) {
            throw (
                "'$moduleName' version '$requiredVersion' is not " +
                'installed under an approved AllUsers module path.'
            )
        }

        Remove-Module `
            -Name $moduleName `
            -Force `
            -ErrorAction SilentlyContinue

        Import-Module `
            -Name $moduleName `
            -RequiredVersion $requiredVersion `
            -Force `
            -Global `
            -ErrorAction Stop

        $importedModule = Get-Module `
            -Name $moduleName `
            -ErrorAction SilentlyContinue |
            Where-Object {
                [version]$_.Version -eq $requiredVersion
            } |
            Select-Object -First 1

        if (-not $importedModule) {
            throw (
                "'$moduleName' was imported, but approved version " +
                "'$requiredVersion' is not loaded."
            )
        }

        if (-not (
            Test-ModulePath `
                -ModuleBase $importedModule.ModuleBase `
                -ApprovedRoots $approvedModulePaths
        )) {
            throw (
                "'$moduleName' was loaded from an unapproved path: " +
                "'$($importedModule.ModuleBase)'."
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Validated '$moduleName' version '$requiredVersion'."
            )

        $validatedModules += $moduleName
    }

    #
    # Validate required commands and their source modules.
    #
    foreach ($commandName in (
        $requiredCommands.Keys |
            Sort-Object
    )) {
        $expectedModule = [string](
            $requiredCommands[$commandName]
        )

        $command = Get-Command `
            -Name $commandName `
            -CommandType Cmdlet, Function `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.Source -eq $expectedModule
            } |
            Select-Object -First 1

        if (-not $command) {
            throw (
                "Required command '$commandName' from module " +
                "'$expectedModule' is unavailable."
            )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Validated command '$commandName' from " +
                "'$expectedModule'."
            )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Azure PowerShell module validation succeeded.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Azure PowerShell module validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}
finally {
    if ($null -ne $validatedModules) {
        foreach ($moduleName in (
            $validatedModules |
                Select-Object -Unique
        )) {
            Remove-Module `
                -Name $moduleName `
                -Force `
                -ErrorAction SilentlyContinue
        }
    }
}