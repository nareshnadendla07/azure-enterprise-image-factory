@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'windows-features'
        DisplayName = 'Windows Features'
        Publisher   = 'Microsoft'
        Category    = 'Windows Configuration'
        Description = 'Enables and validates approved Windows optional features required by the enterprise image.'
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
        SourceType  = 'None'
        PackageType = 'None'
    }

    Configuration = @{
        Features = @(
            @{
                Name          = 'NetFx3'
                DisplayName   = '.NET Framework 3.5'
                Enabled       = $true
                IncludeAllSubFeature = $true
            }
        )
    }

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateBeforeInstall = $true
        ValidateAfterInstall  = $true

        #
        # Windows features are shared platform dependencies.
        #
        AllowUninstall = $false
    }   

}
