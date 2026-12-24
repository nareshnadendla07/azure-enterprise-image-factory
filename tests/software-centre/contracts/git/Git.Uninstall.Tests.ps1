BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:remover = Join-Path $PSScriptRoot '..\..\..\..\components\windows\git\Uninstall.ps1'
}
Describe 'Git uninstall' {
    BeforeEach {
        $global:GitRemoveRoot = Join-Path $TestDrive 'git'
        New-Item -Path (Join-Path $global:GitRemoveRoot 'cmd') -ItemType Directory -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $global:GitRemoveRoot 'cmd\git.exe') -Value 'not an executable'
        Set-Content -LiteralPath (Join-Path $global:GitRemoveRoot 'unins000.exe') -Value 'not an executable'
        $global:GitRemoveFixture = [pscustomobject]@{
            Installation = @{ InstallDirectory = $global:GitRemoveRoot }
            ManifestDirectory = $TestDrive
            Scripts = @{ Validate = 'validate.ps1' }
        }
        $global:GitRemoveFailure = ''
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:GitRemoveFixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Invoke-ImageFactoryValidation {
            if ($global:GitRemoveFailure -eq 'validation') { throw 'simulated validation failure' }
        }
        Mock Invoke-ImageFactoryProcess {
            if ($global:GitRemoveFailure -eq 'process') { throw 'simulated process failure' }
            if ($global:GitRemoveFailure -ne 'remains') { Remove-Item -LiteralPath (Join-Path $global:GitRemoveRoot 'cmd\git.exe') -Force }
        }
    }
    AfterEach { Remove-Variable GitRemoveRoot,GitRemoveFixture,GitRemoveFailure -Scope Global -ErrorAction SilentlyContinue }

    It 'runs the silent uninstaller only after validation and checks removal' {
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 0
        Assert-MockCalled Invoke-ImageFactoryValidation -Times 1 -Exactly
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 1 -Exactly -ParameterFilter { $FilePath -eq (Join-Path $global:GitRemoveRoot 'unins000.exe') -and ($ArgumentList -join ',') -eq '/VERYSILENT,/SUPPRESSMSGBOXES,/NORESTART' }
        Test-Path (Join-Path $global:GitRemoveRoot 'cmd\git.exe') | Should -BeFalse
    }
    It 'rejects a root-relative install path before running a process' {
        $global:GitRemoveFixture.Installation.InstallDirectory = '\Git'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 0 -Exactly
        Assert-MockCalled Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*non-root, fully qualified local path*' }
    }
    It 'rejects a missing uninstaller' {
        Remove-Item (Join-Path $global:GitRemoveRoot 'unins000.exe') -Force
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'does not invoke the uninstaller when validation fails' {
        $global:GitRemoveFailure = 'validation'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'fails when the uninstaller process fails' {
        $global:GitRemoveFailure = 'process'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 1 -Exactly
    }
    It 'fails if Git remains after the process returns' {
        $global:GitRemoveFailure = 'remains'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 1 -Exactly
        Assert-MockCalled Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*remains after uninstall*' }
    }
}
