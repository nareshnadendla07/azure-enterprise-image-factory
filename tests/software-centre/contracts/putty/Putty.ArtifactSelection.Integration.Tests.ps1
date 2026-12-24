BeforeAll {
    $oldSelection = [Environment]::GetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', 'Process')
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/ImageFactory.Component.psd1') -Force
    $manifest = Join-Path $PSScriptRoot '..\..\..\..\components/windows/putty/component.psd1'
}
AfterAll {
    [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $oldSelection, 'Process')
}
Describe 'PuTTY selection through the component importer' {
    BeforeEach {
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $null, 'Process')
        $path = Join-Path $TestDrive 'selection.psd1'
    }
    It 'preserves the manifest defaults when selection is unset' {
        $base = Import-PowerShellDataFile -LiteralPath $manifest
        $component = Import-ImageFactoryComponent -ManifestPath $manifest
        $component.Release.Version | Should -Be $base.Release.Version
        $component.Package.BlobName | Should -Be $base.Package.BlobName
    }
    It 'applies an Azure tuple to the real PuTTY manifest' {
        $hash = 'a' * 64
        $data = "@{putty=@{SourceType='AzureStorage';Version='0.85';Sha256='$hash';Container='fixture';BlobName='new.msi'}}"
        Set-Content -LiteralPath $path -Value $data
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $path, 'Process')
        $component = Import-ImageFactoryComponent -ManifestPath $manifest
        $component.Release.Version | Should -Be '0.85'
        $component.Package.SourceType | Should -Be 'AzureStorage'
        $component.Package.Container | Should -Be 'fixture'
        $component.Package.BlobName | Should -Be 'new.msi'
        $component.Package.Sha256 | Should -Be $hash
        $component.Raw.Package.BlobName | Should -Be 'new.msi'
    }
    It 'fails when a selection file omits PuTTY' {
        '@{}' | Set-Content -LiteralPath $path
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $path, 'Process')
        { Import-ImageFactoryComponent -ManifestPath $manifest } | Should -Throw '*No artifact selection*'
    }
    It 'rejects S3 for PuTTY' {
        $hash = 'a' * 64
        $data = "@{putty=@{SourceType='S3';Version='0.85';Sha256='$hash';BucketName='fixture';Key='new.msi';Region='us-east-1';FileName='new.msi'}}"
        Set-Content -LiteralPath $path -Value $data
        [Environment]::SetEnvironmentVariable('IMAGE_FACTORY_ARTIFACT_SELECTION', $path, 'Process')
        { Import-ImageFactoryComponent -ManifestPath $manifest } | Should -Throw '*not enabled*'
    }
}