@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'tree-size'
        DisplayName = 'TreeSize'
        Publisher   = 'JAM Software'
        Category    = 'Disk Management'
        Description = (
            'Installs and validates the approved TreeSize application.'
        )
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
        BlobName          = 'TreeSize-Setup.exe'
        ExpectedPublisher = 'JAM Software'
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = (
            'C:\Program Files\JAM Software\TreeSize'
        )

        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\tree-size'
        )

        ExecutableName = 'TreeSize.exe'

        InstallArguments = @(
            '/SILENT'
            '/ALLUSERS'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            3010
        )
    }

    Licensing = @{
        Enabled    = $true
        SecretName = 'TreeSizeInstallerPassword'
    }

    Validation = @{
        ExpectedExecutable = 'TreeSize.exe'
        ExpectedPublisher  = 'JAM Software'
        MinimumVersion     = ''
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
