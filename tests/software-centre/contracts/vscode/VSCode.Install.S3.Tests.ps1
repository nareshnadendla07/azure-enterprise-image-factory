BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:installer = Join-Path $PSScriptRoot '..\..\..\..\components\windows\vscode\Install.ps1'
}
Describe 'VS Code install S3' {
    BeforeEach {
        $global:VSCodeS3Fixture = [pscustomobject]@{
            Release = @{ Version = '1.99.0' }
            Installation = @{ InstallDirectory = (Join-Path $TestDrive 'git'); WorkingDirectory = (Join-Path $TestDrive 'work') }
            Package = @{ SourceType = 'S3'; BucketName = 'test-bucket'; Key = 'releases/code-setup.exe'; Region = 'us-east-1'; FileName = 'code-setup.exe'; Sha256 = ('a' * 64) }
            Behaviour = @{ CleanupPackage = $true }
            ManifestDirectory = $TestDrive
            Scripts = @{ Validate = 'validate.ps1' }
        }
        $global:VSCodeS3Stage = $null
        $global:VSCodeS3Failure = $false
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:VSCodeS3Fixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Connect-ImageFactoryAzure { throw 'Unexpected Azure connection' }
        Mock Get-ImageFactoryArtifact { throw 'Unexpected Azure retrieval' }
        Mock Get-ImageFactoryS3Artifact {
            $global:VSCodeS3Stage = $DestinationDirectory
            $file = Join-Path $DestinationDirectory $FileName
            Set-Content -LiteralPath $file -Value 'not an executable'
            if ($global:VSCodeS3Failure) { throw 'simulated S3 failure' }
            [pscustomobject]@{ LocalPath = $file }
        }
        Mock Invoke-ImageFactoryProcess {}
        Mock Invoke-ImageFactoryValidation {}
    }
    AfterEach { Remove-Variable VSCodeS3Fixture,VSCodeS3Stage,VSCodeS3Failure -Scope Global -ErrorAction SilentlyContinue }
    BeforeAll { function global:Read-S3Object { throw 'Unexpected unmocked S3 access' } }
    AfterAll { Remove-Item Function:\global:Read-S3Object -ErrorAction SilentlyContinue }
    It 'passes S3 parameters and never uses Azure' {
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Get-ImageFactoryS3Artifact -Times 1 -Exactly -ParameterFilter {
            $BucketName -eq 'test-bucket' -and $Key -eq 'releases/code-setup.exe' -and $Region -eq 'us-east-1' -and $FileName -eq 'code-setup.exe' -and $ExpectedSha256 -eq ('a' * 64)
        }
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Get-ImageFactoryArtifact -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 1 -Exactly
        Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        $global:VSCodeS3Stage | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $global:VSCodeS3Stage | Should -BeFalse
    }
    It 'cleans a partial S3 failure without running the installer' {
        $global:VSCodeS3Failure = $true
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        $global:VSCodeS3Stage | Should -Not -BeNullOrEmpty
        Test-Path -LiteralPath $global:VSCodeS3Stage | Should -BeFalse
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryValidation -Times 0 -Exactly
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
    }
    It 'rejects missing S3 fields and hashes before external actions' {
        foreach ($field in @('BucketName','Key','Region','FileName','Sha256')) {
            $prior = $global:VSCodeS3Fixture.Package[$field]
            $global:VSCodeS3Fixture.Package[$field] = ''
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
            $global:VSCodeS3Fixture.Package[$field] = $prior
        }
        $global:VSCodeS3Stage | Should -BeNullOrEmpty
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'rejects unsafe filenames and unknown sources' {
        foreach ($name in @('..\code-setup.exe','CON.exe','git.msi')) {
            $global:VSCodeS3Fixture.Package.FileName = $name
            & $script:installer -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
        }
        $global:VSCodeS3Fixture.Package.FileName = 'code-setup.exe'
        $global:VSCodeS3Fixture.Package.SourceType = 'unknown'
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-ImageFactoryS3Artifact -Times 0 -Exactly
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'rejects an unexpected returned path' {
        Mock Get-ImageFactoryS3Artifact {
            $global:VSCodeS3Stage = $DestinationDirectory
            [pscustomobject]@{ LocalPath = (Join-Path $DestinationDirectory 'other.exe') }
        }
        & $script:installer -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath $global:VSCodeS3Stage | Should -BeFalse
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
}