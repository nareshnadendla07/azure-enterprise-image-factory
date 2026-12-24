BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Assert-ImageFactoryFileHash' {

    BeforeEach {
        $script:testFile = Join-Path `
            $TestDrive `
            'test-package.bin'

        Set-Content `
            -LiteralPath $script:testFile `
            -Value 'Image Factory Test Package' `
            -Encoding UTF8

        $script:actualHash = (
            Get-FileHash `
                -LiteralPath $script:testFile `
                -Algorithm SHA256
        ).Hash
    }

    It 'returns true when the SHA-256 hash matches' {

        $result = Assert-ImageFactoryFileHash `
            -Path $testFile `
            -ExpectedSha256 $actualHash

        $result |
            Should -Be $true
    }

    It 'accepts a lowercase SHA-256 hash' {

        $lowercaseHash = $actualHash.ToLowerInvariant()

        $result = Assert-ImageFactoryFileHash `
            -Path $testFile `
            -ExpectedSha256 $lowercaseHash

        $result |
            Should -Be $true
    }

    It 'throws when the SHA-256 hash does not match' {

        $incorrectHash = '0' * 64

        {
            Assert-ImageFactoryFileHash `
                -Path $testFile `
                -ExpectedSha256 $incorrectHash
        } |
            Should -Throw
    }

    It 'throws when the file does not exist' {

        $missingFile = Join-Path `
            $TestDrive `
            'missing-package.exe'

        {
            Assert-ImageFactoryFileHash `
                -Path $missingFile `
                -ExpectedSha256 $actualHash
        } |
            Should -Throw
    }

    It 'rejects an invalid SHA-256 value' {

        {
            Assert-ImageFactoryFileHash `
                -Path $testFile `
                -ExpectedSha256 'invalid-hash'
        } |
            Should -Throw
    }

    It 'detects when the file changes after the approved hash was calculated' {

        $approvedHash = $actualHash

        Add-Content `
            -LiteralPath $testFile `
            -Value 'File has been modified'

        {
            Assert-ImageFactoryFileHash `
                -Path $testFile `
                -ExpectedSha256 $approvedHash
        } |
            Should -Throw
    }
}