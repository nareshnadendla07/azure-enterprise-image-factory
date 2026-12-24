@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'bulk-rename-utility'
        DisplayName = 'Bulk Rename Utility'
        Publisher   = 'TGRMN Software'
        Category    = 'File Management'
        Description = 'Installs and validates the approved Bulk Rename Utility application for advanced bulk file and folder renaming.'
    }

    Release = @{
        Version        = '3.4.4.0'
        MinimumVersion = '3.4.4.0'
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
        BlobName          = 'BRU_setup_3.4.4.0.exe'
        ExpectedPublisher = 'TGRMN Software'
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Bulk Rename Utility'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\bulk-rename-utility'

        ExecutableName = 'Bulk Rename Utility.exe'

        InstallArguments = @(
            '/VERYSILENT'
            '/SUPPRESSMSGBOXES'
            '/NORESTART'
            '/SP-'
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
        SecretName = 'BulkRenameUtilityRegistration'
    }

    Validation = @{
        ExpectedExecutable = 'Bulk Rename Utility.exe'
        ExpectedPublisher  = 'TGRMN Software'
        RequiredVersion    = '3.4.4.0'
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

