@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'ibm-aspera-connect'
        DisplayName = 'IBM Aspera Connect'
        Publisher   = 'IBM'
        Category    = 'File Transfer'
        Description = 'Installs and validates the approved IBM Aspera Connect application and Public Desktop shortcut.'
    }

    Release = @{
        Version        = '4.2.18.918'
        MinimumVersion = '4.2.18.918'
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
        BlobName          = 'ibm-aspera-connect_4.2.18.918-HEAD_win32_AMD64.msi'
        ExpectedPublisher = 'IBM'
        InstallerType     = 'msi'
    }

    Installation = @{
        InstallDirectory = (
            'C:\Program Files\IBM\Aspera Connect'
        )

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\ibm-aspera-connect'

        ExecutableName = 'asperaconnect.exe'

        MsiLogPath = 'C:\ProgramData\ImageFactory\Logs\ibm-aspera-connect-msi.log'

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

    Shortcut = @{
        Enabled = $true

        Path = (
            'C:\Users\Public\Desktop\IBM Aspera Connect.lnk'
        )
    }

    Validation = @{
        ExpectedExecutable = 'bin\asperaconnect.exe'
        MinimumVersion     = '4.2.18.918'
        ExpectedPublisher  = 'IBM'
        RequireSignature   = $true
        RequireShortcut    = $true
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

