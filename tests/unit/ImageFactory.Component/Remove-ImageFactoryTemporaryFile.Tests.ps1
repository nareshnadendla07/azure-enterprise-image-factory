BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Remove-ImageFactoryTemporaryFile' {

    It 'removes a temporary file' {

        $testFile = Join-Path `
            $TestDrive `
            'temporary-file.txt'

        Set-Content `
            -LiteralPath $testFile `
            -Value 'temporary content'

        Remove-ImageFactoryTemporaryFile `
            -Path $testFile

        $testFile |
            Should -Not -Exist
    }

    It 'removes a temporary directory recursively' {

        $testDirectory = Join-Path `
            $TestDrive `
            'temporary-directory'

        $nestedDirectory = Join-Path `
            $testDirectory `
            'nested'

        $nestedFile = Join-Path `
            $nestedDirectory `
            'file.txt'

        New-Item `
            -Path $nestedDirectory `
            -ItemType Directory `
            -Force |
        Out-Null

        Set-Content `
            -LiteralPath $nestedFile `
            -Value 'temporary content'

        Remove-ImageFactoryTemporaryFile `
            -Path $testDirectory

        $testDirectory |
            Should -Not -Exist
    }

    It 'removes multiple temporary paths' {

        $file1 = Join-Path `
            $TestDrive `
            'file1.txt'

        $file2 = Join-Path `
            $TestDrive `
            'file2.txt'

        Set-Content `
            -LiteralPath $file1 `
            -Value 'one'

        Set-Content `
            -LiteralPath $file2 `
            -Value 'two'

        Remove-ImageFactoryTemporaryFile `
            -Path @(
                $file1
                $file2
            )

        $file1 |
            Should -Not -Exist

        $file2 |
            Should -Not -Exist
    }

    It 'does not throw when the path does not exist' {

        $missingPath = Join-Path `
            $TestDrive `
            'does-not-exist'

        {
            Remove-ImageFactoryTemporaryFile `
                -Path $missingPath
        } |
            Should -Not -Throw
    }

    It 'does not affect unrelated files' {

        $temporaryFile = Join-Path `
            $TestDrive `
            'temporary.txt'

        $keepFile = Join-Path `
            $TestDrive `
            'keep.txt'

        Set-Content `
            -LiteralPath $temporaryFile `
            -Value 'remove me'

        Set-Content `
            -LiteralPath $keepFile `
            -Value 'keep me'

        Remove-ImageFactoryTemporaryFile `
            -Path $temporaryFile

        $temporaryFile |
            Should -Not -Exist

        $keepFile |
            Should -Exist
    }
}