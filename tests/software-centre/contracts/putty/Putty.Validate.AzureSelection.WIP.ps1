throw 'Guarded PuTTY test draft: do not run.'
BeforeAll {
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Common/ConvertTo-ImageFactoryVersion.ps1')
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Validation/Assert-ImageFactoryMinimumVersion.ps1')
    function global:Import-ImageFactoryComponent { [CmdletBinding()] param($ManifestPath) throw 'Unexpected import' }
    function global:Get-ImageFactoryInstalledApplication { [CmdletBinding()] param($Name) throw 'Unexpected registry access' }
    function global:Write-ImageFactoryLog { [CmdletBinding()] param($Level,$Message) throw 'Unexpected log' }
    function global:Assert-ImageFactorySignature { [CmdletBinding()] param($Path,$ExpectedPublisher) throw 'Unexpected signature access' }
    function global:Test-PuttyPath { [CmdletBinding()] param($LiteralPath,$PathType) throw 'Unexpected path access' }
    function global:Get-PuttyItem { [CmdletBinding()] param($LiteralPath) throw 'Unexpected file access' }
    function global:New-PuttyObject { [CmdletBinding()] param($ComObject) throw 'Unexpected COM access' }
    $script:sourcePath=Join-Path $PSScriptRoot 'Putty.validate.AzureSelection.Draft.ps1'
}
Describe 'PuTTY validator selection (isolated draft)' {
    BeforeEach {
        $source=[IO.File]::ReadAllText($script:sourcePath)
        $sha=[Security.Cryptography.SHA256]::Create()
        try { $actual=[Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne 'YS5sbcoqT3z/IlVGBDZLymcV2lsscf30UOuORY2VdD8=') { throw 'Validator changed; review before testing' }
        $tok=$null; $err=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
        $imports=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module'},$true))
        $calls=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand},$true))
        if ($err.Count -ne 0 -or $imports.Count -ne 1 -or $calls.Count -ne 0) { throw 'Unexpected invocation in validator' }
        $import=$imports[0].Extent.Text; $guard="throw 'Guarded PuTTY draft: do not run.'"
        foreach ($anchor in @($import,$guard)) { if ([regex]::Matches($source,[regex]::Escape($anchor)).Count -ne 1) { throw 'Bad anchor' } }
        foreach ($pair in @(@('Test-Path',2),@('Get-Item',1),@('New-Object',1))) { if ([regex]::Matches($source,"\b$($pair[0])\b").Count -ne $pair[1]) { throw 'Bad command count' } }
        $source=$source.Replace($import,'# import removed').Replace($guard,'# guard removed').Replace('Test-Path','Test-PuttyPath').Replace('Get-Item','Get-PuttyItem').Replace('New-Object','New-PuttyObject')
        $script:validator=Join-Path $TestDrive 'putty-validator.ps1'
        [IO.File]::WriteAllText($script:validator,$source)
        $global:puttyFixture=[pscustomobject]@{ Validation=@{ MinimumVersion='0.83'; ExpectedProductName='PuTTY'; ExpectedExecutable='putty.exe'; RequireSignature=$false; ExpectedPublisher='fake'; RequireShortcut=$false }; Installation=@{ InstallDirectory='C:\fake'; ShortcutPath='C:\fake.lnk' }; Package=@{}; Release=@{ Version='0.84' } }
        $global:puttyRegistryVersion='0.83'
        Mock Import-ImageFactoryComponent { $global:puttyFixture }
        Mock Get-ImageFactoryInstalledApplication { [pscustomobject]@{ DisplayName='PuTTY'; DisplayVersion=$global:puttyRegistryVersion } }
        Mock Write-ImageFactoryLog {}
        Mock Test-PuttyPath { $true }
        Mock Get-PuttyItem { [pscustomobject]@{ Length=1 } }
    }
    It 'preserves the manifest minimum by default' {
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Import-ImageFactoryComponent -Times 1 -Exactly
    }
    It 'uses a snapshot and treats trailing zeroes as equal' {
        & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion '0.83.0'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Import-ImageFactoryComponent -Times 0 -Exactly
    }
    It 'rejects lower or malformed selected versions before registry access' {
        foreach ($v in @('0.82','','1','0.83-rc','0.83.0.0.0')) {
            & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion $v
            $LASTEXITCODE | Should -Be 1
        }
        Should -Invoke Get-ImageFactoryInstalledApplication -Times 0 -Exactly
    }
    It 'checks the registry against the selected minimum' {
        & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion '0.84'
        $LASTEXITCODE | Should -Be 1
        $global:puttyRegistryVersion='0.84.0.0'
        & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion '0.84'
        $LASTEXITCODE | Should -Be 0
    }
    It 'rejects a null snapshot without importing' {
        & $script:validator -ComponentSnapshot $null
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Import-ImageFactoryComponent -Times 0 -Exactly
    }
    It 'uses the selected release when standalone and opted in' {
        $oldSelection=$env:IMAGE_FACTORY_ARTIFACT_SELECTION
        try {
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION='fixture'
            $global:puttyFixture.Package.SelectionSources=@('Azure')
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
            $global:puttyRegistryVersion='0.84'
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 0
        } finally { $env:IMAGE_FACTORY_ARTIFACT_SELECTION=$oldSelection }
    }
    It 'retains path and signature checks' {
        $global:puttyFixture.Validation.RequireSignature=$true
        Mock Assert-ImageFactorySignature {}
        & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion '0.83'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Assert-ImageFactorySignature -Times 1 -Exactly
        Mock Test-PuttyPath { $false }
        & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion '0.83'
        $LASTEXITCODE | Should -Be 1
    }
    It 'fails closed if shortcut COM is reached in the test projection' {
        $global:puttyFixture.Validation.RequireShortcut=$true
        & $script:validator -ComponentSnapshot $global:puttyFixture -ExpectedMinimumVersion '0.83'
        $LASTEXITCODE | Should -Be 1
    }
}