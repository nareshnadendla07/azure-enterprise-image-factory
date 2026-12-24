BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Assert-ImageFactoryAdministrator' {

    It 'returns silently when running in an elevated session' {

        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()

        $principal = [Security.Principal.WindowsPrincipal]::new(
            $identity
        )

        $isAdministrator = $principal.IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator
        )

        if (-not $isAdministrator) {
            Set-ItResult -Skipped `
                -Because 'The current PowerShell session is not elevated.'

            return
        }

        {
            Assert-ImageFactoryAdministrator
        } |
            Should -Not -Throw
    }

    It 'throws when running in a non-elevated session' {

        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()

        $principal = [Security.Principal.WindowsPrincipal]::new(
            $identity
        )

        $isAdministrator = $principal.IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator
        )

        if ($isAdministrator) {
            Set-ItResult -Skipped `
                -Because 'The current PowerShell session is elevated.'

            return
        }

        {
            Assert-ImageFactoryAdministrator
        } |
            Should -Throw
    }
}