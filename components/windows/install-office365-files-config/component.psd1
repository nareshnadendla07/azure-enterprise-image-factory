@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'install-office365-files-config'
        DisplayName = 'Microsoft Office x64'
        Publisher   = 'Microsoft'
        Category    = 'Productivity'
        Description = 'Installs the approved Microsoft Office x64 configuration using the Office Deployment Tool.'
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
        BlobName          = 'Office_Deployment_Tools_2019_-3_MLF_X22-09817.EXE'
        ExpectedPublisher = 'Microsoft Corporation'
        InstallerType     = 'exe'
    }

    Installation = @{
        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\office-odt-x64'
        )

        ExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\office-odt-x64\Extracted'

        SetupRelativePath = 'setup.exe'

        ConfigurationRelativePath = (
            'configuration-Office365-x64.xml'
        )

        ExtractionArguments = @(
            '/quiet'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Validation = @{
        ExpectedExecutables = @(
            'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
            'C:\Program Files\Microsoft Office\root\Office16\EXCEL.EXE'
            'C:\Program Files\Microsoft Office\root\Office16\POWERPNT.EXE'
        )

        RequireClickToRun = $true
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
    }
}

