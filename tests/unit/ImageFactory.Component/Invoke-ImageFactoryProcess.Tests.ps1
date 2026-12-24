BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Invoke-ImageFactoryProcess' {

    It 'returns success when the process exits with code 0' {

        $result = Invoke-ImageFactoryProcess `
            -FilePath 'cmd.exe' `
            -ArgumentList @(
                '/c'
                'exit 0'
            )

        $result.Succeeded |
            Should -Be $true

        $result.ExitCode |
            Should -Be 0

        $result.RebootRequired |
            Should -Be $false
    }

    It 'returns the configured successful non-zero exit code' {

        $result = Invoke-ImageFactoryProcess `
            -FilePath 'cmd.exe' `
            -ArgumentList @(
                '/c'
                'exit 10'
            ) `
            -SuccessExitCodes @(0, 10)

        $result.Succeeded |
            Should -Be $true

        $result.ExitCode |
            Should -Be 10
    }

    It 'marks a reboot exit code as reboot required' {

        $result = Invoke-ImageFactoryProcess `
            -FilePath 'cmd.exe' `
            -ArgumentList @(
                '/c'
                'exit 3010'
            ) `
            -RebootExitCodes @(3010)

        $result.Succeeded |
            Should -Be $true

        $result.ExitCode |
            Should -Be 3010

        $result.RebootRequired |
            Should -Be $true
    }

    It 'throws when the process exits with an unexpected code' {

        {
            Invoke-ImageFactoryProcess `
                -FilePath 'cmd.exe' `
                -ArgumentList @(
                    '/c'
                    'exit 25'
                )
        } |
            Should -Throw
    }

    It 'throws when the executable cannot be found' {

        {
            Invoke-ImageFactoryProcess `
                -FilePath 'this-does-not-exist-12345.exe'
        } |
            Should -Throw
    }

    It 'returns the executed file path' {

        $result = Invoke-ImageFactoryProcess `
            -FilePath 'cmd.exe' `
            -ArgumentList @(
                '/c'
                'exit 0'
            )

        $result.FilePath |
            Should -Be 'cmd.exe'
    }

    It 'returns a non-negative duration' {

        $result = Invoke-ImageFactoryProcess `
            -FilePath 'cmd.exe' `
            -ArgumentList @(
                '/c'
                'exit 0'
            )

        $result.DurationSeconds |
            Should -BeGreaterOrEqual 0
    }

    It 'terminates and throws when the process exceeds the timeout' {

        {
            Invoke-ImageFactoryProcess `
                -FilePath 'ping.exe' `
                -ArgumentList @(
                    '127.0.0.1'
                    '-n'
                    '10'
                ) `
                -TimeoutSeconds 1
        } |
            Should -Throw
    }
}