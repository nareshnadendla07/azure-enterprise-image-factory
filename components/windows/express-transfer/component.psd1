@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'express-transfer'
        DisplayName = 'Express Transfer'
        Publisher   = ''
        Category    = 'eDiscovery'
        Description = 'Installs and validates the approved Express Transfer application.'
    }

    Release = @{
        Version        = '3.5.16'
        MinimumVersion = '3.5.16'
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
        BlobName          = 'Express Transfer Setup 3.5.16.exe'
        ExpectedPublisher = ''
        InstallerType     = 'exe'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\express-transfer'

        InstallArguments = @(
            '/verysilent'
            '/suppressmsgboxes'
            '/norestart'
            '/sp-'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            3010
        )
    }

    Validation = @{
        ExpectedProductName = 'Express Transfer'
        ExpectedExecutable  = ''
        MinimumVersion      = '3.5.16'
        ExpectedPublisher   = ''
        RequireSignature    = $false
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

