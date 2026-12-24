@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'putty'
        DisplayName = 'PuTTY'
        Publisher   = 'Simon Tatham'
        Category    = 'Remote Access'
        Description = (
            'Installs and validates the approved PuTTY SSH and Telnet client.'
        )
    }

    Release = @{
        Version        = '0.83'
        MinimumVersion = '0.83'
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
        SelectionSources = @('AzureStorage')
        Container         = 'installers'
        BlobName          = 'putty-64bit-0.83-installer.msi'
        ExpectedPublisher = 'Simon Tatham'
        InstallerType     = 'msi'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\PuTTY'

        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\putty'
        )

        MsiLogPath = (
            'C:\ProgramData\ImageFactory\Logs\putty-msi-install.log'
        )

        InstallArguments = @()

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            1641
            3010
        )

        ShortcutPath = (
            'C:\Users\Public\Desktop\Putty.lnk'
        )
    }

    Validation = @{
        ExpectedProductName = 'PuTTY'
        ExpectedExecutable  = 'putty.exe'
        MinimumVersion      = '0.83'
        ExpectedPublisher   = 'Simon Tatham'
        RequireSignature    = $true
        RequireShortcut     = $true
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
