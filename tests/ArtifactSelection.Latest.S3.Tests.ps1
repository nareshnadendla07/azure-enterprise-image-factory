BeforeAll { . (Join-Path $PSScriptRoot '../modules/ImageFactory.Component/Private/Update-ImageFactoryArtifactSelection.ps1') }
Describe 'Latest selection with supplied Azure and S3 tuples' {
    BeforeEach {
        $component = @{ Component = @{ Id = 'git' }; Release = @{ Version = 'old' }; Package = @{ SourceType = 'AzureStorage'; SelectionSources = @('AzureStorage', 'S3'); Container = 'old'; BlobName = 'old.exe'; BucketName = 'stale'; Key = 'stale'; Region = 'stale'; FileName = 'stale'; Sha256 = 'old' } }
        $path = Join-Path $TestDrive 'selection.psd1'
        $h = 'a' * 64
        $azure = "@{ SourceType='AzureStorage'; Version='1.9'; Sha256='$h'; Container='a'; BlobName='old.exe' }"
        $s3 = "@{ SourceType='S3'; Version='1.10'; Sha256='$h'; BucketName='bucket'; Key='prefix/new.exe'; Region='us-east-1'; FileName='new.exe' }"
    }
    It 'selects a newer S3 tuple and removes stale Azure fields' {
        "@{ git=@{ Mode='Latest'; Candidates=@($azure,$s3) } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Release.Version | Should -Be '1.10'
        $component.Package.SourceType | Should -Be 'S3'
        $component.Package.Key | Should -Be 'prefix/new.exe'
        $component.Package.FileName | Should -Be 'new.exe'
        $component.Package.ContainsKey('Container') | Should -BeFalse
        $component.Package.ContainsKey('BlobName') | Should -BeFalse
    }
    It 'selects a newer Azure tuple and removes stale S3 fields' {
        $higher = $azure.Replace("1.9", "2.0")
        "@{ git=@{ Mode='Latest'; Candidates=@($s3,$higher) } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Release.Version | Should -Be '2.0'
        $component.Package.SourceType | Should -Be 'AzureStorage'
        $component.Package.BlobName | Should -Be 'old.exe'
        foreach ($field in @('BucketName','Key','Region','FileName')) { $component.Package.ContainsKey($field) | Should -BeFalse }
    }
    It 'rejects a disabled source before changing the component' {
        $component.Package.SelectionSources = @('AzureStorage')
        "@{ git=@{ Mode='Latest'; Candidates=@($azure,$s3) } }" | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
        $component.Release.Version | Should -Be 'old'
        $component.Package.BlobName | Should -Be 'old.exe'
    }
    It 'rejects malformed and ambiguous tuples without mutation' {
        $bad = @(
            $s3.Replace("Region='us-east-1';", ''),
            $s3.Replace("FileName='new.exe'", "FileName='new.exe'; Container='mixed'"),
            $s3.Replace("1.10", "1.9.0")
        )
        foreach ($candidate in $bad) {
            "@{ git=@{ Mode='Latest'; Candidates=@($azure,$candidate) } }" | Set-Content -LiteralPath $path
            { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
            $component.Release.Version | Should -Be 'old'
            $component.Package.BlobName | Should -Be 'old.exe'
        }
    }
}