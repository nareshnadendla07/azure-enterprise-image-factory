@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = '7-zip'
        DisplayName = '7-Zip'
        Publisher   = 'Igor Pavlov'
        Category    = 'Utilities'
        Description = (
            'Installs and validates the approved 64-bit version of 7-Zip.'
        )
    }

    Release = @{
        Version        = '24.09'
        MinimumVersion = '24.09'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Package = @{
        SelectionSources = @('AzureStorage')
        SourceType        = 'AzureStorage'
        Container         = 'installers'
        BlobName          = '7z2409-x64.msi'
        ExpectedPublisher = 'Igor Pavlov'
        InstallerType     = 'msi'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\7-Zip'

        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\7zip'
        )

        MsiLogPath = (
            'C:\ProgramData\ImageFactory\Logs\7zip-msi-install.log'
        )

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
        ExecutableCandidates = @(
            'C:\Program Files\7-Zip\7z.exe'
            'C:\Program Files (x86)\7-Zip\7z.exe'
        )

        MinimumVersion    = '24.09'
        ExpectedPublisher = 'Igor Pavlov'
        RequireSignature  = $true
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
