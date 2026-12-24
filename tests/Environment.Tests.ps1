Describe 'Image Factory environment import' {
BeforeAll {
    $loaderPath = Join-Path $PSScriptRoot '..\scripts\Import-ImageFactoryEnvironment.ps1'
    $names = @('STORAGEACCOUNT', 'KEYVAULTNAME', 'IMAGE_FACTORY_ARTIFACT_SELECTION')
}
BeforeEach {
    $saved = @{}
    foreach ($n in $names) {
        $saved[$n] = [Environment]::GetEnvironmentVariable($n, 'Process')
        [Environment]::SetEnvironmentVariable($n, $null, 'Process')
    }
    $envFile = Join-Path $TestDrive 'case.env'
}
AfterEach {
    foreach ($n in $names) { [Environment]::SetEnvironmentVariable($n, $saved[$n], 'Process') }
}

    It 'loads nonblank values and an existing absolute selection path' {
        $selection = Join-Path $TestDrive 'selection.psd1'
        Set-Content -LiteralPath $selection -Value '@{}'
        @('# comment', 'STORAGEACCOUNT=testaccount', 'KEYVAULTNAME=', "IMAGE_FACTORY_ARTIFACT_SELECTION=$selection") | Set-Content -LiteralPath $envFile
        & $loaderPath -Path $envFile
        $env:STORAGEACCOUNT | Should -Be 'testaccount'
        $env:KEYVAULTNAME | Should -BeNullOrEmpty
        $env:IMAGE_FACTORY_ARTIFACT_SELECTION | Should -Be $selection
    }
    It 'retains existing process values' {
        $env:STORAGEACCOUNT = 'existing'
        'STORAGEACCOUNT=replacement' | Set-Content -LiteralPath $envFile
        & $loaderPath -Path $envFile
        $env:STORAGEACCOUNT | Should -Be 'existing'
    }
    It 'rejects invalid input before changing any values' {
        $badLines = @('UNKNOWN=value', 'STORAGEACCOUNT=again', 'KEYVAULTNAME="quoted"', 'IMAGE_FACTORY_ARTIFACT_SELECTION=missing.psd1', 'not an assignment')
        foreach ($bad in $badLines) {
            @('STORAGEACCOUNT=first', $bad) | Set-Content -LiteralPath $envFile
            { & $loaderPath -Path $envFile } | Should -Throw
            $env:STORAGEACCOUNT | Should -BeNullOrEmpty
        }
    }
    It 'treats substitution syntax as literal data' {
        'STORAGEACCOUNT=$(throw bad)' | Set-Content -LiteralPath $envFile
        & $loaderPath -Path $envFile
        $env:STORAGEACCOUNT | Should -Be '$(throw bad)'
    }
}