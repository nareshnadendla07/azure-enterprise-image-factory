BeforeAll {
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Common/ConvertTo-ImageFactoryVersion.ps1')
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Validation/Assert-ImageFactoryMinimumVersion.ps1')
    function global:Import-ImageFactoryComponent { [CmdletBinding()] param($ManifestPath) throw 'Unexpected import' }
    function global:Get-ImageFactoryInstalledApplication { [CmdletBinding()] param($Name) throw 'Unexpected registry access' }
    function global:Write-ImageFactoryLog { [CmdletBinding()] param($Level,$Message) }
    function global:Assert-ImageFactorySignature { [CmdletBinding()] param($Path,$ExpectedPublisher) throw 'Unexpected signature access' }
    function global:Test-ZipPath { [CmdletBinding()] param($LiteralPath,$PathType) throw 'Unexpected path access' }
    function global:Get-ZipItem { [CmdletBinding()] param($LiteralPath) throw 'Unexpected file access' }
    function global:Invoke-ZipTestCommand { throw 'Unexpected process invocation' }
    $script:draft = Join-Path $PSScriptRoot '7Zip.Validate.Selection.Draft.ps1'
}
Describe 'Guarded 7-Zip validator draft (isolated)' {
    BeforeEach {
        $source = [IO.File]::ReadAllText($script:draft)
        $guard = "throw 'Unfinished draft; do not run.'"
        $import = 'Import-Module ImageFactory.Component -ErrorAction Stop'
        $pathCall = 'Test-Path -LiteralPath $_ -PathType Leaf'
        $itemCall = 'Get-Item'
        $execCall = '& $sevenZipExecutable 2>&1'
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $actual = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne '0sHcCzyrQ8apN4UTWjglxdYQHSvsRkv+N1iLy7gnzrY=') { throw 'Draft changed; review before testing' }
        $tok = $null; $err = $null
        $ast = [Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
        $calls = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand },$true))
        if ($err.Count -ne 0 -or $calls.Count -ne 1 -or $calls[0].Extent.Text -ne $execCall) { throw 'Unexpected invocation in draft' }
        foreach ($anchor in @($guard,$import,$pathCall,$itemCall,$execCall)) {
            if ([regex]::Matches($source,[regex]::Escape($anchor)).Count -ne 1) { throw "Unsafe or changed draft anchor: $anchor" }
        }
        $source = $source.Replace($guard,'# test copy only').Replace($import,'# no module import')
        $source = $source.Replace($pathCall,'Test-ZipPath -LiteralPath $_ -PathType Leaf').Replace($itemCall,'Get-ZipItem').Replace($execCall,'Invoke-ZipTestCommand')
        $script:validator = Join-Path $TestDrive 'validator.ps1'
        [IO.File]::WriteAllText($script:validator,$source)
        $global:zipFixture = [pscustomobject]@{ Component=@{DisplayName='7-Zip'}; Behaviour=@{AllowSideBySide=$false}; Validation=@{MinimumVersion='24.09'; ExecutableCandidates=@('fake.exe'); RequireSignature=$false; ExpectedPublisher='fake'} }
        $global:zipRegistryVersion = '24.09'
        $global:zipFileVersion = '24.09.0.0'
        Mock Import-ImageFactoryComponent { $global:zipFixture }
        Mock Get-ImageFactoryInstalledApplication { [pscustomobject]@{ DisplayName='7-Zip'; DisplayVersion=$global:zipRegistryVersion } }
        Mock Write-ImageFactoryLog {}
        Mock Test-ZipPath { $true }
        Mock Get-ZipItem { [pscustomobject]@{ VersionInfo=[pscustomobject]@{ FileVersion=$global:zipFileVersion } } }
        Mock Invoke-ZipTestCommand { $global:LASTEXITCODE=0; '7-Zip' }
    }
    It 'preserves the manifest minimum by default' {
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Import-ImageFactoryComponent -Times 1 -Exactly
        Should -Invoke Invoke-ZipTestCommand -Times 1 -Exactly
    }
    It 'uses the snapshot and treats trailing zeros as equal' {
        & $script:validator -ComponentSnapshot $global:zipFixture -ExpectedMinimumVersion '24.09.0'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Import-ImageFactoryComponent -Times 0 -Exactly
    }
    It 'rejects lower and malformed selected versions before registry access' {
        foreach ($version in @('23.01','', '24..09', '24.09-rc', '1.2.3.4.5')) {
            & $script:validator -ComponentSnapshot $global:zipFixture -ExpectedMinimumVersion $version
            $LASTEXITCODE | Should -Be 1
        }
        Should -Invoke Get-ImageFactoryInstalledApplication -Times 0 -Exactly
    }
    It 'checks both registry and file against the selected minimum' {
        $global:zipRegistryVersion = '24.09'; $global:zipFileVersion = '25.01.0.0'
        & $script:validator -ComponentSnapshot $global:zipFixture -ExpectedMinimumVersion '25.01'
        $LASTEXITCODE | Should -Be 1
        $global:zipRegistryVersion = '25.01'; $global:zipFileVersion = '24.09.0.0'
        & $script:validator -ComponentSnapshot $global:zipFixture -ExpectedMinimumVersion '25.01'
        $LASTEXITCODE | Should -Be 1
        $global:zipFileVersion = '25.01.0.0'
        & $script:validator -ComponentSnapshot $global:zipFixture -ExpectedMinimumVersion '25.01'
        $LASTEXITCODE | Should -Be 0
    }
    It 'allows a newer installed version under minimum semantics' {
        $global:zipRegistryVersion = '26.00'; $global:zipFileVersion = '26.00.0.0'
        & $script:validator -ComponentSnapshot $global:zipFixture -ExpectedMinimumVersion '25.01'
        $LASTEXITCODE | Should -Be 0
    }
    It 'rejects a null snapshot' {
        & $script:validator -ComponentSnapshot $null -ExpectedMinimumVersion '25.01'
        $LASTEXITCODE | Should -Be 1
    }
    It 'uses the selected release for standalone validation' {
        $old = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
        try {
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'fake'
            $global:zipFixture | Add-Member -NotePropertyName Package -NotePropertyValue @{ SelectionSources = @('AzureStorage') }
            $global:zipFixture | Add-Member -NotePropertyName Release -NotePropertyValue @{ Version = '25.01' }
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
            $global:zipRegistryVersion = '25.01'; $global:zipFileVersion = '25.01'
            $global:zipFileVersion = '24.09'
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
            $global:zipFileVersion = '25.01'
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 0
        } finally { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $old }
    }
    It 'preserves defaults for unmarked or disabled selection' {
        $old = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
        try {
            $global:zipFixture | Add-Member -NotePropertyName Package -NotePropertyValue @{}
            $global:zipFixture | Add-Member -NotePropertyName Release -NotePropertyValue @{ Version = '25.01' }
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'fake'
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 0
            $global:zipFixture.Package.SelectionSources = @('AzureStorage')
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $null
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 0
        } finally { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $old }
    }
    It 'rejects malformed or below-floor standalone selections before registry access' {
        $old = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
        try {
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'fake'
            $global:zipFixture | Add-Member -NotePropertyName Package -NotePropertyValue @{ SelectionSources = @('AzureStorage') }
            $global:zipFixture | Add-Member -NotePropertyName Release -NotePropertyValue @{ Version = '' }
            foreach ($version in @('23.01', 'oops')) {
                $global:zipFixture.Release.Version = $version
                & $script:validator -ManifestPath 'unused'
                $LASTEXITCODE | Should -Be 1
            }
            Should -Invoke Get-ImageFactoryInstalledApplication -Times 0 -Exactly
        } finally { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $old }
    }
}
