BeforeAll { . (Join-Path $PSScriptRoot '../modules/ImageFactory.Component/Private/Update-ImageFactoryArtifactSelection.ps1') }
Describe 'Approved Azure latest selection' {
    BeforeEach {
        $component = @{ Component = @{ Id = 'git' }; Release = @{ Version = 'old' }; Package = @{ SourceType = 'AzureStorage'; SelectionSources = @('AzureStorage'); Container = 'old'; BlobName = 'old.exe'; Sha256 = 'old' } }
        $path = Join-Path $TestDrive 'selection.psd1'
        $h = 'a' * 64; $h2 = 'b' * 64
    }
    It 'chooses the numerically highest approved tuple, not lexical order' {
        "@{ git=@{ Mode='Latest'; Candidates=@(@{ SourceType='AzureStorage'; Version='1.9.0'; Sha256='$h'; Container='a'; BlobName='old.exe' },@{ SourceType='AzureStorage'; Version='1.10.0'; Sha256='$h2'; Container='b'; BlobName='new.exe' }) } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Release.Version | Should -Be '1.10.0'
        $component.Package.BlobName | Should -Be 'new.exe'
        $component.Package.Container | Should -Be 'b'
        $component.Package.Sha256 | Should -Be $h2
    }
    It 'compares four-part revisions' {
        "@{ git=@{ Mode='Latest'; Candidates=@(@{ SourceType='AzureStorage'; Version='2.0'; Sha256='$h'; Container='a'; BlobName='old.exe' },@{ SourceType='AzureStorage'; Version='2.0.0.1'; Sha256='$h2'; Container='a'; BlobName='new.exe' }) } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Release.Version | Should -Be '2.0.0.1'
    }
    It 'preserves explicit selection behavior' {
        "@{ git=@{ SourceType='AzureStorage'; Version='3.2'; Sha256='$h'; Container='a'; BlobName='explicit.exe' } }" | Set-Content -LiteralPath $path
        Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path
        $component.Package.BlobName | Should -Be 'explicit.exe'
    }
    It 'rejects invalid or ambiguous candidates before changing the component' {
        $good = "@{ SourceType='AzureStorage'; Version='2.0'; Sha256='$h'; Container='a'; BlobName='good.exe' }"
        $bad = @(
            "@{ SourceType='AzureStorage'; Version='1.9'; Sha256='bad'; Container='a'; BlobName='bad.exe' }"
            "@{ SourceType='AzureStorage'; Version='1.9-beta'; Sha256='$h'; Container='a'; BlobName='bad.exe' }"
            "@{ SourceType='AzureStorage'; Version='2.0.0'; Sha256='$h'; Container='a'; BlobName='duplicate.exe' }"
            "@{ SourceType='S3'; Version='3.0'; Sha256='$h'; Container='a'; BlobName='bad.exe' }"
            "@{ SourceType='AzureStorage'; Version='1.9'; Sha256='$h'; Container='a'; BlobName='bad.exe'; Extra='x' }"
            "@{ SourceType='AzureStorage'; Version='1.9'; Container='a'; BlobName='bad.exe' }"
        )
        foreach ($candidate in $bad) {
            "@{ git=@{ Mode='Latest'; Candidates=@($good,$candidate) } }" | Set-Content -LiteralPath $path
            { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
            $component.Release.Version | Should -Be 'old'
            $component.Package.BlobName | Should -Be 'old.exe'
            $component.Package.Sha256 | Should -Be 'old'
        }
    }
    It 'rejects empty candidates and unexpected wrapper fields' {
        foreach ($entry in @("@{ Mode='Latest'; Candidates=@() }", "@{ Mode='Latest'; Candidates=@(); Extra='x' }")) {
            "@{ git=$entry }" | Set-Content -LiteralPath $path
            { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $path } | Should -Throw
            $component.Release.Version | Should -Be 'old'
        }
    }
}