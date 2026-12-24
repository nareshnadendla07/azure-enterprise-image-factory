@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'nuix-discover-validator'
        DisplayName = 'Nuix Discover Validator'
        Publisher   = 'Law In Order'
        Category    = 'eDiscovery'
        Description = 'Installs and validates the approved Nuix Discover Validator application from the packaged MSI.'
    }

    Release = @{
        Version        = '1.8.4'
        MinimumVersion = '1.8.4'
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
        BlobName    = 'NuixDiscoverValidator-1.8.4.zip'
        PackageType = 'zip'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\nuix-discover-validator'

        ExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\nuix-discover-validator\Extracted'

        MsiRelativePath = 'LAW-NuixDiscoverValidator-1.8.4\Lio.NuixDiscoveryValidator.msi'

        MsiLogPath = 'C:\ProgramData\ImageFactory\Logs\nuix-discover-validator-msi.log'

        InstallArguments = @(
            'ALLUSERS=1'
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
        ExpectedProductName = 'Nuix Discovery Validator'
        MinimumVersion      = '1.8.4'
        ExpectedPublisher   = 'Law In Order'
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

