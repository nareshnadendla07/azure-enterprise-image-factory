@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'beyond-compare'
        DisplayName = 'Beyond Compare 5'
        Publisher   = 'Scooter Software'
        Category    = 'Utilities'
        Description = 'Installs and validates the approved Beyond Compare 5 application and licence configuration.'
    }

    Release = @{
        Version        = '5.1.6.31527'
        MinimumVersion = '5.1.6.31527'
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
        BlobName          = 'BCompare-5.1.6.31527.exe'
        ExpectedPublisher = 'Scooter Software'
        InstallerType     = 'exe'
    }

    License = @{
        SourceType = 'AzureStorage'
        Container  = 'installers'
        BlobName   = 'BC5Key.txt'
        FileName   = 'BC5Key.txt'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Beyond Compare 5'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\beyond-compare'

        ExecutableName = 'BCompare.exe'

        InstallArguments = @(
            '/SILENT'
            '/NORESTART'
            '/ALLUSERS'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            3010
        )
    }

    Validation = @{
        RequiredVersion   = '5.1.6.31527'
        ExpectedPublisher = 'Scooter Software'
        RequireSignature  = $true
        RequireContextMenu = $true
    }

    ContextMenu = @{
        RegistryPath = 'HKLM:\Software\Classes\Directory\Background\shell\BCOptions'

        Label = 'Beyond Compare Options'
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

