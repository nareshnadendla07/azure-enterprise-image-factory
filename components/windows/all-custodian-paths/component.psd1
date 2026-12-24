@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'all-custodian-paths'
        DisplayName = 'All Custodian Paths'
        Publisher   = 'Internal'
        Category    = 'Utilities'
        Description = 'Installs and validates the approved All Custodian Paths portable Windows application.'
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
        SourceType = 'AzureStorage'
        Container  = 'installers'
        BlobName   = 'AllCustodianPaths.zip'
        PackageType = 'zip'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\AllCustodianPaths'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\all-custodian-paths'

        ExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\all-custodian-paths\Extracted'

        ExecutableName = 'AllCustodianPaths.exe'

        ShortcutPath = 'C:\Users\Public\Desktop\AllCustodianPaths.lnk'
    }

    Validation = @{
        MinimumVersion        = ''
        ExpectedPublisher     = ''
        RequireValidSignature = $false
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
    }
}

