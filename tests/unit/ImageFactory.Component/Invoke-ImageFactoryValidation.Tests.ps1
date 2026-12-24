BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Invoke-ImageFactoryValidation' {

    BeforeEach {
        $script:successScript = Join-Path `
            $TestDrive `
            'validate-success.ps1'

        @'
param(
    [string]$Value
)

if ($Value -eq 'expected') {
    exit 0
}

exit 1
'@ | Set-Content `
            -LiteralPath $script:successScript `
            -Encoding UTF8

        $script:customExitScript = Join-Path `
            $TestDrive `
            'validate-custom-exit.ps1'

        @'
exit 10
'@ | Set-Content `
            -LiteralPath $script:customExitScript `
            -Encoding UTF8

        $script:failureScript = Join-Path `
            $TestDrive `
            'validate-failure.ps1'

        @'
exit 1
'@ | Set-Content `
            -LiteralPath $script:failureScript `
            -Encoding UTF8

        $script:throwScript = Join-Path `
            $TestDrive `
            'validate-throw.ps1'

        @'
throw 'Validation script failure.'
'@ | Set-Content `
            -LiteralPath $script:throwScript `
            -Encoding UTF8
    }

    It 'returns success when validation exits with code 0' {

        $result = Invoke-ImageFactoryValidation `
            -ValidationScriptPath $successScript `
            -Parameters @{
                Value = 'expected'
            }

        $result.Succeeded |
            Should -Be $true

        $result.ExitCode |
            Should -Be 0
    }

    It 'passes parameters to the validation script' {

        {
            Invoke-ImageFactoryValidation `
                -ValidationScriptPath $successScript `
                -Parameters @{
                    Value = 'expected'
                }
        } |
            Should -Not -Throw
    }

    It 'throws when validation returns an unexpected exit code' {

        {
            Invoke-ImageFactoryValidation `
                -ValidationScriptPath $failureScript
        } |
            Should -Throw
    }

    It 'accepts a configured non-zero success exit code' {

        $result = Invoke-ImageFactoryValidation `
            -ValidationScriptPath $customExitScript `
            -SuccessExitCodes @(0, 10)

        $result.Succeeded |
            Should -Be $true

        $result.ExitCode |
            Should -Be 10
    }

    It 'throws when the validation script does not exist' {

        $missingScript = Join-Path `
            $TestDrive `
            'missing-validation.ps1'

        {
            Invoke-ImageFactoryValidation `
                -ValidationScriptPath $missingScript
        } |
            Should -Throw
    }

    It 'throws when the validation script itself throws' {

        {
            Invoke-ImageFactoryValidation `
                -ValidationScriptPath $throwScript
        } |
            Should -Throw
    }

    It 'returns the validation script path' {

        $result = Invoke-ImageFactoryValidation `
            -ValidationScriptPath $successScript `
            -Parameters @{
                Value = 'expected'
            }

        $result.ValidationScript |
            Should -Be $successScript
    }
}