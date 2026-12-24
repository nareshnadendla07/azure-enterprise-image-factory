@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'install-office-files-config'
        DisplayName = 'Microsoft Office 2016 for Nuix'
        Publisher   = 'Microsoft'
        Category    = 'Productivity'
        Description = 'Installs the approved offline Microsoft Office 2016 package used by the Nuix environment.'
    }

    Release = @{
        Version = '2016'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Dependencies = @()

    Package = @{
        SourceType  = 'AzureStorage'
        Container   = 'installers'
        BlobName    = 'Office2016.zip'
        PackageType = 'zip'
    }

    Installation = @{
        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\office-2016-nuix'
        )

        ExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\office-2016-nuix\Extracted'

        SetupRelativePath = (
            'Office2016\setup.exe'
        )

        MspRelativePath = (
            'Office2016\updates\NuixOfflineOffice2016.msp'
        )

        InstallArguments = @(
            '/adminfile'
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
        ExpectedProducts = @(
            'Microsoft Office'
            'Microsoft Word'
            'Microsoft Excel'
            'Microsoft PowerPoint'
        )

        ExpectedExecutables = @(
            'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
            'C:\Program Files\Microsoft Office\root\Office16\EXCEL.EXE'
            'C:\Program Files\Microsoft Office\root\Office16\POWERPNT.EXE'
        )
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

