@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'install-ashurst-script-config'
        DisplayName = 'Nuix Cloud Asia'
        Publisher   = 'Nuix'
        Category    = 'Nuix'
        Description = 'Installs and validates the approved Nuix Cloud Asia platform package.'
    }

    Release = @{
        Version        = '2.0.0'
        MinimumVersion = '2.0.0'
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
        BlobName          = '2.0.0/nuix-cloud-asia-2.0.0.msi'
        ExpectedPublisher = 'Nuix'
        InstallerType     = 'msi'
    }

    Installation = @{
        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\nuix-cloud-asia'
        )

        MsiLogPath = 'C:\ProgramData\ImageFactory\Logs\nuix-cloud-asia-msi-install.log'

        InstallArguments = @(
            'ENTERPRISE="CloudAsia"'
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
        ExpectedProductName = 'Nuix'
        MinimumVersion      = '2.0.0'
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

