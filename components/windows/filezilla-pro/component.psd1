@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'filezilla-pro'
        DisplayName = 'FileZilla Pro'
        Publisher   = 'FileZilla'
        Category    = 'File Transfer'
        Description = 'Installs and configures the approved FileZilla Pro application.'
    }

    Release = @{
        Version        = '3.68.1'
        MinimumVersion = '3.68.1'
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
        BlobName          = 'FileZilla_Pro_3.68.1_win64-setup.exe'
        ExpectedPublisher = 'FileZilla'
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\FileZilla Pro'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\filezilla-pro'

        ExecutableName = 'filezilla.exe'

        InstallArguments = @(
            '/quiet'
            '/user=all'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            3010
        )
    }

    Registration = @{
        Enabled    = $true
        SecretName = 'FileZillaProRegistrationKey'
    }

    Validation = @{
        ExpectedExecutable = 'filezilla.exe'
        MinimumVersion     = '3.68.1'
        ExpectedPublisher  = 'FileZilla'
        RequireSignature   = $true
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

