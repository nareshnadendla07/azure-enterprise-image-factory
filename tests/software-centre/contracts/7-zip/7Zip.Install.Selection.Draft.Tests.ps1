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
    $script:draft = Join-Path $PSScriptRoot '7Zip.Install.Selection.Draft.ps1'
}
Describe 'Guarded 7-Zip provider draft (mocked)' {
    BeforeEach {
        $guard = "throw 'Unfinished draft; do not run.'"
        $source = [IO.File]::ReadAllText($script:draft)
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $actual = [Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))) } finally { $sha.Dispose() }
        if ($actual -ne 'zVqrCSz5no541QaWjP46ZPhDxqMcZTuIcCZUBD02ozc=') { throw 'Installer draft changed; review before testing' }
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
            Package = @{ SourceType = 'S3'; BucketName = 'test-bucket'; Key = 'releases/7zip.msi'; Region = 'us-east-1'; FileName = '7zip.msi'; Sha256 = ('a' * 64); ExpectedPublisher = 'Test Publisher'; Container = 'test'; BlobName = '7zip.msi' }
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
    It 'uses S3 inputs, verifies publisher and removes the owned stage' {
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Get-ImageFactoryS3Artifact -Times 1 -Exactly -ParameterFilter { $BucketName -eq 'test-bucket' -and $Key -eq 'releases/7zip.msi' -and $Region -eq 'us-east-1' -and $FileName -eq '7zip.msi' -and $ExpectedSha256 -eq ('a' * 64) }
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
        Should -Invoke Assert-ImageFactorySignature -Times 1 -Exactly -ParameterFilter { $ExpectedPublisher -eq 'Test Publisher' }
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 1 -Exactly
        Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        $global:ZipStage | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $global:ZipStage | Should -BeFalse
    }
    It 'uses Azure when source is empty and keeps legacy cleanup' {
        $global:ZipFixture.Package.SourceType = ''
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'test-storage'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Connect-ImageFactoryAzure -Times 1 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $StorageAccountName -eq 'test-storage' -and $ContainerName -eq 'test' -and $BlobName -eq '7zip.msi' -and $ExpectedPublisher -eq 'Test Publisher' }
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Complete-ImageFactoryComponentCleanup -Times 1 -Exactly
    }
    It 'requires a storage account for Azure' {
        $global:ZipFixture.Package.SourceType = 'AzureStorage'
        & $script:installer -ManifestPath 'unused' -StorageAccountName ''
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
    }
    It 'rejects invalid source and S3 settings before retrieval' {
        foreach ($case in @('source','name','hash','publisher','bucket')) {
            $global:ZipFixture.Package.SourceType = 'S3'; $global:ZipFixture.Package.FileName = '7zip.msi'; $global:ZipFixture.Package.Sha256 = ('a' * 64); $global:ZipFixture.Package.ExpectedPublisher = 'Test Publisher'; $global:ZipFixture.Package.BucketName = 'test-bucket'
            switch ($case) {
                'source' { $global:ZipFixture.Package.SourceType = 'Other' }
                'name' { $global:ZipFixture.Package.FileName = '../escape.msi' }
                'hash' { $global:ZipFixture.Package.Sha256 = 'bad' }
                'publisher' { $global:ZipFixture.Package.ExpectedPublisher = '' }
                'bucket' { $global:ZipFixture.Package.BucketName = '' }
            }
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
        }
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
    }
    It 'cleans unverified files even with retention requested' {
        foreach ($failure in @('download','path','signature')) {
            $global:ZipFailure = $failure; $global:ZipStage = $null
            & $script:installer -ManifestPath 'unused' -KeepInstallationFiles
            $LASTEXITCODE | Should -Be 1
            $global:ZipStage | Should -Not -BeNullOrEmpty
            Test-Path -LiteralPath $global:ZipStage | Should -BeFalse
        }
        Should -Invoke Invoke-ImageFactoryMsiInstall -Times 0 -Exactly
    }
    It 'retains verified files when requested' {
        & $script:installer -ManifestPath 'unused' -KeepInstallationFiles
        $LASTEXITCODE | Should -Be 0
        Test-Path -LiteralPath (Join-Path $global:ZipStage '7zip.msi') | Should -BeTrue
        Should -Invoke Complete-ImageFactoryComponentCleanup -Times 0 -Exactly
    }
    It 'cleans after install failure and reports failure' {
        $global:ZipFailure = 'install'
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath $global:ZipStage | Should -BeFalse
    }
    It 'returns reboot status and cleans the stage' {
        $global:ZipFailure = 'reboot'
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 3010
        Test-Path -LiteralPath $global:ZipStage | Should -BeFalse
    }
    It 'reports cleanup failure rather than success' {
        Mock Remove-Item { throw 'locked test file' }
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath (Join-Path $global:ZipStage '7zip.msi') | Should -BeTrue
        Should -Invoke Remove-Item -Times 1 -Exactly
    }
    Context 'Captured selection inputs' {
        BeforeEach {
            $script:oldSelection = $env:IMAGE_FACTORY_ARTIFACT_SELECTION
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = 'test-only'
            $global:ZipFixture.Package.SelectionSources = @('S3','AzureStorage')
            $global:ZipFixture.Behaviour.AllowSideBySide = $false
            $global:ZipFixture.Behaviour.ValidateBeforeInstall = $true
            $global:ZipFixture | Add-Member -NotePropertyName Validation -NotePropertyValue @{ MinimumVersion = '24.00'; ExecutableCandidates = @('fake-7z.exe'); RequireSignature = $true; ExpectedPublisher = 'Test Publisher' }
        }
        AfterEach { $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $script:oldSelection }
        It 'rejects malformed or below-floor selection before any retrieval or installation' {
            foreach ($version in @('bad','23.99')) {
                $global:ZipFixture.Release.Version = $version
                & $script:installer -ManifestPath 'unused'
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
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 0
            $global:preVersion | Should -Be '24.09'
            $global:preFloor | Should -Be '24.00'
            $global:postParams.ExpectedMinimumVersion | Should -Be '24.09'
            $global:postParams.ComponentSnapshot.Validation.MinimumVersion | Should -Be '24.00'
            $global:postParams.ComponentSnapshot.Validation.ExecutableCandidates[0] | Should -Be 'fake-7z.exe'
            Should -Invoke Test-ImageFactoryComponentCompliance -Times 1 -Exactly
            Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        }
        It 'preserves manifest-only validation when selection is disabled' {
            $env:IMAGE_FACTORY_ARTIFACT_SELECTION = $null
            Mock Test-ImageFactoryComponentCompliance { $global:preParams = $Parameters; $false }
            Mock Invoke-ImageFactoryValidation { $global:postParams = $Parameters }
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 0
            $global:preParams.ContainsKey('ComponentSnapshot') | Should -BeFalse
            $global:postParams.ContainsKey('ExpectedMinimumVersion') | Should -BeFalse
        }
    }
}