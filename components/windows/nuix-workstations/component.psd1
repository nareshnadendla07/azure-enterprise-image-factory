@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'nuix-workstations'
        DisplayName = 'Nuix Workstations'
        Publisher   = 'Nuix'
        Category    = 'eDiscovery'
        Description = 'Installs and validates the approved Nuix workstation versions and Nuix Engine distribution.'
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

    Packages = @{
        Nuix100 = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'nuix-amd64-10.0.0.126.msi'
            ExpectedPublisher = 'Nuix'
            InstallerType     = 'msi'
        }

        Nuix910 = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'nuix-amd64-9.10.33.1749.msi'
            ExpectedPublisher = 'Nuix'
            InstallerType     = 'msi'
        }

        Nuix980 = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'nuix-amd64-9.8.15.741.msi'
            ExpectedPublisher = 'Nuix'
            InstallerType     = 'msi'
        }

        Nuix960 = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'nuix-amd64-9.6.22.1045.msi'
            ExpectedPublisher = 'Nuix'
            InstallerType     = 'msi'
        }

        Engine910 = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'engine-dist-win32-amd64-9.10.33.1749.zip'
            PackageType = 'zip'
        }
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\nuix-workstations'

        EngineDirectory = 'C:\Program Files\Nuix\Nuix Engine'

        MsiLogDirectory = 'C:\ProgramData\ImageFactory\Logs'

        Workstations = @(
            @{
                Id               = 'Nuix100'
                DisplayName      = 'Nuix 10.0'
                MinimumVersion   = '10.0.0.126'
                InstallDirectory = 'C:\Program Files\Nuix\Nuix 10.0'
            }

            @{
                Id               = 'Nuix910'
                DisplayName      = 'Nuix 9.10'
                MinimumVersion   = '9.10.33.1749'
                InstallDirectory = 'C:\Program Files\Nuix\Nuix 9.10'
            }

            @{
                Id               = 'Nuix980'
                DisplayName      = 'Nuix 9.8'
                MinimumVersion   = '9.8.15.741'
                InstallDirectory = 'C:\Program Files\Nuix\Nuix 9.80'
            }

            @{
                Id               = 'Nuix960'
                DisplayName      = 'Nuix 9.6'
                MinimumVersion   = '9.6.22.1045'
                InstallDirectory = 'C:\Program Files\Nuix\Nuix 9.60'
            }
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
        EngineRequired = $true

        EngineRequiredFiles = @()

        ExpectedProductPattern = 'Nuix'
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

        # Multiple approved Nuix versions are intentionally installed.
        AllowSideBySide = $true
    }
}

