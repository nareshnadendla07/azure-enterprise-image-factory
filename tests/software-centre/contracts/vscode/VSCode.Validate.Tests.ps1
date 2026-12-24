BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:validator = Join-Path $PSScriptRoot '..\..\..\..\components\windows\vscode\Validate.ps1'
}
Describe 'VS Code validator' {
    BeforeEach {
        $global:CodeFixture = [pscustomobject]@{ Release = @{ Version = '1.151.1' }; Installation = @{ InstallDirectory = (Join-Path $TestDrive 'vscode') } }
        $global:CodeInfo = [pscustomobject]@{ ProductName = 'Visual Studio Code'; ProductVersion = '1.151.1' }
        New-Item -ItemType Directory -Path $global:CodeFixture.Installation.InstallDirectory -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $global:CodeFixture.Installation.InstallDirectory 'Code.exe') -Value 'not an executable'
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:CodeFixture }
        Mock Write-ImageFactoryLog {}
        Mock Get-Item { [pscustomobject]@{ VersionInfo = $global:CodeInfo } }
    }
    AfterEach { Remove-Variable CodeFixture,CodeInfo -Scope Global -ErrorAction SilentlyContinue }
    It 'accepts matching product metadata' {
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Get-Item -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq (Join-Path $global:CodeFixture.Installation.InstallDirectory 'Code.exe') }
    }
    It 'rejects a placeholder version before inspecting the file' {
        $global:CodeFixture.Release.Version = 'SET_AT_DEPLOYMENT'
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-Item -Times 0 -Exactly
    }
    It 'rejects a path resolving to a drive root' {
        $global:CodeFixture.Installation.InstallDirectory = 'C:\folder\..'
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-Item -Times 0 -Exactly
    }
    It 'rejects a missing executable' {
        Remove-Item -LiteralPath (Join-Path $global:CodeFixture.Installation.InstallDirectory 'Code.exe')
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-Item -Times 0 -Exactly
    }
    It 'rejects a different product or version' {
        foreach ($field in @('ProductName', 'ProductVersion')) {
            $global:CodeInfo.$field = 'wrong'
            & $script:validator -ManifestPath 'unused'
            $LASTEXITCODE | Should -Be 1
            $global:CodeInfo = [pscustomobject]@{ ProductName = 'Visual Studio Code'; ProductVersion = '1.151.1' }
        }
    }
}

