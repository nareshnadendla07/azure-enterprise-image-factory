BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:validator = Join-Path $PSScriptRoot '..\..\..\..\components\windows\avd-configuration-package\validate.ps1'
}
Describe 'AVD configuration package hash validation' {
    BeforeEach {
        $script:zipFile = Join-Path $TestDrive 'Configuration.zip'
        Set-Content -LiteralPath $script:zipFile -Value 'test'
        $global:ImageFactoryTestComponent = [pscustomobject]@{ Installation = @{ WorkingDirectory = $TestDrive }; Package = @{ BlobName = 'Configuration.zip' } }
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:ImageFactoryTestComponent }
        Mock Write-ImageFactoryLog {}
        Mock Assert-ImageFactoryFileHash { throw 'Blocked by test before archive processing' }
    }
    AfterEach { Remove-Variable -Name ImageFactoryTestComponent -Scope Global -ErrorAction SilentlyContinue }
    It 'rejects an omitted hash before verification' {
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Assert-ImageFactoryFileHash -Times 0 -Exactly
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'Approved package SHA-256 is not configured' }

    }
    It 'passes a configured hash to the verifier' {
        $global:ImageFactoryTestComponent.Package['Sha256'] = 'a' * 64
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Assert-ImageFactoryFileHash -Times 1 -Exactly -ParameterFilter { $ExpectedSha256 -eq ('a' * 64) -and $Path -eq $script:zipFile }
    }
}
