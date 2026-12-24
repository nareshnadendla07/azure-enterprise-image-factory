@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'git'
        DisplayName = 'git'
        Publisher   = ''
        Category    = ''
        Description = ''
    }

    Release = @{
        Version = 'SET_AT_DEPLOYMENT' # Exact suffix of git --version for the approved package, e.g. 2.49.0.windows.1
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Package = @{
        SourceType = 'AzureStorage'
        SelectionSources = @('AzureStorage', 'S3')
        Container  = 'installers'
        BlobName   = ''
        Sha256     = ''
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Git'
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\git'
        RebootRequired    = $false
    }

Scripts = @{
        Install = 'install.ps1'
        Validate = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateAfterInstall = $true
        CleanupPackage       = $true
    }
}
