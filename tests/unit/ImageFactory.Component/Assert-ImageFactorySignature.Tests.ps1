BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Assert-ImageFactorySignature' {

    BeforeEach {
        $script:testFile = Join-Path `
            $TestDrive `
            'signed-test.exe'

        Set-Content `
            -LiteralPath $script:testFile `
            -Value 'test file'
    }

    It 'returns true when the signature is valid and publisher matches' {

        Mock `
            -CommandName Get-AuthenticodeSignature `
            -ModuleName ImageFactory.Component `
            -MockWith {
                [PSCustomObject]@{
                    Status = (
                        [System.Management.Automation.SignatureStatus]::Valid
                    )

                    SignerCertificate = [PSCustomObject]@{
                        Subject = 'CN=Microsoft Corporation, O=Microsoft Corporation'
                    }
                }
            }

        $result = Assert-ImageFactorySignature `
            -Path $testFile `
            -ExpectedPublisher 'Microsoft Corporation'

        $result |
            Should -Be $true
    }

    It 'matches the publisher case-insensitively' {

        Mock `
            -CommandName Get-AuthenticodeSignature `
            -ModuleName ImageFactory.Component `
            -MockWith {
                [PSCustomObject]@{
                    Status = (
                        [System.Management.Automation.SignatureStatus]::Valid
                    )

                    SignerCertificate = [PSCustomObject]@{
                        Subject = 'CN=MICROSOFT CORPORATION'
                    }
                }
            }

        {
            Assert-ImageFactorySignature `
                -Path $testFile `
                -ExpectedPublisher 'microsoft corporation'
        } |
            Should -Not -Throw
    }

    It 'throws when the signature status is invalid' {

        Mock `
            -CommandName Get-AuthenticodeSignature `
            -ModuleName ImageFactory.Component `
            -MockWith {
                [PSCustomObject]@{
                    Status = (
                        [System.Management.Automation.SignatureStatus]::HashMismatch
                    )

                    SignerCertificate = [PSCustomObject]@{
                        Subject = 'CN=Microsoft Corporation'
                    }
                }
            }

        {
            Assert-ImageFactorySignature `
                -Path $testFile `
                -ExpectedPublisher 'Microsoft Corporation'
        } |
            Should -Throw
    }

    It 'throws when the signer certificate is missing' {

        Mock `
            -CommandName Get-AuthenticodeSignature `
            -ModuleName ImageFactory.Component `
            -MockWith {
                [PSCustomObject]@{
                    Status = (
                        [System.Management.Automation.SignatureStatus]::Valid
                    )

                    SignerCertificate = $null
                }
            }

        {
            Assert-ImageFactorySignature `
                -Path $testFile `
                -ExpectedPublisher 'Microsoft Corporation'
        } |
            Should -Throw
    }

    It 'throws when the publisher does not match' {

        Mock `
            -CommandName Get-AuthenticodeSignature `
            -ModuleName ImageFactory.Component `
            -MockWith {
                [PSCustomObject]@{
                    Status = (
                        [System.Management.Automation.SignatureStatus]::Valid
                    )

                    SignerCertificate = [PSCustomObject]@{
                        Subject = 'CN=Unexpected Publisher'
                    }
                }
            }

        {
            Assert-ImageFactorySignature `
                -Path $testFile `
                -ExpectedPublisher 'Microsoft Corporation'
        } |
            Should -Throw
    }

    It 'throws when the file does not exist' {

        $missingFile = Join-Path `
            $TestDrive `
            'missing.exe'

        {
            Assert-ImageFactorySignature `
                -Path $missingFile `
                -ExpectedPublisher 'Microsoft Corporation'
        } |
            Should -Throw
    }

    It 'rejects an empty publisher value' {

        {
            Assert-ImageFactorySignature `
                -Path $testFile `
                -ExpectedPublisher ''
        } |
            Should -Throw
    }
}