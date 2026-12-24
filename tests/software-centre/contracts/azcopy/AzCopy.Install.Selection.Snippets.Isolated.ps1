BeforeAll {
    $path = Join-Path $PSScriptRoot 'AzCopy.install.AzureSelection.Draft.ps1'
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne '896F831D942206B72360BF0A039CD65D6F0C0D7C8283703ABD9FF37C80BA0691') { throw 'Installer draft changed; review before running snippet tests.' }
    $script:source = (Get-Content -LiteralPath $path -Raw).Replace("`r`n", "`n")
    $start = $script:source.IndexOf('function New-AzCopyValidationParameters {')
    $middle = $script:source.IndexOf('    $useSelection =', $start)
    $end = $script:source.IndexOf('    Write-ImageFactoryLog', $middle)
    if ($start -lt 0 -or $middle -le $start -or $end -le $middle) { throw 'Snippet anchors changed.' }
    $script:factory = $script:source.Substring($start, $middle - $start)
    $script:freeze = $script:source.Substring($middle, $end - $middle)
    function New-FakeAzCopyComponent {
        @{
            Installation = @{ InstallDirectory = 'X' }
            Package = @{ SelectionSources = @('AzureStorage'); Sha256 = ('a' * 64) }
            Release = @{ Version = '10.31' }
            Validation = @{ ExpectedExecutable = 'azcopy.exe'; ExpectedPublisher = 'Microsoft'; RequireSignature = $true; MinimumVersion = '10.0'; RequireMachinePath = $false }
        }
    }
    function Get-FakeFrozenAzCopy {
        param([hashtable]$Component)
        function ConvertTo-ImageFactoryVersion { param([string]$Value) [version]$Value }
        . ([scriptblock]::Create($script:freeze))
        return $frozen
    }
    function New-FakeAzCopyParameters {
        param([hashtable]$Frozen)
        . ([scriptblock]::Create($script:factory))
        New-AzCopyValidationParameters -Path 'fixture.psd1' -Frozen $Frozen
    }
}
Describe 'AzCopy installer draft selection snippets' {
    BeforeEach {
        $previousSelection = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'fixture'
        $component = New-FakeAzCopyComponent
    }
    AfterEach { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $previousSelection }
    It 'builds independent snapshots and wires two call sites' {
        $frozen = Get-FakeFrozenAzCopy $component
        $component.Release.Version = '9.0'
        $component.Package.Sha256 = ('b' * 64)
        $first = New-FakeAzCopyParameters $frozen
        $first.ComponentSnapshot.Release.Version = '8.0'
        $first.ComponentSnapshot.Package.Sha256 = ('c' * 64)
        $second = New-FakeAzCopyParameters $frozen
        $second.ComponentSnapshot.Release.Version | Should -Be '10.31'
        $second.ComponentSnapshot.Package.Sha256 | Should -Be ('a' * 64)
        ([regex]::Matches($script:source, '-Parameters \(New-AzCopyValidationParameters')).Count | Should -Be 2
    }
    It 'rejects a malformed selected version before validation' {
        $component.Release.Version = 'bad'
        { Get-FakeFrozenAzCopy $component } | Should -Throw '*2 to 4 numeric components*'
    }
    It 'rejects a malformed selected digest before validation' {
        $component.Package.Sha256 = ('a' * 63)
        { Get-FakeFrozenAzCopy $component } | Should -Throw '*SHA-256 is invalid*'
    }
    It 'keeps the default path without a snapshot when selection is unset' {
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $null
        $component.Release.Version = 'bad'
        $frozen = Get-FakeFrozenAzCopy $component
        $frozen | Should -BeNullOrEmpty
        $parameters = New-FakeAzCopyParameters $frozen
        $parameters.ContainsKey('ComponentSnapshot') | Should -BeFalse
        $parameters.ManifestPath | Should -Be 'fixture.psd1'
    }
}