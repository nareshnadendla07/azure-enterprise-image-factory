<#
.SYNOPSIS
Creates approved shortcuts on the Windows Public Desktop.

.EXITCODES
0  Shortcut configuration and validation succeeded.
1  Shortcut configuration or validation failed.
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
        [Parameter(Mandatory)]
        [hashtable]$Definition,

        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter()]
        $DefaultValue
    )

    if ($Definition.ContainsKey($Name)) {
        return $Definition[$Name]
    }

    return $DefaultValue
}

function Get-FirstExistingPath {
    param(
        [Parameter()]
        [object[]]$Candidates
    )

    foreach ($candidate in @($Candidates)) {
        if ([string]::IsNullOrWhiteSpace(
            [string]$candidate
        )) {
            continue
        }

        $path = [Environment]::ExpandEnvironmentVariables(
            [string]$candidate
        )

        if (Test-Path -LiteralPath $path) {
            return $path
        }
    }

    return $null
}

function Resolve-Target {
    param(
        [Parameter(Mandatory)]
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

    if ($Definition.ContainsKey('TargetCandidates')) {
        return Get-FirstExistingPath `
            -Candidates $Definition.TargetCandidates
    }

    return $null
}

function Resolve-Source {
    param(
        [Parameter(Mandatory)]
        [hashtable]$Definition
    )

    if ($Definition.ContainsKey('Source')) {
        $source = [Environment]::ExpandEnvironmentVariables(
            [string]$Definition.Source
        )

        if (Test-Path -LiteralPath $source -PathType Leaf) {
            return $source
        }
    }

    if ($Definition.ContainsKey('SourceCandidates')) {
        return Get-FirstExistingPath `
            -Candidates $Definition.SourceCandidates
    }

    return $null
}

function Set-RunAsAdministrator {
    param(
        [Parameter(Mandatory)]
        [string]$ShortcutPath
    )

    $bytes = [System.IO.File]::ReadAllBytes(
        $ShortcutPath
    )

    if ($bytes.Length -lt 22) {
        throw (
            "Shortcut '$ShortcutPath' cannot be updated " +
            'with Run as administrator.'
        )
    }

    $bytes[21] = $bytes[21] -bor 0x20

    [System.IO.File]::WriteAllBytes(
        $ShortcutPath,
        $bytes
    )
}

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Public Desktop shortcut configuration.'

    Assert-ImageFactoryAdministrator

    $publicDesktop = [Environment]::GetFolderPath(
        [Environment+SpecialFolder]::CommonDesktopDirectory
    )

    if ([string]::IsNullOrWhiteSpace($publicDesktop)) {
        throw 'Unable to determine the Windows Public Desktop.'
    }

    New-Item `
        -Path $publicDesktop `
        -ItemType Directory `
        -Force |
    Out-Null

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

            switch ([string]$definition.Type) {
                'Create' {
                    $target = Resolve-Target `
                        -Definition $definition

                    if ([string]::IsNullOrWhiteSpace($target)) {
                        if ($required) {
                            throw (
                                "No valid target found for " +
                                "'$($definition.Name)'."
                            )
                        }

                        Write-ImageFactoryLog `
                            -Level WARN `
                            -Message (
                                "Skipping optional shortcut " +
                                "'$($definition.Name)'."
                            )

                        continue
                    }

                    $validateTargetExists = [bool](
                        Get-Value `
                            -Definition $definition `
                            -Name 'ValidateTargetExists' `
                            -DefaultValue $true
                    )

                    if (
                        $validateTargetExists -and
                        -not (
                            Test-Path `
                                -LiteralPath $target `
                                -PathType Leaf
                        )
                    ) {
                        if ($required) {
                            throw (
                                "Target does not exist for " +
                                "'$($definition.Name)': '$target'."
                            )
                        }

                        continue
                    }

                    $shortcut = $shell.CreateShortcut(
                        $shortcutPath
                    )

                    try {
                        $shortcut.TargetPath = $target

                        $shortcut.Arguments = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'Arguments' `
                                -DefaultValue ''
                        )

                        $workingDirectory = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'WorkingDirectory' `
                                -DefaultValue ''
                        )

                        if (
                            [string]::IsNullOrWhiteSpace(
                                $workingDirectory
                            ) -and
                            $validateTargetExists
                        ) {
                            $workingDirectory = Split-Path `
                                -Path $target `
                                -Parent
                        }

                        if (-not [string]::IsNullOrWhiteSpace(
                            $workingDirectory
                        )) {
                            $shortcut.WorkingDirectory = (
                                [Environment]::ExpandEnvironmentVariables(
                                    $workingDirectory
                                )
                            )
                        }

                        $shortcut.Description = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'Description' `
                                -DefaultValue ''
                        )

                        $icon = [string](
                            Get-Value `
                                -Definition $definition `
                                -Name 'IconLocation' `
                                -DefaultValue ''
                        )

                        if (
                            [string]::IsNullOrWhiteSpace($icon) -and
                            $validateTargetExists
                        ) {
                            $icon = "$target,0"
                        }

                        if (-not [string]::IsNullOrWhiteSpace($icon)) {
                            $shortcut.IconLocation = $icon
                        }

                        $shortcut.Save()
                    }
                    finally {
                        if ($null -ne $shortcut) {
                            [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                                $shortcut
                            )
                        }
                    }

                    if ([bool](
                        Get-Value `
                            -Definition $definition `
                            -Name 'RunAsAdministrator' `
                            -DefaultValue $false
                    )) {
                        Set-RunAsAdministrator `
                            -ShortcutPath $shortcutPath
                    }
                }

                'Copy' {
                    $source = Resolve-Source `
                        -Definition $definition

                    if ([string]::IsNullOrWhiteSpace($source)) {
                        if ($required) {
                            throw (
                                "No valid source found for copied shortcut " +
                                "'$($definition.Name)'."
                            )
                        }

                        continue
                    }

                    Copy-Item `
                        -LiteralPath $source `
                        -Destination $shortcutPath `
                        -Force `
                        -ErrorAction Stop
                }

                default {
                    throw (
                        "Unsupported shortcut type " +
                        "'$($definition.Type)'."
                    )
                }
            }

            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "Configured shortcut '$shortcutPath'."
                )
        }
    }
    finally {
        if ($null -ne $shell) {
            [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                $shell
            )
        }
    }

    if ($component.Behaviour.ValidateAfterInstall) {
        Invoke-ImageFactoryValidation `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters @{
                ManifestPath = $ManifestPath
            } |
        Out-Null
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Public Desktop shortcuts configured successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Desktop shortcut configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}