@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'nuix-goldimage-configuration'
        DisplayName = 'Nuix Gold Image Configuration'
        Publisher   = 'Nuix'
        Category    = 'eDiscovery'
        Description = 'Configures the approved Nuix gold image runtime including OCR, profiles, FFmpeg tools, launchers, Nuix Engine, Automate, service configuration and required data directories.'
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

    Dependencies = @(
        '7-zip'
        'nuix-workstations'
    )

    Packages = @{
        BatchFiles = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'Batchfiles.zip'
            PackageType = 'zip'
        }

        OcrAddon = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'nuix-ocr-addon-12.5.15.275.msi'
            ExpectedPublisher = 'Nuix'
            InstallerType     = 'msi'
        }

        Ffmpeg = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'ffmpeg.exe'
            PackageType = 'exe'
        }

        Ffplay = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'ffplay.exe'
            PackageType = 'exe'
        }

        Ffprobe = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'ffprobe.exe'
            PackageType = 'exe'
        }

        NuixProgramData = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = '3 Nuix ProgramData.zip'
            PackageType = 'zip'
        }

        NuixEngine = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'Nuix Engine.zip'
            PackageType = 'zip'
        }

        NuixAutomate = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'nuix-automate_8.4.12-singleserver.msi'
            ExpectedPublisher = 'Nuix'
            InstallerType     = 'msi'
        }

        AutomateConfig = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'config.yml'
            PackageType = 'configuration'
        }
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\nuix-goldimage-configuration'

        NuixProgramDataDirectory = 'C:\ProgramData\Nuix'

        NuixEngineDirectory = 'C:\Program Files\Nuix\Nuix Engine'

        OcrInstallDirectory = 'C:\Program Files\Nuix\Nuix OCR'

        PublicDesktop = 'C:\Users\Public\Desktop'

        FfmpegDestinations = @(
            'C:\Program Files\Nuix\Nuix 10.0\bin'
            'C:\Program Files\Nuix\Nuix 9.8\bin'
            'C:\Program Files\Nuix\Nuix 9.6\bin'
            'C:\Program Files\Nuix\Nuix 9.10\bin'
        )

        DataDirectories = @(
            'D:\EVIDENCE'
            'D:\NUIX'
            'D:\Automate_Logs'
        )

        AutomateConfigDestination = 'C:\ProgramData\Nuix\Automate\Scheduler\config\config.yml'

        MsiLogDirectory = 'C:\ProgramData\ImageFactory\Logs'

        SuccessExitCodes = @(0)

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Automate = @{
        CredentialSecretName = 'NuixAutomateInstallerCredential'

        GmsaAccount = 'AZURE\svg_eau_nuixaut$'

        Services = @(
            'Nuix Automate Scheduler'
            'Nuix Automate Engine Server'
        )
    }

    Validation = @{
        RequiredProgramData = $true
        RequireEngine       = $true
        RequireOcr          = $true
        RequireFfmpeg       = $true
        RequireDataFolders  = $true
        RequireServices     = $true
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

