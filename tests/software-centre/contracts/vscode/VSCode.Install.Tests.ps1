BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:installer = Join-Path $PSScriptRoot '..\..\..\..\components\windows\vscode\Install.ps1'
}
Describe 'VS Code installer' {
    BeforeEach {
        $global:GitInstallFixture = [pscustomobject]@{
            Release = @{ Version = '1.151.1' }
            Installation = @{ InstallDirectory = (Join-Path $TestDrive 'git'); WorkingDirectory = (Join-Path $TestDrive 'work') }
            Package = @{ SourceType = 'AzureStorage'; Container = 'packages'; BlobName = 'git.exe'; Sha256 = ('a' * 64) }
            Behaviour = @{ CleanupPackage = $true }
            ManifestDirectory = $TestDrive
            Scripts = @{ Validate = 'validate.ps1' }
        }
        $global:GitInstallStage = $null
        $global:GitInstallFailure = ''
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:GitInstallFixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Connect-ImageFactoryAzure {}
        Mock Get-ImageFactoryArtifact {
            $global:GitInstallStage = $DestinationDirectory
            $file = Join-Path $DestinationDirectory $BlobName
            Set-Content -LiteralPath $file -Value 'not an executable'
            if ($global:GitInstallFailure -eq 'download') { throw 'simulated download failure' }
            [pscustomobject]@{ LocalPath = $file }
        }
        Mock Invoke-ImageFactoryProcess {
            if ($global:GitInstallFailure -eq 'process') { throw 'simulated process failure' }
        }
        Mock Invoke-ImageFactoryValidation {
            if ($global:GitInstallFailure -eq 'validation') { throw 'simulated validation failure' }
        }
    }
    AfterEach { Remove-Variable GitInstallFixture,GitInstallStage,GitInstallFailure -Scope Global -ErrorAction SilentlyContinue }
    It 'rejects an unapproved hash before network access' {
        $global:GitInstallFixture.Package.Sha256 = ''
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'testaccount'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'rejects the version placeholder before network access' {
        $global:GitInstallFixture.Release.Version = 'SET_AT_DEPLOYMENT'
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'testaccount'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
    }
    It 'rejects a path in the blob name before network access' {
        $global:GitInstallFixture.Package.BlobName = '..\git.exe'
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'testaccount'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
    }
    It 'rejects a root-relative working directory before network access' {
        $global:GitInstallFixture.Installation.WorkingDirectory = '\rooted'
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'testaccount'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*fully qualified*' }
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
    }

    It 'passes the hash, launches with silent system-wide arguments, validates and cleans staging' {
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'testaccount'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $ExpectedSha256 -eq ('a' * 64) -and $BlobName -eq 'git.exe' -and $ContainerName -eq 'packages' }
        Should -Invoke Invoke-ImageFactoryProcess -Times 1 -Exactly -ParameterFilter { $FilePath -eq (Join-Path $global:GitInstallStage 'git.exe') -and $ArgumentList -contains '/VERYSILENT' -and $ArgumentList -contains '/MERGETASKS=!runcode' -and $ArgumentList -contains '/COPILOTCLI=none' -and $ArgumentList -contains ('/DIR="{0}"' -f $global:GitInstallFixture.Installation.InstallDirectory) }
        Should -Invoke Invoke-ImageFactoryValidation -Times 1 -Exactly
        Test-Path -LiteralPath $global:GitInstallStage | Should -BeFalse
    }
    It 'cleans staging on download, process and validation failures without deleting the working directory' {
        $work = $global:GitInstallFixture.Installation.WorkingDirectory
        New-Item -Path $work -ItemType Directory -Force | Out-Null
        $sentinel = Join-Path $work 'keep.txt'
        Set-Content -LiteralPath $sentinel -Value 'keep'
        foreach ($failure in @('download', 'process', 'validation')) {
            $global:GitInstallFailure = $failure
            & $script:installer -ManifestPath 'unused' -StorageAccountName 'testaccount'
            $LASTEXITCODE | Should -Be 1
            $global:GitInstallStage | Should -Not -BeNullOrEmpty
            Test-Path -LiteralPath $global:GitInstallStage | Should -BeFalse
            Test-Path -LiteralPath $sentinel | Should -BeTrue
        }
    }
}

