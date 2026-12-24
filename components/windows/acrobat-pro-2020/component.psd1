@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'acrobat-pro-2020'
        DisplayName = 'Adobe Acrobat Pro 2020'
        Publisher   = 'Adobe Inc.'
        Category    = 'Productivity'
        Description = (
            'Installs and validates Adobe Acrobat Pro 2020.'
        )
    }

    Release = @{
        Version        = '20.0.0.0'
        MinimumVersion = '20.0.0.0'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Dependencies = @(
        '7-zip'
    )

    Package = @{
        SourceType        = 'AzureStorage'
        Container         = 'installers'
        BlobName          = 'Acrobat_2020_Web_WWMUI.exe'
        ExpectedPublisher = 'Adobe Inc.'
        InstallerType     = 'exe'
        SetupRelativePath = 'Adobe Acrobat\Setup.exe'
    }

    Installation = @{
        InstallDirectory = (
            'C:\Program Files\Adobe\Acrobat 2020'
        )

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\Adobe-Acrobat-Pro-2020'

        ExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\Adobe-Acrobat-Pro-2020\Extracted'

        InstallArguments = @(
            '/sAll'
            '/rs'
            '/rps'
            '/msi'
            'EULA_ACCEPT=YES'
        )

        SuccessExitCodes = @(0)

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Validation = @{
        ExpectedProductName = 'Adobe Acrobat 2020'

        ExecutableCandidates = @(
            'C:\Program Files\Adobe\Acrobat 2020\Acrobat\Acrobat.exe'
            'C:\Program Files (x86)\Adobe\Acrobat 2020\Acrobat\Acrobat.exe'
            'C:\Program Files\Adobe\Acrobat DC\Acrobat\Acrobat.exe'
            'C:\Program Files (x86)\Adobe\Acrobat DC\Acrobat\Acrobat.exe'
        )

        MinimumVersion    = '20.0.0.0'
        ExpectedPublisher = 'Adobe Inc.'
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

