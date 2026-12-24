BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    # Fail-closed fallbacks in the isolated test process. Pester replaces these with mocks.
    function global:Connect-ImageFactoryAzure { [CmdletBinding()]param($AccountId) throw 'Unexpected Azure connection' }
    function global:Get-ImageFactoryArtifact { [CmdletBinding()]param($StorageAccountName,$ContainerName,$BlobName,$DestinationDirectory,$ExpectedSha256,$ExpectedPublisher,[switch]$Force) throw 'Unexpected Azure retrieval' }
    function global:Get-ImageFactoryS3Artifact { [CmdletBinding()]param($BucketName,$Key,$Region,$DestinationDirectory,$FileName,$ExpectedSha256) throw 'Unexpected S3 retrieval' }
    function global:Invoke-ImageFactoryMsiInstall { [CmdletBinding()]param($Path,$ArgumentList,$LogPath,$SuccessExitCodes,$RebootExitCodes) throw 'Unexpected MSI invocation' }
    function global:Invoke-ImageFactoryValidation { [CmdletBinding()]param($ValidationScriptPath,$Parameters) throw 'Unexpected validation invocation' }
    function global:Test-ImageFactoryComponentCompliance { [CmdletBinding()]param($ValidationScriptPath,$Parameters) throw 'Unexpected compliance invocation' }
    function global:Complete-ImageFactoryComponentCleanup { [CmdletBinding()]param($Component,[switch]$KeepInstallationFiles) throw 'Unexpected cleanup invocation' }
    function global:Assert-ImageFactorySignature { [CmdletBinding()]param($Path,$ExpectedPublisher) throw 'Unexpected signature check' }
    $script:realImporter = (Get-Command 'ImageFactory.Component\Import-ImageFactoryComponent').ScriptBlock
    $script:draft = Join-Path $PSScriptRoot '7Zip.Install.AzureSelection.Draft.ps1'
}
Describe 'Guarded 7-Zip provider draft (mocked)' {
    BeforeEach {
        $guard = "throw 'Unfinished Azure-only selection draft; do not run.'"
        $source = [IO.File]::ReadAllText($script:draft)
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $actual = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne 'pvJ5/GiT5KruOu7aSjlRsiQ9Xaca4ifTVNcb7ZuOWB0=') { throw 'Installer draft changed; review before testing' }
        $tokens = $null; $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
        $calls = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq [System.Management.Automation.Language.TokenKind]::Ampersand },$true))
        if ($errors.Count -ne 0 -or $calls.Count -ne 0) { throw 'Unexpected invocation in installer draft' }
        if ([regex]::Matches($source, [regex]::Escape($guard)).Count -ne 1) { throw 'Draft guard changed' }
        $script:installer = Join-Path $TestDrive 'installer.ps1'
        $importLine = 'Import-Module ImageFactory.Component -ErrorAction Stop'
        if ([regex]::Matches($source, [regex]::Escape($importLine)).Count -ne 1) { throw 'Draft import changed' }
        $source = $source.Replace($importLine, '# Import removed only in isolated TestDrive copy')
        [IO.File]::WriteAllText($script:installer, $source.Replace($guard, '# Guard removed only in TestDrive with mocks'))
        $global:ZipFixture = [pscustomobject]@{
            Component = @{ DisplayName = '7-Zip' }
            Release = @{ Version = '24.09' }
            Installation = @{ WorkingDirectory = (Join-Path $TestDrive 'work'); InstallArguments = '/quiet'; MsiLogPath = (Join-Path $TestDrive 'msi.log'); SuccessExitCodes = @(0); RebootExitCodes = @(3010) }
            Package = @{ SourceType = 'AzureStorage'; BucketName = 'test-bucket'; Key = 'releases/7zip.msi'; Region = 'us-east-1'; FileName = '7zip.msi'; Sha256 = ('a' * 64); ExpectedPublisher = 'Test Publisher'; Container = 'test'; BlobName = '7zip.msi' }
            Behaviour = @{ ValidateBeforeInstall = $false; ValidateAfterInstall = $true; FailOnMissingHash = $true; CleanupPackage = $true }
            ManifestDirectory = $TestDrive
            Scripts = @{ Validate = 'validate.ps1' }
        }
        $global:ZipStage = $null
        $global:ZipFailure = ''
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:ZipFixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Test-ImageFactoryComponentCompliance { $false }
        Mock Connect-ImageFactoryAzure {}
        Mock Get-ImageFactoryArtifact { [pscustomobject]@{ LocalPath = (Join-Path $TestDrive 'azure.msi') } }
        Mock Get-ImageFactoryS3Artifact {
            $global:ZipStage = $DestinationDirectory
            $file = Join-Path $DestinationDirectory $FileName
            Set-Content -LiteralPath $file -Value 'not an executable'
            if ($global:ZipFailure -eq 'download') { throw 'simulated download failure' }
            if ($global:ZipFailure -eq 'path') { return [pscustomobject]@{ LocalPath = (Join-Path $TestDrive 'other.msi') } }
            [pscustomobject]@{ LocalPath = $file }
        }
        Mock Assert-ImageFactorySignature { if ($global:ZipFailure -eq 'signature') { throw 'simulated signature failure' } }
        Mock Invoke-ImageFactoryMsiInstall { if ($global:ZipFailure -eq 'install') { throw 'simulated install failure' }; [pscustomobject]@{ RebootRequired = ($global:ZipFailure -eq 'reboot') } }
        Mock Invoke-ImageFactoryValidation {}
        Mock Complete-ImageFactoryComponentCleanup {}
    }
    AfterEach { Remove-Variable ZipFixture,ZipStage,ZipFailure -Scope Global -ErrorAction SilentlyContinue }
    BeforeAll { function global:Read-S3Object { throw 'Unexpected S3 network access' } }
    AfterAll { Remove-Item Function:\global:Read-S3Object -ErrorAction SilentlyContinue }
    
    It 'uses Azure when source is empty and keeps legacy cleanup' {
        $global:ZipFixture.Package.SourceType = ''
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Connect-ImageFactoryAzure -Times 1 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $StorageAccountName -eq 'test-storage' -and $ContainerName -eq 'test' -and $BlobName -eq '7zip.msi' -and $ExpectedPublisher -eq 'Test Publisher' }
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Complete-ImageFactoryComponentCleanup -Times 1 -Exactly
    }
    
    
    
    
    
    
    
    It 'rejects an empty storage account at binding' {
        { & $script:installer -ManifestPath 'unused' -StorageAccountName '' } | Should -Throw
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
    }
    It 'reports retrieval failure without invoking MSI' {
        Mock Get-ImageFactoryArtifact { throw 'simulated retrieval failure' }
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
    }
    It 'returns reboot status and runs the legacy cleanup' {
        $global:ZipFailure = 'reboot'
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
        $LASTEXITCODE | Should -Be 3010
        Should -Invoke Complete-ImageFactoryComponentCleanup -Times 1 -Exactly
    }

    Context 'Captured selection inputs' {
        BeforeEach {
            $script:oldSelection = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'test-only'
            $global:ZipFixture.Package.SelectionSources = @('AzureStorage')
            $global:ZipFixture.Behaviour.AllowSideBySide = $false
            $global:ZipFixture.Behaviour.ValidateBeforeInstall = $true
            $global:ZipFixture | Add-Member -NotePropertyName Validation -NotePropertyValue @{ MinimumVersion = '24.00'; ExecutableCandidates = @('fake-7z.exe'); RequireSignature = $true; ExpectedPublisher = 'Test Publisher' }
        }
        AfterEach { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $script:oldSelection }
        It 'rejects malformed or below-floor selection before any retrieval or installation' {
            foreach ($version in @('bad','23.99')) {
                $global:ZipFixture.Release.Version = $version
                & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
                $LASTEXITCODE | Should -Be 1
            }
            Should -Invoke Test-ImageFactoryComponentCompliance -Times 0 -Exactly
            Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
            Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
            Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
        }
        It 'uses captured selection and fresh validation snapshots for pre and post checks' {
            Mock Test-ImageFactoryComponentCompliance {
                $global:preVersion = $Parameters.ExpectedMinimumVersion
                $global:preFloor = $Parameters.ComponentSnapshot.Validation.MinimumVersion
                $Parameters.ComponentSnapshot.Validation.MinimumVersion = '1.0'
                $global:ZipFixture.Release.Version = '99.0'
                $global:ZipFixture.Validation.MinimumVersion = '99.0'
                $false
            }
            Mock Invoke-ImageFactoryValidation { $global:postParams = $Parameters }
            & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
            $LASTEXITCODE | Should -Be 0
            $global:preVersion | Should -Be '24.09'
            $global:preFloor | Should -Be '24.00'
            $global:postParams.ExpectedMinimumVersion | Should -Be '24.09'
            $global:postParams.ComponentSnapshot.Validation.MinimumVersion | Should -Be '24.00'
            $global:postParams.ComponentSnapshot.Validation.ExecutableCandidates[0] | Should -Be 'fake-7z.exe'
            Should -Invoke Test-ImageFactoryComponentCompliance -Times 1 -Exactly
            Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        }
        It 'composes the selected Azure tuple with the guarded validator' {
            $source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '7Zip.Validate.Selection.Draft.ps1'))
            $guard = "throw 'Unfinished draft; do not run.'"
            $import = 'Import-Module ImageFactory.Component -ErrorAction Stop'
            $pathCall = 'Test-Path -LiteralPath $_ -PathType Leaf'
            $itemCall = 'Get-Item'
            $execCall = '& $sevenZipExecutable 2>&1'
            $sha = [Security.Cryptography.SHA256]::Create()
            try { $actual = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
            if ($actual -ne '0sHcCzyrQ8apN4UTWjglxdYQHSvsRkv+N1iLy7gnzrY=') { throw 'Validator draft changed' }
            $tok = $null; $err = $null
            $ast = [Management.Automation.Language.Parser]::ParseInput($source,[ref]$tok,[ref]$err)
            $calls = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand },$true))
            if ($err.Count -ne 0 -or $calls.Count -ne 1 -or $calls[0].Extent.Text -ne $execCall) { throw 'Unexpected validator invocation' }
            foreach ($anchor in @($guard,$import,$pathCall,$itemCall,$execCall)) {
                if ([regex]::Matches($source,[regex]::Escape($anchor)).Count -ne 1) { throw "Unsafe validator anchor: $anchor" }
            }
            $source = $source.Replace($guard,'# test copy only').Replace($import,'# no module import')
            $source = $source.Replace($pathCall,'Test-ZipPath -LiteralPath $_ -PathType Leaf').Replace($itemCall,'Get-ZipItem').Replace($execCall,'Invoke-ZipTestCommand')
            $global:ZipValidator = Join-Path $TestDrive 'validator.ps1'
            [IO.File]::WriteAllText($global:ZipValidator,$source)
            function global:Get-ImageFactoryInstalledApplication { [CmdletBinding()] param($Name) throw 'Unexpected registry access' }
            function global:Test-ZipPath { [CmdletBinding()] param($LiteralPath,$PathType) throw 'Unexpected path access' }
            function global:Get-ZipItem { [CmdletBinding()] param($LiteralPath) throw 'Unexpected file access' }
            function global:Invoke-ZipTestCommand { throw 'Unexpected process invocation' }
            $manifestSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\..\..\..\components/windows/7-zip/component.psd1'))
            $packageAnchor = '(?m)(^[ \t]*Package[ \t]*=[ \t]*@\{)'
            if ([regex]::Matches($manifestSource,$packageAnchor).Count -ne 1 -or $manifestSource -match 'SelectionSources') { throw 'Unexpected manifest shape' }
            $marked = [regex]::Replace($manifestSource,$packageAnchor,('$1' + "`r`n        SelectionSources = @('AzureStorage')"))
            $manifestPath = Join-Path $TestDrive 'component.psd1'
            [IO.File]::WriteAllText($manifestPath,$marked)
            $selectionPath = Join-Path $TestDrive 'selection.psd1'
            $hash = 'c' * 64
            $data = "@{ '7-zip' = @{ SourceType='AzureStorage'; Version='25.01'; Sha256='$hash'; Container='fixtures'; BlobName='releases/7z.msi' } }"
            [IO.File]::WriteAllText($selectionPath,$data)
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $selectionPath
            $global:ZipSelected = & $script:realImporter -ManifestPath $manifestPath
            $global:ZipSelected.Installation.WorkingDirectory = Join-Path $TestDrive 'work'
            $global:ZipSelected.Scripts.Validate = 'validator.ps1'
            $global:ZipSelected.Behaviour.AllowSideBySide = $false
            $global:ZipSelected.Behaviour.ValidateBeforeInstall = $true
            $global:ZipSelected.Behaviour.ValidateAfterInstall = $true
            $global:ZipSelected.Validation.ExecutableCandidates = @('fake-7z.exe')
            $global:ZipSelected.Validation.RequireSignature = $false
            $global:compVersion = '24.09'
            Mock Import-ImageFactoryComponent { $global:ZipSelected }
            Mock Get-ImageFactoryInstalledApplication { [pscustomobject]@{ DisplayName = '7-Zip'; DisplayVersion = $global:compVersion } }
            Mock Test-ZipPath { $true }
            Mock Get-ZipItem { [pscustomobject]@{ VersionInfo = [pscustomobject]@{ FileVersion = $global:compVersion } } }
            Mock Invoke-ZipTestCommand { $global:LASTEXITCODE = 0; '7-Zip' }
            Mock Invoke-ImageFactoryMsiInstall { $global:compVersion = '25.01'; [pscustomobject]@{ RebootRequired = $false } }
            Mock Test-ImageFactoryComponentCompliance {
                if ($ValidationScriptPath -ne $global:ZipValidator) { throw 'Unexpected validator path' }
                $global:preTarget = $Parameters.ExpectedMinimumVersion
                & $global:ZipValidator @Parameters
                $global:preCode = $LASTEXITCODE
                return ($LASTEXITCODE -eq 0)
            }
            Mock Invoke-ImageFactoryValidation {
                if ($ValidationScriptPath -ne $global:ZipValidator) { throw 'Unexpected validator path' }
                $global:postTarget = $Parameters.ExpectedMinimumVersion
                & $global:ZipValidator @Parameters
                $global:postCode = $LASTEXITCODE
                if ($LASTEXITCODE -ne 0) { throw 'Post-validation failed' }
            }
            & $script:installer -ManifestPath $manifestPath -StorageAccountName 'test-storage'
            $LASTEXITCODE | Should -Be 0
            $global:preCode | Should -Be 1
            $global:postCode | Should -Be 0
            $global:preTarget | Should -Be '25.01'
            $global:postTarget | Should -Be '25.01'
            Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $ContainerName -eq 'fixtures' -and $BlobName -eq 'releases/7z.msi' -and $ExpectedSha256 -eq ('c' * 64) -and $ExpectedPublisher -eq 'Igor Pavlov' }
            Should -Invoke Get-ImageFactoryInstalledApplication -Times 2 -Exactly
            Should -Invoke Test-ZipPath -Times 1 -Exactly
            Should -Invoke Invoke-ImageFactoryMsiInstall -Times 1 -Exactly
            Should -Invoke Test-ImageFactoryComponentCompliance -Times 1 -Exactly
            Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        }
        It 'uses an Azure tuple imported from an opted-in 7-Zip manifest' {
            $manifestSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\..\..\..\components\windows\7-zip\component.psd1'))
            $packageAnchor = '(?m)^([ \t]*Package[ \t]*=[ \t]*@\{)'
            if ([regex]::Matches($manifestSource,$packageAnchor).Count -ne 1 -or $manifestSource -match 'SelectionSources') { throw 'Unexpected manifest shape' }
            $marked = [regex]::Replace($manifestSource,$packageAnchor,('$1' + "`r`n        SelectionSources = @('AzureStorage')"))
            $manifestPath = Join-Path $TestDrive 'component.psd1'
            [IO.File]::WriteAllText($manifestPath,$marked)
            $selectionPath = Join-Path $TestDrive 'selection.psd1'
            $hash = 'c' * 64
            $data = "@{ '7-zip' = @{ SourceType='AzureStorage'; Version='25.01'; Sha256='$hash'; Container='fixtures'; BlobName='releases/7z.msi' } }"
            [IO.File]::WriteAllText($selectionPath,$data)
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $selectionPath
            try {
                $global:ZipSelected = & $script:realImporter -ManifestPath $manifestPath
                $global:ZipSelected.Installation.WorkingDirectory = Join-Path $TestDrive 'work'
                $global:ZipSelected.Behaviour.AllowSideBySide = $false
                $global:ZipSelected.Behaviour.ValidateBeforeInstall = $true
                $global:ZipSelected.Behaviour.ValidateAfterInstall = $true
                Mock Import-ImageFactoryComponent { $global:ZipSelected }
                Mock Test-ImageFactoryComponentCompliance { $global:preParams = $Parameters; $false }
                Mock Invoke-ImageFactoryValidation { $global:postParams = $Parameters }
                & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
                $LASTEXITCODE | Should -Be 0
                Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $ContainerName -eq 'fixtures' -and $BlobName -eq 'releases/7z.msi' -and $ExpectedSha256 -eq ('c' * 64) -and $ExpectedPublisher -eq 'Igor Pavlov' }
                $global:preParams.ExpectedMinimumVersion | Should -Be '25.01'
                $global:postParams.ExpectedMinimumVersion | Should -Be '25.01'
                $global:postParams.ComponentSnapshot.Validation.MinimumVersion | Should -Be '24.09'
                Should -Invoke Test-ImageFactoryComponentCompliance -Times 1 -Exactly
                Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
            } finally {
                Remove-Variable ZipSelected,preParams,postParams -Scope Global -ErrorAction SilentlyContinue
            }
        }

        It 'preserves manifest-only validation when selection is disabled' {
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $null
            Mock Test-ImageFactoryComponentCompliance { $global:preParams = $Parameters; $false }
            Mock Invoke-ImageFactoryValidation { $global:postParams = $Parameters }
            & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
            $LASTEXITCODE | Should -Be 0
            $global:preParams.ContainsKey('ComponentSnapshot') | Should -BeFalse
            $global:postParams.ContainsKey('ExpectedMinimumVersion') | Should -BeFalse
        }
    }
}