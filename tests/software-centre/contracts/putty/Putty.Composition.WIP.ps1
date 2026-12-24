throw 'WIP: review before running'
BeforeAll {
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Common/ConvertTo-ImageFactoryVersion.ps1')
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Validation/Assert-ImageFactoryMinimumVersion.ps1')
    function global:Import-ImageFactoryComponent { [CmdletBinding()] param($ManifestPath) throw 'Unexpected import' }
    function global:Assert-ImageFactoryAdministrator { [CmdletBinding()] param() throw 'Unexpected admin check' }
    function global:Write-ImageFactoryLog { [CmdletBinding()] param($Level,$Message) throw 'Unexpected log' }
    function global:Test-ImageFactoryComponentCompliance { [CmdletBinding()] param($ValidationScriptPath,$Parameters) throw 'Unexpected compliance check' }
    function global:Connect-ImageFactoryAzure { [CmdletBinding()] param($AccountId) throw 'Unexpected Azure connection' }
    function global:Get-ImageFactoryArtifact { [CmdletBinding()] param($StorageAccountName,$ContainerName,$BlobName,$DestinationDirectory,$ExpectedSha256,$ExpectedPublisher,[switch]$Force) throw 'Unexpected Azure retrieval' }
    function global:Invoke-ImageFactoryMsiInstall { [CmdletBinding()] param($Path,$ArgumentList,$LogPath,$SuccessExitCodes,$RebootExitCodes) throw 'Unexpected MSI invocation' }
    function global:Invoke-ImageFactoryValidation { [CmdletBinding()] param($ValidationScriptPath,$Parameters) throw 'Unexpected validation' }
    function global:Complete-ImageFactoryComponentCleanup { [CmdletBinding()] param($Component,[switch]$KeepInstallationFiles) throw 'Unexpected cleanup' }
    function global:Test-PuttyInstallPath { [CmdletBinding()] param($LiteralPath,$PathType) throw 'Unexpected path access' }
    $script:sourcePath = Join-Path $PSScriptRoot '..\..\..\..\components/windows/putty/install.ps1'
}
Describe 'PuTTY installer selected version (isolated production)' {
    BeforeEach {
        $script:oldSelection = [Environment]::GetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION','Process')
        $source = [IO.File]::ReadAllText($script:sourcePath)
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $actual = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne 'vO5gp3geQbLR/UEsvPjuhK1FVCpUoTEV09i1k90CBdE=') { throw 'Installer changed; review before testing' }
        $tok=$null; $err=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
        $imports=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module'},$true))
        $calls=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand},$true))
        if ($err.Count -ne 0 -or $imports.Count -ne 1 -or $calls.Count -ne 0) { throw 'Unexpected invocation in installer' }
        $import=$imports[0].Extent.Text
        $shortcutPattern='(?s)    \$shell = \$null\r?\n    \$shortcut = \$null\r?\n.*?(?=    if \(\$component\.Behaviour\.ValidateAfterInstall\))'
        foreach ($anchor in @($import)) { if ([regex]::Matches($source,[regex]::Escape($anchor)).Count -ne 1) { throw 'Bad anchor' } }
        if ([regex]::Matches($source,$shortcutPattern).Count -ne 1 -or [regex]::Matches($source,'\bTest-Path\b').Count -ne 1) { throw 'Bad shortcut/path anchor' }
        $copy=$source.Replace($import,'# import removed').Replace('Test-Path','Test-PuttyInstallPath')
        $copy=([regex]::new($shortcutPattern)).Replace($copy,'    $global:PuttyShortcutCalls++' + "`n",1)
        if ($copy -match 'New-Object|WScript\.Shell|ReleaseComObject') { throw 'COM remains in projection' }
        $copyTok=$null; $copyErr=$null; [void][Management.Automation.Language.Parser]::ParseInput($copy,[ref]$copyTok,[ref]$copyErr)
        if ($copyErr.Count) { throw 'Projection does not parse' }
        $script:installer=Join-Path $TestDrive 'putty-installer.ps1'
        [IO.File]::WriteAllText($script:installer,$copy)
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $null
        $global:PuttyFixture = [pscustomobject]@{
            Release = @{ Version='0.84' }
            Package = @{ SelectionSources=@('AzureStorage'); Container='fixtures'; BlobName='releases/putty.msi'; Sha256=('a'*64); ExpectedPublisher='fake' }
            Installation = @{ WorkingDirectory=(Join-Path $TestDrive 'work'); InstallDirectory=(Join-Path $TestDrive 'install'); ShortcutPath=(Join-Path $TestDrive 'putty.lnk'); InstallArguments='/quiet'; MsiLogPath=(Join-Path $TestDrive 'msi.log'); SuccessExitCodes=@(0); RebootExitCodes=@(3010) }
            Validation = @{ MinimumVersion='0.83'; ExpectedProductName='PuTTY'; ExpectedExecutable='putty.exe'; RequireSignature=$false; ExpectedPublisher='fake'; RequireShortcut=$true }
            Behaviour = @{ ValidateBeforeInstall=$true; ValidateAfterInstall=$true; FailOnMissingHash=$true; CleanupPackage=$false }
            ManifestDirectory=$TestDrive; Scripts=@{ Validate='validate.ps1' }
        }
        $global:PuttyPre=$null; $global:PuttyPost=$null; $global:PuttyShortcutCalls=0; $global:PuttyFailure=''
        Mock Import-ImageFactoryComponent { $global:PuttyFixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Test-ImageFactoryComponentCompliance {
            $global:PuttyPre=$Parameters
            if ($Parameters.ContainsKey('ComponentSnapshot')) { $Parameters.ComponentSnapshot.Validation.MinimumVersion='9.0' }
            $false
        }
        Mock Connect-ImageFactoryAzure {}
        Mock Get-ImageFactoryArtifact {
            if ($global:PuttyFailure -eq 'download') { throw 'Simulated download failure' }
            [pscustomobject]@{ LocalPath=(Join-Path $TestDrive 'fake.msi') }
        }
        Mock Invoke-ImageFactoryMsiInstall { [pscustomobject]@{ RebootRequired=$false } }
        Mock Test-PuttyInstallPath { $true }
        Mock Invoke-ImageFactoryValidation { $global:PuttyPost=$Parameters }
        Mock Complete-ImageFactoryComponentCleanup {}
    }
    AfterEach {
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION',$script:oldSelection,'Process')
        Remove-Variable PuttyFixture,PuttyPre,PuttyPost,PuttyShortcutCalls,PuttyFailure -Scope Global -ErrorAction SilentlyContinue
    }
    It 'preserves ManifestPath-only validation by default' {
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'fake'
        $LASTEXITCODE | Should -Be 0
        $global:PuttyPre.ManifestPath | Should -Be 'unused'
        $global:PuttyPre.ContainsKey('ComponentSnapshot') | Should -BeFalse
        $global:PuttyPost.ContainsKey('ComponentSnapshot') | Should -BeFalse
        $global:PuttyShortcutCalls | Should -Be 1
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 1 -Exactly
    }
    It 'passes a selected floor and fresh snapshots to both validations' {
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION='synthetic'
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'fake'
        $LASTEXITCODE | Should -Be 0
        $global:PuttyPre.ExpectedMinimumVersion | Should -Be '0.84'
        $global:PuttyPost.ExpectedMinimumVersion | Should -Be '0.84'
        $global:PuttyPre.ComponentSnapshot.Validation.MinimumVersion | Should -Be '9.0'
        $global:PuttyPost.ComponentSnapshot.Validation.MinimumVersion | Should -Be '0.83'
        $global:PuttyPost.ComponentSnapshot.Validation.ExpectedExecutable | Should -Be 'putty.exe'
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $ContainerName -eq 'fixtures' -and $BlobName -eq 'releases/putty.msi' -and $ExpectedSha256 -eq ('a'*64) -and $ExpectedPublisher -eq 'fake' }
    }
    It 'rejects malformed or below-floor selection before compliance' {
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION='synthetic'
        foreach ($version in @('1','0.82')) {
            $global:PuttyFixture.Release.Version=$version
            & $script:installer -ManifestPath 'unused' -StorageAccountName 'fake'
            $LASTEXITCODE | Should -Be 1
        }
        Should -Invoke Test-ImageFactoryComponentCompliance -Times 0 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
    }
    It 'skips retrieval when already compliant' {
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION='synthetic'
        Mock Test-ImageFactoryComponentCompliance { $true }
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'fake'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Test-ImageFactoryComponentCompliance -Times 1 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
    }
    It 'stops before MSI if retrieval fails' {
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION='synthetic'; $global:PuttyFailure='download'
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'fake'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
        $global:PuttyShortcutCalls | Should -Be 0
    }
    It 'composes selected Azure data with installer and validator' {
        $source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\..\..\..\components/windows/putty/validate.ps1'))
        $sha=[Security.Cryptography.SHA256]::Create()
        try { $actual=[Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne '21hsOdQiEMsZvDXoIcFsBjrizyxKXxXkLAERWfecu7s=') { throw 'Validator changed; review before testing' }
        $tok=$null; $err=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
        $imports=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module'},$true))
        $calls=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand},$true))
        if ($err.Count -ne 0 -or $imports.Count -ne 1 -or $calls.Count -ne 0) { throw 'Unexpected validator invocation' }
        $import=$imports[0].Extent.Text
        if ([regex]::Matches($source,[regex]::Escape($import)).Count -ne 1) { throw 'Bad import anchor' }
        foreach ($pair in @(@('Test-Path',2),@('Get-Item',1),@('New-Object',1))) { if ([regex]::Matches($source,"\b$($pair[0])\b").Count -ne $pair[1]) { throw 'Bad validator command count' } }
        $source=$source.Replace($import,'# module import removed').Replace('Test-Path','Test-PuttyPath').Replace('Get-Item','Get-PuttyItem').Replace('New-Object','New-PuttyObject')
        $tok=$null; $err=$null; [void][Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
        if ($err.Count -ne 0) { throw 'Validator projection does not parse' }
        $global:PuttyValidator=Join-Path $TestDrive 'putty-validator.ps1'
        [IO.File]::WriteAllText($global:PuttyValidator,$source)
        function global:Get-ImageFactoryInstalledApplication { [CmdletBinding()] param($Name) throw 'Unexpected registry access' }
        function global:Test-PuttyPath { [CmdletBinding()] param($LiteralPath,$PathType) throw 'Unexpected path access' }
        function global:Get-PuttyItem { [CmdletBinding()] param($LiteralPath) throw 'Unexpected file access' }
        function global:New-PuttyObject { [CmdletBinding()] param($ComObject) throw 'Unexpected COM access' }
        function global:Assert-ImageFactorySignature { [CmdletBinding()] param($Path,$ExpectedPublisher) throw 'Unexpected signature access' }
        Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/ImageFactory.Component.psd1') -Prefix Real -Force
        $manifestPath=Join-Path $TestDrive 'component.psd1'
        $manifest=[IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\..\..\..\components/windows/putty/component.psd1'))
        if ($manifest -notmatch 'SelectionSources') { throw 'PuTTY manifest is not opted in' }
        [IO.File]::WriteAllText($manifestPath,$manifest)
        $selectionPath=Join-Path $TestDrive 'selection.psd1'
        $hash='c' * 64
        $data="@{ putty = @{ SourceType='AzureStorage'; Version='0.85'; Sha256='$hash'; Container='fixtures'; BlobName='releases/putty.msi' } }"
        [IO.File]::WriteAllText($selectionPath,$data)
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION=$selectionPath
        $global:PuttySelected=Import-RealImageFactoryComponent -ManifestPath $manifestPath
        $global:PuttySelected.Installation.WorkingDirectory=Join-Path $TestDrive 'work'
        $global:PuttySelected.Installation.InstallDirectory=Join-Path $TestDrive 'install'
        $global:PuttySelected.Installation.ShortcutPath=Join-Path $TestDrive 'putty.lnk'
        $global:PuttySelected.Installation.MsiLogPath=Join-Path $TestDrive 'msi.log'
        $global:PuttySelected.Scripts.Validate='putty-validator.ps1'
        $global:PuttySelected.Behaviour.ValidateBeforeInstall=$true
        $global:PuttySelected.Behaviour.ValidateAfterInstall=$true
        $global:PuttySelected.Behaviour.CleanupPackage=$false
        $global:PuttySelected.Validation.RequireSignature=$false
        $global:PuttySelected.Validation.RequireShortcut=$false
        $global:PuttyExpectedPublisher=$global:PuttySelected.Package.ExpectedPublisher
        $global:PuttyRegistryVersion='0.84'
        Mock Import-ImageFactoryComponent { $global:PuttySelected }
        Mock Get-ImageFactoryInstalledApplication { [pscustomobject]@{ DisplayName='PuTTY'; DisplayVersion=$global:PuttyRegistryVersion } }
        Mock Test-PuttyPath { $true }
        Mock Get-PuttyItem { [pscustomobject]@{ Length=1 } }
        Mock Invoke-ImageFactoryMsiInstall { $global:PuttyRegistryVersion='0.85'; [pscustomobject]@{ RebootRequired=$false } }
        Mock Test-ImageFactoryComponentCompliance {
            if ($ValidationScriptPath -ne $global:PuttyValidator) { throw 'Unexpected validator path' }
            $global:PuttyComposePreTarget=$Parameters.ExpectedMinimumVersion
            & $global:PuttyValidator @Parameters
            $global:PuttyComposePreCode=$LASTEXITCODE
            return ($LASTEXITCODE -eq 0)
        }
        Mock Invoke-ImageFactoryValidation {
            if ($ValidationScriptPath -ne $global:PuttyValidator) { throw 'Unexpected validator path' }
            $global:PuttyComposePostTarget=$Parameters.ExpectedMinimumVersion
            & $global:PuttyValidator @Parameters
            $global:PuttyComposePostCode=$LASTEXITCODE
            if ($LASTEXITCODE -ne 0) { throw 'Post-validation failed' }
        }
        & $script:installer -ManifestPath $manifestPath -StorageAccountName 'fake'
        $LASTEXITCODE | Should -Be 0
        $global:PuttyComposePreCode | Should -Be 1
        $global:PuttyComposePostCode | Should -Be 0
        $global:PuttyComposePreTarget | Should -Be '0.85'
        $global:PuttyComposePostTarget | Should -Be '0.85'
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $ContainerName -eq 'fixtures' -and $BlobName -eq 'releases/putty.msi' -and $ExpectedSha256 -eq ('c' * 64) -and $ExpectedPublisher -eq $global:PuttyExpectedPublisher }
        Should -Invoke Get-ImageFactoryInstalledApplication -Times 2 -Exactly
        Should -Invoke Test-PuttyPath -Times 1 -Exactly
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 1 -Exactly
        Should -Invoke Test-ImageFactoryComponentCompliance -Times 1 -Exactly
        Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
    }
}
