BeforeAll {
    $source = (Resolve-Path (Join-Path $PSScriptRoot '../modules/ImageFactory.Component')).Path
    $copy = Join-Path $TestDrive 'ImageFactory.Component'
    Copy-Item -LiteralPath $source -Destination $copy -Recurse
    Import-Module (Join-Path $copy 'ImageFactory.Component.psd1') -Force
    $manifest = Join-Path $PSScriptRoot '../components/windows/git/component.psd1'
    $oldSelection = [Environment]::GetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION','Process')
}
AfterAll {
    [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION',$oldSelection,'Process')
    Remove-Module ImageFactory.Component -ErrorAction SilentlyContinue
}
Describe 'Latest selection through copied importer' {
    BeforeEach {
        $path = Join-Path $TestDrive 'selection.psd1'
        $h = 'a' * 64; $h2 = 'b' * 64
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION',$path,'Process')
    }
    It 'imports the highest supplied Azure tuple' {
        "@{ git=@{ Mode='Latest'; Candidates=@(@{ SourceType='AzureStorage'; Version='1.9'; Sha256='$h'; Container='a'; BlobName='old.exe' },@{ SourceType='AzureStorage'; Version='1.10'; Sha256='$h2'; Container='b'; BlobName='new.exe' }) } }" | Set-Content -LiteralPath $path
        $component = Import-ImageFactoryComponent -ManifestPath $manifest
        $component.Release.Version | Should -Be '1.10'
        $component.Package.Container | Should -Be 'b'
        $component.Package.BlobName | Should -Be 'new.exe'
        $component.Package.Sha256 | Should -Be $h2
    }
    It 'fails import for a malformed candidate' {
        "@{ git=@{ Mode='Latest'; Candidates=@(@{ SourceType='AzureStorage'; Version='2.0'; Container='a'; BlobName='bad.exe' }) } }" | Set-Content -LiteralPath $path
        { Import-ImageFactoryComponent -ManifestPath $manifest } | Should -Throw
    }
    It 'imports the highest supplied S3 tuple' {
        "@{ git=@{ Mode='Latest'; Candidates=@(@{ SourceType='AzureStorage'; Version='1.9'; Sha256='$h'; Container='a'; BlobName='old.exe' },@{ SourceType='S3'; Version='1.10'; Sha256='$h2'; BucketName='bucket'; Key='prefix/new.exe'; Region='us-east-1'; FileName='new.exe' }) } }" | Set-Content -LiteralPath $path
        $component = Import-ImageFactoryComponent -ManifestPath $manifest
        $component.Release.Version | Should -Be '1.10'
        $component.Package.SourceType | Should -Be 'S3'
        $component.Package.BucketName | Should -Be 'bucket'
        $component.Package.Key | Should -Be 'prefix/new.exe'
        $component.Package.Region | Should -Be 'us-east-1'
        $component.Package.FileName | Should -Be 'new.exe'
        $component.Package.Sha256 | Should -Be $h2
    }
}