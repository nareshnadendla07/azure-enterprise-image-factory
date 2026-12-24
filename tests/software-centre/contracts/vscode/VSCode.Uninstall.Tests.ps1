BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:remover = Join-Path $PSScriptRoot '..\..\..\..\components\windows\vscode\Uninstall.ps1'
}
Describe 'VS Code uninstall' {
    BeforeEach {
        $global:CodeRemoveRoot = Join-Path $TestDrive 'vscode'
        New-Item -Path (Join-Path $global:CodeRemoveRoot 'cmd') -ItemType Directory -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $global:CodeRemoveRoot 'Code.exe') -Value 'not an executable'
        Set-Content -LiteralPath (Join-Path $global:CodeRemoveRoot 'unins000.exe') -Value 'not an executable'
        $global:CodeRemoveFixture = [pscustomobject]@{
            Installation = @{ InstallDirectory = $global:CodeRemoveRoot }
            ManifestDirectory = $TestDrive
            Scripts = @{ Validate = 'validate.ps1' }
        }
        $global:CodeRemoveFailure = ''
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:CodeRemoveFixture }
        Mock Assert-ImageFactoryAdministrator {}
        Mock Write-ImageFactoryLog {}
        Mock Invoke-ImageFactoryValidation {
            if ($global:CodeRemoveFailure -eq 'validation') { throw 'simulated validation failure' }
        }
        Mock Invoke-ImageFactoryProcess {
            if ($global:CodeRemoveFailure -eq 'process') { throw 'simulated process failure' }
            if ($global:CodeRemoveFailure -ne 'remains') { Remove-Item -LiteralPath (Join-Path $global:CodeRemoveRoot 'Code.exe') -Force }
        }
    }
    AfterEach { Remove-Variable CodeRemoveRoot,CodeRemoveFixture,CodeRemoveFailure -Scope Global -ErrorAction SilentlyContinue }

    It 'runs the silent uninstaller only after validation and checks removal' {
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 0
        Assert-MockCalled Invoke-ImageFactoryValidation -Times 1 -Exactly
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 1 -Exactly -ParameterFilter { $FilePath -eq (Join-Path $global:CodeRemoveRoot 'unins000.exe') -and ($ArgumentList -join ',') -eq '/VERYSILENT,/SUPPRESSMSGBOXES,/NORESTART' }
        Test-Path (Join-Path $global:CodeRemoveRoot 'Code.exe') | Should -BeFalse
    }
    It 'rejects a root-relative install path before running a process' {
        $global:CodeRemoveFixture.Installation.InstallDirectory = '\Git'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 0 -Exactly
        Assert-MockCalled Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*non-root, fully qualified local path*' }
    }
    It 'rejects a missing uninstaller' {
        Remove-Item (Join-Path $global:CodeRemoveRoot 'unins000.exe') -Force
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'does not invoke the uninstaller when validation fails' {
        $global:CodeRemoveFailure = 'validation'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 0 -Exactly
    }
    It 'fails when the uninstaller process fails' {
        $global:CodeRemoveFailure = 'process'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 1 -Exactly
    }
    It 'fails if VS Code remains after the process returns' {
        $global:CodeRemoveFailure = 'remains'
        & $script:remover -ManifestPath 'fixture'
        $LASTEXITCODE | Should -Be 1
        Assert-MockCalled Invoke-ImageFactoryProcess -Times 1 -Exactly
        Assert-MockCalled Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*remains after uninstall*' }
    }
}


