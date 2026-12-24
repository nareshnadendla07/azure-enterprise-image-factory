BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:installer = Join-Path $PSScriptRoot '..\..\..\..\components\windows\git\install.ps1'
}
Describe 'Git install S3' {
    BeforeEach {
        $global:GitS3Fixture = [pscustomobject]@{
            Release = @{ Version = '2.49.0.windows.1' }
            Installation = @{ InstallDirectory = (Join-Path $TestDrive 'git'); WorkingDirectory = (Join-Path $TestDrive 'work') }
            Package = @{ SourceType = 'S3'; BucketName = 'test-bucket'; Key = 'releases/git.exe'; Region = 'us-east-1'; FileName = 'git.exe'; Sha256 = ('a' * 64) }
            Behaviour = @{ CleanupPackage = $true }
            ManifestDirectory = $TestDrive
            Scripts = @{ Validate = 'validate.ps1' }
        }
        $global:GitS3Stage = $null
        $global:GitS3Failure = $false
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:GitS3Fixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Connect-ImageFactoryAzure { throw 'Unexpected Azure connection' }
        Mock Get-ImageFactoryArtifact { throw 'Unexpected Azure retrieval' }
        Mock Get-ImageFactoryS3Artifact {
            $global:GitS3Stage = $DestinationDirectory
            $file = Join-Path $DestinationDirectory $FileName
            Set-Content -LiteralPath $file -Value 'not an executable'
            if ($global:GitS3Failure) { throw 'simulated S3 failure' }
            [pscustomobject]@{ LocalPath = $file }
        }
        Mock Invoke-ImageFactoryProcess {}
        Mock Invoke-ImageFactoryValidation {}
    }
    AfterEach { Remove-Variable GitS3Fixture,GitS3Stage,GitS3Failure -Scope Global -ErrorAction SilentlyContinue }
    BeforeAll { function global:Read-S3Object { throw 'Unexpected unmocked S3 access' } }
    AfterAll { Remove-Item Function:\global:Read-S3Object -ErrorAction SilentlyContinue }
    It 'passes S3 parameters and never uses Azure' {
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Get-ImageFactoryS3Artifact -Times 1 -Exactly -ParameterFilter {
            $BucketName -eq 'test-bucket' -and $Key -eq 'releases/git.exe' -and $Region -eq 'us-east-1' -and $FileName -eq 'git.exe' -and $ExpectedSha256 -eq ('a' * 64)
        }
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 1 -Exactly
        Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        $global:GitS3Stage | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $global:GitS3Stage | Should -BeFalse
    }
    It 'cleans a partial S3 failure without running the installer' {
        $global:GitS3Failure = $true
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        $global:GitS3Stage | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $global:GitS3Stage | Should -BeFalse
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryValidation -Times 0 -Exactly
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
    }
    It 'rejects missing S3 fields and hashes before external actions' {
        foreach ($field in @('BucketName','Key','Region','FileName','Sha256')) {
            $prior = $global:GitS3Fixture.Package[$field]
            $global:GitS3Fixture.Package[$field] = ''
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
            $global:GitS3Fixture.Package[$field] = $prior
        }
        $global:GitS3Stage | Should -BeNullOrEmpty
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'rejects unsafe filenames and unknown sources' {
        foreach ($name in @('..\git.exe','CON.exe','git.msi')) {
            $global:GitS3Fixture.Package.FileName = $name
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
        }
        $global:GitS3Fixture.Package.FileName = 'git.exe'
        $global:GitS3Fixture.Package.SourceType = 'unknown'
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'rejects an unexpected returned path' {
        Mock Get-ImageFactoryS3Artifact {
            $global:GitS3Stage = $DestinationDirectory
            [pscustomobject]@{ LocalPath = (Join-Path $DestinationDirectory 'other.exe') }
        }
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath $global:GitS3Stage | Should -BeFalse
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
}