throw 'WIP PuTTY installer tests: review before running.'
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
    $script:sourcePath = Join-Path $PSScriptRoot 'Putty.install.AzureSelection.Draft.ps1'
}
Describe 'PuTTY installer selected version (isolated draft)' {
    BeforeEach {
        $script:oldSelection = [Environment]::GetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION','Process')
        $source = [IO.File]::ReadAllText($script:sourcePath)
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $actual = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne 'CDZNK7fr2OvMioTDVfZ0IyuY0okSKcCiYzzn9Rv21+c=') { throw 'Installer changed; review before testing' }
        $tok=$null; $err=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
        $imports=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module'},$true))
        $calls=@($ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand},$true))
        if ($err.Count -ne 0 -or $imports.Count -ne 1 -or $calls.Count -ne 0) { throw 'Unexpected invocation in installer' }
        $import=$imports[0].Extent.Text; $guard="throw 'Guarded PuTTY draft: do not run.'"
        $shortcutPattern='(?s)    \$shell = \$null\r?\n    \$shortcut = \$null\r?\n.*?(?=    if \(\$component\.Behaviour\.ValidateAfterInstall\))'
        foreach ($anchor in @($import,$guard)) { if ([regex]::Matches($source,[regex]::Escape($anchor)).Count -ne 1) { throw 'Bad anchor' } }
        if ([regex]::Matches($source,$shortcutPattern).Count -ne 1 -or [regex]::Matches($source,'\bTest-Path\b').Count -ne 1) { throw 'Bad shortcut/path anchor' }
        $copy=$source.Replace($import,'# import removed').Replace($guard,'# guard removed').Replace('Test-Path','Test-PuttyInstallPath')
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
}