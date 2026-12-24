@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'remote-desktop'
        DisplayName = 'Microsoft Remote Desktop'
        Publisher   = 'Microsoft Corporation'
        Category    = 'Remote Access'
        Description = 'Installs and validates the approved Microsoft Remote Desktop client.'
    }

    Release = @{
        Version        = '1.2.6676.0'
        MinimumVersion = '1.2.6676.0'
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
        BlobName          = 'RemoteDesktop_1.2.6676.0_x64.msi'
        ExpectedPublisher = 'Microsoft Corporation'
        InstallerType     = 'msi'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\remote-desktop'

        MsiLogPath = 'C:\ProgramData\ImageFactory\Logs\remote-desktop-msi-install.log'

        InstallArguments = @()

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Validation = @{
        ExpectedProductName = 'Remote Desktop'
        MinimumVersion      = '1.2.6676.0'
        ExpectedPublisher   = 'Microsoft Corporation'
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

