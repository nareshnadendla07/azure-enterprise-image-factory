<#
.SYNOPSIS
Validates managed Public Desktop shortcuts.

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

function Get-Value {
    param(
        [hashtable]$Definition,
        [string]$Name,
        $DefaultValue
    )

    if ($Definition.ContainsKey($Name)) {
        return $Definition[$Name]
    }

    return $DefaultValue
}

function Resolve-Target {
    param(
        [hashtable]$Definition
    )

    if (
        $Definition.ContainsKey('Target') -and
        -not [string]::IsNullOrWhiteSpace(
            [string]$Definition.Target
        )
    ) {
        return [Environment]::ExpandEnvironmentVariables(
            [string]$Definition.Target
        )
    }

    foreach ($candidate in @(
        $Definition.TargetCandidates
    )) {
        if (
            -not [string]::IsNullOrWhiteSpace(
                [string]$candidate
            ) -and
            (Test-Path -LiteralPath $candidate)
        ) {
            return [string]$candidate
        }
    }

    return $null
}

function Normalize-Path {
    param(
        [string]$Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return ''
    }

    if ($Path.StartsWith('::{')) {
        return $Path
    }

    try {
        return (
            [System.IO.Path]::GetFullPath(
                [Environment]::ExpandEnvironmentVariables($Path)
            )
        ).TrimEnd('\')
    }
    catch {
        return $Path.Trim().TrimEnd('\')
    }
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Public Desktop shortcut validation.'

    $publicDesktop = [Environment]::GetFolderPath(
        [Environment+SpecialFolder]::CommonDesktopDirectory
    )

    $shell = $null

    try {
        $shell = New-Object `
            -ComObject WScript.Shell

        foreach (
            $definition in
            @($component.Configuration.Shortcuts)
        ) {
            $enabled = [bool](
                Get-Value `
                    -Definition $definition `
                    -Name 'Enabled' `
                    -DefaultValue $true
            )

            if (-not $enabled) {
                continue
            }

            $required = [bool](
                Get-Value `
                    -Definition $definition `
                    -Name 'Required' `
                    -DefaultValue $false
            )

            $shortcutPath = Join-Path `
                $publicDesktop `
                "$($definition.Name).lnk"

            if (-not (
                Test-Path `
                    -LiteralPath $shortcutPath `
                    -PathType Leaf
            )) {
                if ($required) {
                    throw (
                        "Required shortcut not found: '$shortcutPath'."
                    )
                }

                continue
            }

            $shortcut = $shell.CreateShortcut(
                $shortcutPath
            )

            try {
                if ([string]$definition.Type -eq 'Create') {
                    $expectedTarget = Resolve-Target `
                        -Definition $definition

                    if (
                        [string]::IsNullOrWhiteSpace(
                            $expectedTarget
                        )
                    ) {
                        if ($required) {
                            throw (
                                "Unable to resolve expected target for " +
                                "'$($definition.Name)'."
                            )
                        }

                        continue
                    }

                    if (
                        $component.Validation.ValidateShortcutTarget -and
                        -not [string]::Equals(
                            (Normalize-Path $shortcut.TargetPath),
                            (Normalize-Path $expectedTarget),
                            [System.StringComparison]::OrdinalIgnoreCase
                        )
                    ) {
                        throw (
                            "Shortcut '$($definition.Name)' has an " +
                            'unexpected target.'
                        )
                    }

                    if ($component.Validation.ValidateArguments) {
                        $expectedArguments = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'Arguments' `
                                -DefaultValue ''
                        )

                        if (-not [string]::Equals(
                            ([string]$shortcut.Arguments).Trim(),
                            $expectedArguments.Trim(),
                            [System.StringComparison]::OrdinalIgnoreCase
                        )) {
                            throw (
                                "Shortcut '$($definition.Name)' has " +
                                'unexpected arguments.'
                            )
                        }
                    }

                    if ($component.Validation.ValidateDescription) {
                        $expectedDescription = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'Description' `
                                -DefaultValue ''
                        )

                        if (
                            -not [string]::IsNullOrWhiteSpace(
                                $expectedDescription
                            ) -and
                            -not [string]::Equals(
                                $shortcut.Description,
                                $expectedDescription,
                                [System.StringComparison]::OrdinalIgnoreCase
                            )
                        ) {
                            throw (
                                "Shortcut '$($definition.Name)' has " +
                                'an unexpected description.'
                            )
                        }
                    }

                    if ($component.Validation.ValidateIcon) {
                        $expectedIcon = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'IconLocation' `
                                -DefaultValue ''
                        )

                        if (
                            -not [string]::IsNullOrWhiteSpace(
                                $expectedIcon
                            ) -and
                            -not [string]::Equals(
                                $shortcut.IconLocation,
                                $expectedIcon,
                                [System.StringComparison]::OrdinalIgnoreCase
                            )
                        ) {
                            throw (
                                "Shortcut '$($definition.Name)' has " +
                                'an unexpected icon.'
                            )
                        }
                    }
                }
                else {
                    if ([string]::IsNullOrWhiteSpace(
                        $shortcut.TargetPath
                    )) {
                        throw (
                            "Copied shortcut '$($definition.Name)' " +
                            'has no target.'
                        )
                    }

                    if (
                        -not $shortcut.TargetPath.StartsWith('::{') -and
                        -not (
                            Test-Path `
                                -LiteralPath $shortcut.TargetPath
                        )
                    ) {
                        throw (
                            "Copied shortcut '$($definition.Name)' " +
                            'targets a missing path.'
                        )
                    }
                }
            }
            finally {
                if ($null -ne $shortcut) {
                    [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                        $shortcut
                    )
                }
            }
        }
    }
    finally {
        if ($null -ne $shell) {
            [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                $shell
            )
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Desktop shortcut validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Desktop shortcut validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}