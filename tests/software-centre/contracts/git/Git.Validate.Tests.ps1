BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:validator = Join-Path $PSScriptRoot '..\..\..\..\components\windows\git\Validate.ps1'
}
Describe 'Git validation' {
    BeforeEach {
        $global:GitFixture = [pscustomobject]@{ Release = @{ Version = '2.49.0.windows.1' }; Installation = @{ InstallDirectory = $TestDrive } }
        $global:GitExitCode = 0
        $global:GitOutput = 'git version 2.49.0.windows.1'
        $global:GitBuildOutput = 'cpu: x86_64'
        $global:GitTempPath = Join-Path $TestDrive 'version.tmp'
        New-Item -ItemType Directory -Path (Join-Path $TestDrive 'cmd') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $TestDrive 'cmd\git.exe') -Value 'not an executable'
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:GitFixture }
        Mock Write-ImageFactoryLog {}
        Mock New-TemporaryFile { New-Item -ItemType File -Path $global:GitTempPath -Force }
        Mock Start-Process {
            if ($global:GitThrow) { throw 'simulated process failure' }
            if ($ArgumentList -contains '--build-options') { Set-Content -LiteralPath $global:GitTempPath -Value $global:GitBuildOutput } else { Set-Content -LiteralPath $global:GitTempPath -Value $global:GitOutput }
            [pscustomobject]@{ ExitCode = $global:GitExitCode }
        }
        $global:GitThrow = $false
    }
    AfterEach { Remove-Variable GitFixture,GitExitCode,GitOutput,GitTempPath,GitThrow,GitBuildOutput -Scope Global -ErrorAction SilentlyContinue }
    It 'rejects a missing version before launching' {
        $global:GitFixture.Release.Version = ''
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Start-Process -Times 0 -Exactly
    }
    It 'rejects a relative installation path before launching' {
        $global:GitFixture.Installation.InstallDirectory = 'relative'
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Start-Process -Times 0 -Exactly
    }
    It 'rejects a root-relative installation path before launching' {
        $global:GitFixture.Installation.InstallDirectory = '\rooted'
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Start-Process -Times 0 -Exactly
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*fully qualified*' }
    }
    It 'rejects a path resolving to a drive root' { $global:GitFixture.Installation.InstallDirectory = 'C:\foo\..'; & $script:validator -ManifestPath 'unused'; $LASTEXITCODE | Should -Be 1; Should -Invoke Start-Process -Times 0 -Exactly; Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*non-root*' } }
    It 'rejects a missing git executable' {
        Remove-Item -LiteralPath (Join-Path $TestDrive 'cmd\git.exe')
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Start-Process -Times 0 -Exactly
    }
    It 'rejects a nonzero version command and removes its output' {
        $global:GitExitCode = 9
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath $global:GitTempPath | Should -BeFalse
        Should -Invoke Start-Process -Times 1 -Exactly
    }
    It 'rejects a version mismatch and removes its output' {
        $global:GitOutput = 'git version 2.48.0.windows.1'
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath $global:GitTempPath | Should -BeFalse
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'Unexpected Git version' }
    }
    It 'cleans output if process creation throws' {
        $global:GitThrow = $true
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Test-Path -LiteralPath $global:GitTempPath | Should -BeFalse
        Should -Invoke Start-Process -Times 1 -Exactly
    }
    It 'accepts the exact version and removes its output' {
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Test-Path -LiteralPath $global:GitTempPath | Should -BeFalse
        Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -eq (Join-Path $TestDrive 'cmd\git.exe') -and $ArgumentList -contains '--version' -and $RedirectStandardOutput -eq $global:GitTempPath }
    }
    It 'rejects a non-x64 build' { $global:GitBuildOutput = 'cpu: i686'; & $script:validator -ManifestPath 'unused'; $LASTEXITCODE | Should -Be 1; Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Message -like '*not x64*' }; Test-Path -LiteralPath $global:GitTempPath | Should -BeFalse }
}
