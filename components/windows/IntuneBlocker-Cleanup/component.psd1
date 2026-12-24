@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'IntuneBlocker-Cleanup'
        DisplayName = 'IntuneBlocker-Cleanup'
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

    Behaviour = @{
        ValidateAfterInstall = $true
        CleanupPackage       = $true
    }
}
