@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'python-3-14'
        DisplayName = 'Python 3.14'
        Publisher   = 'Python Software Foundation'
        Category    = 'Development'
        Description = 'Installs and validates the approved system-wide Python 3.14 runtime for Windows.'
    }

    Release = @{
        Version        = '3.14.2'
        MinimumVersion = '3.14.2'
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
        BlobName          = 'python-3.14.2-amd64.exe'
        ExpectedPublisher = 'Python Software Foundation'
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Python314'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\python-3-14'

        InstallArguments = @(
            '/quiet'
            'InstallAllUsers=1'
            'InstallLauncherAllUsers=1'
            'PrependPath=1'
            'Include_test=0'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            3010
        )
    }

    Validation = @{
        ExpectedExecutable = 'python.exe'
        ExpectedPublisher  = 'Python Software Foundation'
        MinimumVersion     = '3.14.2'
        RequireSignature   = $true
        RequirePip         = $true
        RequireLauncher    = $true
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

