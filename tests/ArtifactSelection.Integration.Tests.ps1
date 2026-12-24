BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../modules/ImageFactory.Component/ImageFactory.Component.psd1') -Force
    $gitManifest = Join-Path $PSScriptRoot '../components/windows/git/component.psd1'
    $codeManifest = Join-Path $PSScriptRoot '../components/windows/vscode/component.psd1'
    $oldSelection = [Environment]::GetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', 'Process')
}
AfterAll {
    [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $oldSelection, 'Process')
}
Describe 'Artifact selection through the component importer' {
    BeforeEach {
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $null, 'Process')
        $path = Join-Path $TestDrive 'selection.psd1'
    }
    It 'keeps the manifest defaults when selection is unset' {
        $component = Import-ImageFactoryComponent -ManifestPath $gitManifest
        $component.Release.Version | Should -Be 'SET_AT_DEPLOYMENT'
        $component.Package.SourceType | Should -Be 'AzureStorage'
    }
    It 'applies S3 and Azure selections to the real manifests' {
        $hash = 'a' * 64
        $data = "@{git=@{SourceType='S3';Version='2.49.0.windows.1';Sha256='$hash';BucketName='fixture';Key='git/new.exe';Region='us-east-1';FileName='new.exe'};"
        $data += "vscode=@{SourceType='AzureStorage';Version='1.98.0';Sha256='$hash';Container='fixture';BlobName='code.exe'}}"
        Set-Content -LiteralPath $path -Value $data
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $path, 'Process')
        $git = Import-ImageFactoryComponent -ManifestPath $gitManifest
        $code = Import-ImageFactoryComponent -ManifestPath $codeManifest
        $git.Package.SourceType | Should -Be 'S3'
        $git.Package.Key | Should -Be 'git/new.exe'
        $git.Package.Sha256 | Should -Be $hash
        $git.Release.Version | Should -Be '2.49.0.windows.1'
        $git.Raw.Package.Key | Should -Be 'git/new.exe'
        $code.Package.SourceType | Should -Be 'AzureStorage'
        $code.Package.BlobName | Should -Be 'code.exe'
        $code.Package.Sha256 | Should -Be $hash
        $code.Release.Version | Should -Be '1.98.0'
    }
    It 'fails when a marked component has no selection' {
        '@{}' | Set-Content -LiteralPath $path
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $path, 'Process')
        { Import-ImageFactoryComponent -ManifestPath $gitManifest } | Should -Throw '*No artifact selection*'
    }
}