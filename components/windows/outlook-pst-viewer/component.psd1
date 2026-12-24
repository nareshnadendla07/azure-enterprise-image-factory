@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'outlook-pst-viewer'
        DisplayName = 'Outlook PST Viewer'
        Publisher   = ''
        Category    = 'Email Utilities'
        Description = 'Installs and validates the approved Outlook PST Viewer application.'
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
        BlobName          = 'outlook-pst-viewer.exe'
        ExpectedPublisher = ''
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = (
            'C:\Program Files\Outlook PST Viewer'
        )

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\outlook-pst-viewer'

        InstallArguments = @(
            '/verysilent'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            3010
        )

        ProcessNamesToCloseAfterInstall = @(
            'outlook-pst-viewer'
        )
    }

    Validation = @{
        ExpectedExecutable = 'outlook-pst-viewer.exe'
        ExpectedPublisher  = ''
        MinimumVersion     = ''
        RequireSignature   = $false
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

