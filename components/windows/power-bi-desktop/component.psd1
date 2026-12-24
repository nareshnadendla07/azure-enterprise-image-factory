@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'power-bi-desktop'
        DisplayName = 'Microsoft Power BI Desktop'
        Publisher   = 'Microsoft Corporation'
        Category    = 'Business Intelligence'
        Description = 'Installs and validates the approved Microsoft Power BI Desktop application.'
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
        BlobName          = 'PBIDesktopSetup_x64.exe'
        ExpectedPublisher = 'Microsoft Corporation'
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Microsoft Power BI Desktop'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\power-bi-desktop'

        InstallArguments = @(
            '-quiet'
            '-norestart'
            'ACCEPT_EULA=1'
            'INSTALLDESKTOPSHORTCUT=1'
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
        ExpectedProductName = 'Microsoft Power BI Desktop'
        ExpectedExecutable  = 'bin\PBIDesktop.exe'
        ExpectedPublisher   = 'Microsoft Corporation'
        MinimumVersion      = ''
        RequireSignature    = $true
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

