<#
.SYNOPSIS
Validates the PuTTY installation.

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
    ),
    [Parameter()]
    [object]$ComponentSnapshot,
    [Parameter()]
    [string]$ExpectedMinimumVersion = ''
)

throw 'Guarded PuTTY draft: do not run.'

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

try {
    if ($PSBoundParameters.ContainsKey('ComponentSnapshot')) {
        if ($null -eq $ComponentSnapshot) { throw 'Component snapshot is null.' }
        $component = $ComponentSnapshot
    } else {
        $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath
    }
    $useSelectedVersion = $PSBoundParameters.ContainsKey('ExpectedMinimumVersion')
    if (-not $useSelectedVersion -and
        -not $PSBoundParameters.ContainsKey('ComponentSnapshot') -and
        -not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION) -and
        $component.Package -is [hashtable] -and
        $component.Package.ContainsKey('SelectionSources') -and
        $component.Package.SelectionSources) {
        $ExpectedMinimumVersion = [string]$component.Release.Version
        $useSelectedVersion = $true
    }
    function ConvertTo-PuttyComparableVersion {
        param([string]$Value)
        if ($Value -notmatch '^\d+(\.\d+){1,3}$') { throw 'Version must have two to four numeric components.' }
        $parsed = ConvertTo-ImageFactoryVersion -Value $Value
        return ('{0}.{1}.{2}.{3}' -f $parsed.Major, $parsed.Minor, [Math]::Max(0, $parsed.Build), [Math]::Max(0, $parsed.Revision))
    }
    $minimumVersion = [string]$component.Validation.MinimumVersion
    if ($useSelectedVersion) {
        $selectedComparable = ConvertTo-PuttyComparableVersion $ExpectedMinimumVersion
        $floorComparable = ConvertTo-PuttyComparableVersion $minimumVersion
        Assert-ImageFactoryMinimumVersion -Name 'Selected PuTTY' -ActualVersion $selectedComparable -MinimumVersion $floorComparable | Out-Null
        $minimumVersion = $selectedComparable
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting PuTTY validation.'

    $installations = @(
        Get-ImageFactoryInstalledApplication `
            -Name $component.Validation.ExpectedProductName
    )

    if ($installations.Count -eq 0) {
        throw (
            'PuTTY was not found in the uninstall registry.'
        )
    }

    $installation = $installations |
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
            'PuTTY was detected, but no readable version was available.'
        )
    }

    $actualVersion = [string]$installation.DisplayVersion
    if ($useSelectedVersion) { $actualVersion = ConvertTo-PuttyComparableVersion $actualVersion }

    Assert-ImageFactoryMinimumVersion `
        -Name $installation.DisplayName `
        -ActualVersion $actualVersion `
        -MinimumVersion $minimumVersion |
    Out-Null

    $puttyPath = Join-Path `
        $component.Installation.InstallDirectory `
        $component.Validation.ExpectedExecutable

    if (-not (
        Test-Path `
            -LiteralPath $puttyPath `
            -PathType Leaf
    )) {
        throw (
            "PuTTY executable was not found: '$puttyPath'."
        )
    }

    $file = Get-Item `
        -LiteralPath $puttyPath `
        -ErrorAction Stop

    if ($file.Length -le 0) {
        throw 'PuTTY executable is empty.'
    }

    if ($component.Validation.RequireSignature) {
        Assert-ImageFactorySignature `
            -Path $puttyPath `
            -ExpectedPublisher (
                $component.Validation.ExpectedPublisher
            ) |
        Out-Null
    }

    if ($component.Validation.RequireShortcut) {
        $shortcutPath = [string](
            $component.Installation.ShortcutPath
        )

        if (-not (
            Test-Path `
                -LiteralPath $shortcutPath `
                -PathType Leaf
        )) {
            throw (
                "PuTTY Public Desktop shortcut was not found: " +
                "'$shortcutPath'."
            )
        }

        $shell = $null
        $shortcut = $null

        try {
            $shell = New-Object `
                -ComObject WScript.Shell

            $shortcut = $shell.CreateShortcut(
                $shortcutPath
            )

            $actualTarget = (
                [System.IO.Path]::GetFullPath(
                    $shortcut.TargetPath
                )
            )

            $expectedTarget = (
                [System.IO.Path]::GetFullPath(
                    $puttyPath
                )
            )

            if (-not [string]::Equals(
                $actualTarget,
                $expectedTarget,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                throw (
                    "PuTTY shortcut target is '$actualTarget'; " +
                    "expected '$expectedTarget'."
                )
            }
        }
        finally {
            if ($null -ne $shortcut) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                    $shortcut
                )
            }

            if ($null -ne $shell) {
                [void][Runtime.InteropServices.Marshal]::ReleaseComObject(
                    $shell
                )
            }
        }
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Validated PuTTY version '$($installation.DisplayVersion)'."
        )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'PuTTY validation succeeded.'

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'PuTTY validation failed. ' +
            $_.Exception.Message
        )

    exit 1
}