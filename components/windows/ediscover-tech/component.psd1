@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'edisco-tech'
        DisplayName = 'eDiscoTECH'
        Publisher   = 'LAW IN ORDER'
        Category    = 'eDiscovery'
        Description = (
            'Installs and configures the approved eDiscoTECH application.'
        )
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

    Dependencies = @()

    Package = @{
        SourceType        = 'AzureStorage'
        Container         = 'installers'
        BlobName          = 'eDiscoTECH.msi'
        ExpectedPublisher = ''
        InstallerType     = 'msi'
    }

    License = @{
        SourceType = 'AzureStorage'
        Container  = 'installers'
        BlobName   = 'EDiscoTechLicence.txt'
        FileName   = 'Licence.txt'
    }

    Installation = @{
        InstallDirectory = (
            'C:\Program Files\LAW IN ORDER\eDiscoTECH'
        )

        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\edisco-tech'
        )

        MsiLogPath = (
            'C:\ProgramData\ImageFactory\Logs\edisco-tech-msi.log'
        )

        InstallArguments = @()

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Configuration = @{
        RegistryPath = 'HKLM:\Software\LawInOrder'
        RegistryName = 'eDiscoTECH'

        ServiceEndpoint = (
            'azure.ashurstsolutions.com'
        )
    }

    Validation = @{
        ExpectedExecutable = ''
        RequireLicenseFile  = $true
        RequireRegistry     = $true
    }

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateBeforeInstall = $true
        ValidateAfterInstall  = $true
        CleanupPackage        = $true
        FailOnMissingHash     = $true
        AllowDowngrade        = $false
        AllowSideBySide       = $false
    }
}
