# Explicit fresh-process Pester only. Executes pinned selection snippets, not the validator, binary or cloud.
BeforeAll {
    $path = Join-Path $PSScriptRoot 'AzCopy.validate.AzureSelection.Draft.ps1'
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne '45B0BC8346934EBDA96D86FD8C42F699DC2B5F05687CEAEA8022ACDABF122B03') { throw 'Validator draft changed; review before testing.' }
    $source = [IO.File]::ReadAllText($path).Replace("`r`n", "`n")
    $rStart = '    if ($PSBoundParameters.ContainsKey(''ComponentSnapshot'')) {'
    $r = $source.IndexOf($rStart, [StringComparison]::Ordinal)
    $rEnd = $source.IndexOf('    Write-ImageFactoryLog', $r, [StringComparison]::Ordinal)
    $actual = $source.IndexOf('        $actualParts = @($installedVersion.Split(', [StringComparison]::Ordinal)
    if ($r -lt 0 -or $rEnd -le $r -or $actual -lt 0) { throw 'Selection anchors missing.' }
    $c = $source.LastIndexOf('    if ($useSelection) {', $actual, [StringComparison]::Ordinal)
    $cEnd = $source.IndexOf('    Write-ImageFactoryLog', $actual, [StringComparison]::Ordinal)
    if ($c -lt $rEnd -or $cEnd -le $actual) { throw 'Comparison anchors missing.' }
    $resolve = $source.Substring($r, $rEnd - $r)
    $compare = $source.Substring($c, $cEnd - $c)
    if ($resolve -match '(?m)^\s*(Import-Module|&|exit)\b' -or $compare -match '(?m)^\s*(Import-Module|&|exit)\b') { throw 'Unsafe projection.' }
    $header = 'param([hashtable]$ComponentSnapshot, [hashtable]$FakeComponent, [string]$InstalledVersion, [string]$ManifestPath = ''fake'')' + "`n" +
        'function Import-ImageFactoryComponent { param($ManifestPath) if ($null -eq $FakeComponent) { throw ''Unexpected import'' }; return $FakeComponent }' + "`n" +
        'function ConvertTo-ImageFactoryVersion { param($Value) [version]$Value }'
    $footer = '[pscustomobject]@{ UseSelection = $useSelection; SelectedVersion = $selectedVersion }'
    $script:projection = [scriptblock]::Create($header + "`n" + $resolve + "`n" + $compare + "`n" + $footer)
    $script:oldSelection = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
}
Describe 'AzCopy validator draft selection snippets' {
    BeforeEach {
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'fake'
        $script:component = @{ Release = @{ Version = '10.31' }; Package = @{ SelectionSources = @('AzureStorage') } }
    }
    It 'normalizes a frozen snapshot without importing again' {
        $result = & $script:projection -ComponentSnapshot $script:component -InstalledVersion '10.31.0'
        $result.UseSelection | Should -BeTrue
        $result.SelectedVersion | Should -Be ([version]'10.31.0.0')
    }
    It 'rejects an installed version that differs from the snapshot' {
        { & $script:projection -ComponentSnapshot $script:component -InstalledVersion '10.30.9' } | Should -Throw '*does not match*'
    }
    It 'rejects malformed selected versions before comparison' {
        foreach ($v in @('10', '10.31.0.0.1', '10.preview')) {
            $script:component.Release.Version = $v
            { & $script:projection -ComponentSnapshot $script:component -InstalledVersion '10.31.0' } | Should -Throw '*2 to 4 numeric components*'
        }
    }
    It 'requires a non-null explicit snapshot' {
        { & $script:projection -ComponentSnapshot $null -InstalledVersion '10.31.0' } | Should -Throw '*snapshot is required*'
    }
    It 'uses selection in the standalone opted-in path' {
        $result = & $script:projection -FakeComponent $script:component -InstalledVersion '10.31.0'
        $result.UseSelection | Should -BeTrue
        { & $script:projection -FakeComponent $script:component -InstalledVersion '10.31.1' } | Should -Throw '*does not match*'
    }
    It 'keeps the default path when selection is unset' {
        Remove-Item Env:IMAGE_FACTORY_ARTIFACT_SELECTION -ErrorAction SilentlyContinue
        $script:component.Release.Version = 'not-used'
        $result = & $script:projection -FakeComponent $script:component -InstalledVersion '10.31.0'
        $result.UseSelection | Should -BeFalse
        $result.SelectedVersion | Should -BeNullOrEmpty
    }
    It 'keeps the default path when the component is not opted in' {
        $script:component.Package = @{}
        $script:component.Release.Version = 'not-used'
        (& $script:projection -FakeComponent $script:component -InstalledVersion '10.31.0').UseSelection | Should -BeFalse
    }
    It 'compares the fourth version component' {
        $script:component.Release.Version = '10.31.0.2'
        { & $script:projection -ComponentSnapshot $script:component -InstalledVersion '10.31.0.1' } | Should -Throw '*does not match*'
        (& $script:projection -ComponentSnapshot $script:component -InstalledVersion '10.31.0.2').UseSelection | Should -BeTrue
    }
}
AfterAll { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $script:oldSelection }