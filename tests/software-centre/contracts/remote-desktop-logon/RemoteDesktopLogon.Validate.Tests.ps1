BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1') -Force
    $script:validator = Join-Path $PSScriptRoot '..\..\..\..\components\windows\remote-desktop-logon\validate.ps1'
}

Describe 'Remote Desktop logon hash validation' {
    BeforeEach {
        $script:scriptFile = Join-Path $TestDrive 'RDP.ps1'
        Set-Content -LiteralPath $script:scriptFile -Value 'test'
        $global:ImageFactoryTestComponent = [pscustomobject]@{ Installation = @{ ScriptDirectory = $TestDrive; ScriptName = 'RDP.ps1' }; Validation = @{ RequireScriptHash = $true; RequireTask = $false }; Package = @{} }
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:ImageFactoryTestComponent }
        Mock Write-ImageFactoryLog {}
        Mock Assert-ImageFactoryFileHash {}
    }
    AfterEach { Remove-Variable -Name ImageFactoryTestComponent -Scope Global -ErrorAction SilentlyContinue }

    It 'fails clearly for a missing hash' {
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Assert-ImageFactoryFileHash -Times 0 -Exactly
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'Package.Sha256 is required' }
    }

    It 'passes a configured hash to the verifier' {
        $global:ImageFactoryTestComponent.Package['Sha256'] = 'a' * 64
        & $script:validator -ManifestPath 'unused'
        $LASTEXITCODE | Should -Be 0
        Should -Invoke Assert-ImageFactoryFileHash -Times 1 -Exactly -ParameterFilter { $ExpectedSha256 -eq ('a' * 64) -and $Path -eq $script:scriptFile }
    }
}

Describe 'Remote Desktop logon install hash gate' {
    BeforeAll { $script:installer = Join-Path $PSScriptRoot '..\..\..\..\components\windows\remote-desktop-logon\install.ps1' }
    BeforeEach {
        $global:ImageFactoryTestComponent = [pscustomobject]@{ Behaviour = @{ ValidateBeforeInstall = $false; FailOnMissingHash = $true }; Package = @{ Container = 'test'; BlobName = 'RDP.ps1' }; Installation = @{ WorkingDirectory = $TestDrive } }
        Mock Import-Module {}
        Mock Import-ImageFactoryComponent { $global:ImageFactoryTestComponent }
        Mock Write-ImageFactoryLog {}
        Mock Assert-ImageFactoryAdministrator {}
        Mock Connect-ImageFactoryAzure {}
        Mock Get-ImageFactoryArtifact { throw 'Blocked by test before host changes' }
    }
    AfterEach { Remove-Variable -Name ImageFactoryTestComponent -Scope Global -ErrorAction SilentlyContinue }
    It 'rejects a missing hash before authentication' {
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'test'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Connect-ImageFactoryAzure -Times 0 -Exactly
        Should -Invoke Write-ImageFactoryLog -Times 1 -Exactly -ParameterFilter { $Level -eq 'ERROR' -and $Message -match 'SHA-256 has not been approved' }
    }

    It 'passes a configured hash to artifact retrieval' {
        $global:ImageFactoryTestComponent.Package['Sha256'] = 'a' * 64
        & $script:installer -ManifestPath 'unused' -StorageAccountName 'test'
        $LASTEXITCODE | Should -Be 1
        Should -Invoke Get-ImageFactoryArtifact -Times 1 -Exactly -ParameterFilter { $ExpectedSha256 -eq ('a' * 64) }
    }
}