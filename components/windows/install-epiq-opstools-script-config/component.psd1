@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'install-epiq-opstools-script-config'
        DisplayName = 'Nuix Ops Tools'
        Publisher   = 'Internal'
        Category    = 'Nuix'
        Description = 'Installs the approved Nuix operational tools into ProgramData and Program Files.'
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
        SourceType  = 'AzureStorage'
        Container   = 'installers'
        BlobName    = 'epiqepiq-nuix-opstools.zip'
        Sha256      = ''
        PackageType = 'zip'
    }

    OpsToolsPackage = @{
        SourceType  = 'AzureStorage'
        Container   = 'installers'
        BlobName    = 'epiq-nuix-opstools.zip'
        Sha256      = ''
        PackageType = 'zip'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\epiq-opstools'

        NuixExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\epiq-opstools\NuixExtracted'

        OpsToolsExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\epiq-opstools\OpsToolsExtracted'

        NuixSourceFolder = 'Nuix'

        NuixDestination = 'C:\ProgramData\Nuix'

        OpsToolsSourceFolder = 'epiq-nuix-opstools'

        OpsToolsDestination = 'C:\Program Files\epiq-nuix-opstools'
    }

    Validation = @{
        RequiredNuixFiles     = @()
        RequiredOpsToolsFiles = @()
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
