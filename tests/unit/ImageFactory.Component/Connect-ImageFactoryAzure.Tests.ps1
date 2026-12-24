BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Connect-ImageFactoryAzure' {

    BeforeEach {
        Mock `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -MockWith {
                [PSCustomObject]@{
                    Context = [PSCustomObject]@{
                        Account = 'ManagedIdentity'
                    }
                }
            }
    }

    It 'connects to Azure successfully using Managed Identity' {

        {
            Connect-ImageFactoryAzure
        } |
            Should -Not -Throw
    }

    It 'calls Connect-AzAccount exactly once' {

        Connect-ImageFactoryAzure

        Should -Invoke `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly
    }

    It 'uses the Identity parameter' {

        Connect-ImageFactoryAzure

        Should -Invoke `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $Identity -eq $true
            }
    }

    It 'uses ErrorAction Stop' {

        Connect-ImageFactoryAzure

        Should -Invoke `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $ErrorAction -eq 'Stop'
            }
    }

    It 'returns the Azure context' {

        $result = Connect-ImageFactoryAzure

        $result |
            Should -Not -BeNullOrEmpty

        $result.Context.Account |
            Should -Be 'ManagedIdentity'
    }

    It 'passes AccountId when a user-assigned identity is supplied' {

        Connect-ImageFactoryAzure `
            -AccountId '11111111-2222-3333-4444-555555555555'

        Should -Invoke `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $Identity -eq $true -and
                $AccountId -eq '11111111-2222-3333-4444-555555555555'
            }
    }

    It 'does not pass AccountId when none is supplied' {

        Connect-ImageFactoryAzure

        Should -Invoke `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $Identity -eq $true -and
                -not $PSBoundParameters.ContainsKey('AccountId')
            }
    }

    It 'throws when Azure authentication fails' {

        Mock `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -MockWith {
                throw 'Managed Identity authentication failed.'
            }

        {
            Connect-ImageFactoryAzure
        } |
            Should -Throw
    }

    It 'attempts authentication only once when authentication fails' {

        Mock `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -MockWith {
                throw 'Managed Identity authentication failed.'
            }

        {
            Connect-ImageFactoryAzure
        } |
            Should -Throw

        Should -Invoke `
            -CommandName Connect-AzAccount `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly
    }
}