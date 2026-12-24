BeforeAll { Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force; $script:uninstaller = Join-Path $PSScriptRoot '..\..\..\..\components\windows\install-office365-files-config\uninstall.ps1' }
Describe 'Office ODT uninstall configuration gate' {
    BeforeEach {
        $global:ImageFactoryTestComponent = [pscustomobject]@{ Installation = @{} }
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:ImageFactoryTestComponent }
        Mock Write-ImageFactoryLog {}
        Mock Assert-ImageFactoryAdministrator {}
    }
    AfterEach { Remove-Variable -Name ImageFactoryTestComponent -Scope Global -ErrorAction SilentlyContinue }
    It 'blocks a missing configuration' {
        & $script:uninstaller -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'No approved Office uninstall configuration' }
        }
    It 'blocks a blank configuration' {
        $global:ImageFactoryTestComponent.Installation['UninstallConfigurationRelativePath'] = ' '
        & $script:uninstaller -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'No approved Office uninstall configuration' }
    }
    It 'recognizes a configured path but still blocks removal' {
        $global:ImageFactoryTestComponent.Installation['UninstallConfigurationRelativePath'] = 'remove.xml'
        & $script:uninstaller -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'ODT removal workflow has not yet been enabled' }
        }
}
