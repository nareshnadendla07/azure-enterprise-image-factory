BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force
}

Describe 'Import-ImageFactoryComponent' {

    BeforeEach {
        $script:validManifestPath = Join-Path `
            $TestDrive `
            'component.psd1'

@"
@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'test-component'
        DisplayName = 'Test Component'
    }

    Release = @{
        Version = '1.0.0'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Package = @{
        SourceType = 'AzureStorage'
        Container  = 'installers'
        BlobName   = 'test.exe'
        Sha256     = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Test'
    }

    Configuration = @{}

    Validation = @{}

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateAfterInstall = `$true
    }
}
"@ | Set-Content `
        -LiteralPath $script:validManifestPath `
        -Encoding UTF8
    }

    It 'imports a valid component manifest' {

        $result = Import-ImageFactoryComponent `
            -ManifestPath $validManifestPath

        $result |
            Should -Not -BeNullOrEmpty
    }

    It 'returns the component id' {

        $result = Import-ImageFactoryComponent `
            -ManifestPath $validManifestPath

        $result.Component.Id |
            Should -Be 'test-component'
    }

    It 'returns the release version' {

        $result = Import-ImageFactoryComponent `
            -ManifestPath $validManifestPath

        $result.Release.Version |
            Should -Be '1.0.0'
    }

    It 'returns the resolved manifest path' {

        $result = Import-ImageFactoryComponent `
            -ManifestPath $validManifestPath

        $result.ManifestPath |
            Should -Be (
                (Resolve-Path `
                    -LiteralPath $validManifestPath
                ).Path
            )
    }

    It 'throws when the manifest file does not exist' {

        $missingManifest = Join-Path `
            $TestDrive `
            'missing.psd1'

        {
            Import-ImageFactoryComponent `
                -ManifestPath $missingManifest
        } |
            Should -Throw
    }

    It 'throws when SchemaVersion is missing' {

        $invalidManifest = Join-Path `
            $TestDrive `
            'missing-schema.psd1'

@"
@{
    Component = @{
        Id = 'test-component'
    }

    Release = @{
        Version = '1.0.0'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture = 'x64'
        }
    )

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{}
}
"@ | Set-Content `
        -LiteralPath $invalidManifest `
        -Encoding UTF8

        {
            Import-ImageFactoryComponent `
                -ManifestPath $invalidManifest
        } |
            Should -Throw
    }

    It 'throws when the component id is empty' {

        $invalidManifest = Join-Path `
            $TestDrive `
            'empty-id.psd1'

@"
@{
    SchemaVersion = '1.0'

    Component = @{
        Id = ''
    }

    Release = @{
        Version = '1.0.0'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture = 'x64'
        }
    )

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{}
}
"@ | Set-Content `
        -LiteralPath $invalidManifest `
        -Encoding UTF8

        {
            Import-ImageFactoryComponent `
                -ManifestPath $invalidManifest
        } |
            Should -Throw
    }

    It 'throws when the release version is empty' {

        $invalidManifest = Join-Path `
            $TestDrive `
            'empty-version.psd1'

@"
@{
    SchemaVersion = '1.0'

    Component = @{
        Id = 'test-component'
    }

    Release = @{
        Version = ''
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture = 'x64'
        }
    )

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{}
}
"@ | Set-Content `
        -LiteralPath $invalidManifest `
        -Encoding UTF8

        {
            Import-ImageFactoryComponent `
                -ManifestPath $invalidManifest
        } |
            Should -Throw
    }

    It 'throws when SupportedPlatforms is empty' {

        $invalidManifest = Join-Path `
            $TestDrive `
            'empty-platforms.psd1'

@"
@{
    SchemaVersion = '1.0'

    Component = @{
        Id = 'test-component'
    }

    Release = @{
        Version = '1.0.0'
    }

    SupportedPlatforms = @()

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{}
}
"@ | Set-Content `
        -LiteralPath $invalidManifest `
        -Encoding UTF8

        {
            Import-ImageFactoryComponent `
                -ManifestPath $invalidManifest
        } |
            Should -Throw
    }

    It 'throws when an install script entry is missing' {

        $invalidManifest = Join-Path `
            $TestDrive `
            'missing-install-script.psd1'

@"
@{
    SchemaVersion = '1.0'

    Component = @{
        Id = 'test-component'
    }

    Release = @{
        Version = '1.0.0'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture = 'x64'
        }
    )

    Scripts = @{
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{}
}
"@ | Set-Content `
        -LiteralPath $invalidManifest `
        -Encoding UTF8

        {
            Import-ImageFactoryComponent `
                -ManifestPath $invalidManifest
        } |
            Should -Throw
    }
}