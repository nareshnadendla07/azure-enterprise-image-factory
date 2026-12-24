BeforeAll {
    . (Join-Path $PSScriptRoot '../modules/ImageFactory.Component/Private/Update-ImageFactoryArtifactSelection.ps1')
}
Describe 'Artifact selection draft' {
    BeforeEach {
        $component = @{ Component = @{ Id = 'git' }; Release = @{ Version = 'old' }; Package = @{ SourceType = 'AzureStorage'; SelectionSources = @('AzureStorage', 'S3'); Container = 'old'; BlobName = 'old.exe'; Sha256 = 'old'; Key = 'stale' } }
        $path = Join-Path $TestDrive 'selection.psd1'
        $hash = 'a' * 64
    }
    It 'applies an Azure version, object and hash together' {
        "@{ git = @{ SourceType = 'AzureStorage'; Version = '2.50.0'; Sha256 = '$hash'; Container = 'chosen'; BlobName = 'new.exe' } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Release.Version | Should -Be '2.50.0'
        $component.Package.BlobName | Should -Be 'new.exe'
        $component.Package.Container | Should -Be 'chosen'
        $component.Package.Sha256 | Should -Be $hash
        $component.Package.ContainsKey('Key') | Should -BeFalse
    }
    It 'applies an S3 selection and clears the Azure fields' {
        "@{ git = @{ SourceType = 'S3'; Version = '2.51.0'; Sha256 = '$hash'; BucketName = 'bucket'; Key = 'approved/git.exe'; Region = 'us-east-1'; FileName = 'git.exe' } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Release.Version | Should -Be '2.51.0'
        $component.Package.SourceType | Should -Be 'S3'
        $component.Package.Key | Should -Be 'approved/git.exe'
        $component.Package.FileName | Should -Be 'git.exe'
        $component.Package.Sha256 | Should -Be $hash
        $component.Package.ContainsKey('BlobName') | Should -BeFalse
        $component.Package.ContainsKey('Container') | Should -BeFalse
    }
    It 'rejects an invalid hash without modifying the component' {
        "@{ git = @{ SourceType = 'AzureStorage'; Version = '2.50.0'; Sha256 = 'bad'; Container = 'chosen'; BlobName = 'new.exe' } }" | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
        $component.Release.Version | Should -Be 'old'
        $component.Package.BlobName | Should -Be 'old.exe'
        $component.Package.Sha256 | Should -Be 'old'
    }
    It 'rejects an incomplete selection before mutation' {
        "@{ git = @{ SourceType = 'AzureStorage'; Sha256 = '$hash'; Container = 'chosen'; BlobName = 'new.exe' } }" | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
        $component.Package.BlobName | Should -Be 'old.exe'
    }
    It 'rejects a source not enabled by the component' {
        $component.Package.SelectionSources = @('AzureStorage')
        "@{ git = @{ SourceType = 'S3'; Version = '2'; Sha256 = '$hash'; BucketName = 'b'; Key = 'x'; Region = 'r'; FileName = 'x.exe' } }" | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
        $component.Package.SourceType | Should -Be 'AzureStorage'
    }
    It 'requires an entry for a marked component' {
        '@{ other = @{} }' | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
    }
    It 'leaves an unmarked component without an entry untouched' {
        $component.Package.Remove('SelectionSources')
        '@{ other = @{} }' | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Package.BlobName | Should -Be 'old.exe'
    }
    It 'rejects fields from a different provider' {
        "@{ git = @{ SourceType = 'AzureStorage'; Version = '2'; Sha256 = '$hash'; Container = 'c'; BlobName = 'x.exe'; Key = 'stale' } }" | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
        $component.Package.BlobName | Should -Be 'old.exe'
    }
    It 'rejects a non-hashtable entry' {
        "@{ git = 'wrong' }" | Set-Content -LiteralPath $path
        { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
    }
}