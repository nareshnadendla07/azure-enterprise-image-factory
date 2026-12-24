@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'IntuneBlocker-ServiceCheck'
        DisplayName = 'IntuneBlocker-ServiceCheck'
        Publisher   = ''
        Category    = ''
        Description = ''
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

    Package = @{
        SourceType = 'AzureStorage'
        Container  = 'installers'
        BlobName   = ''
        Sha256     = ''
    }

    Installation = @{
        InstallDirectory = ''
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
