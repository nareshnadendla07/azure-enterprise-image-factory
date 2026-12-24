BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Write-ImageFactoryLog' {

    BeforeEach {
        $script:testDirectory = Join-Path `
            $TestDrive `
            'Logs'

        $script:testLogPath = Join-Path `
            $script:testDirectory `
            'test.log'

        if (Test-Path -LiteralPath $script:testLogPath) {
            Remove-Item `
                -LiteralPath $script:testLogPath `
                -Force
        }
    }

    It 'writes the message to the output stream' {

        $result = Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Test message'

        $result | Should -Match '\[INFO\] Test message'
    }

    It 'creates the log directory when it does not exist' {

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Test message' `
            -LogPath $testLogPath

        $testDirectory |
            Should -Exist
    }

    It 'creates the log file' {

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Test message' `
            -LogPath $testLogPath

        $testLogPath |
            Should -Exist
    }

    It 'writes the message to the log file' {

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Image Factory test' `
            -LogPath $testLogPath

        $content = Get-Content `
            -LiteralPath $testLogPath `
            -Raw

        $content |
            Should -Match '\[INFO\] Image Factory test'
    }

    It 'appends multiple log entries instead of replacing the file' {

        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'First message' `
            -LogPath $testLogPath

        Write-ImageFactoryLog `
            -Level WARN `
            -Message 'Second message' `
            -LogPath $testLogPath

        $content = Get-Content `
            -LiteralPath $testLogPath

        $content.Count |
            Should -Be 2

        $content[0] |
            Should -Match '\[INFO\] First message'

        $content[1] |
            Should -Match '\[WARN\] Second message'
    }

    It 'accepts all supported log levels' {

        foreach ($level in @(
            'INFO'
            'WARN'
            'ERROR'
            'DEBUG'
        )) {
            {
                Write-ImageFactoryLog `
                    -Level $level `
                    -Message 'Test message'
            } |
                Should -Not -Throw
        }
    }

    It 'rejects an unsupported log level' {

        {
            Write-ImageFactoryLog `
                -Level 'INVALID' `
                -Message 'Test message'
        } |
            Should -Throw
    }
}