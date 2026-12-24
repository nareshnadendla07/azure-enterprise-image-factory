@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'avd-configuration-package'
        DisplayName = 'AVD Configuration Package'
        Publisher   = 'Microsoft'
        Category    = 'AVD'
        Description = 'Downloads, validates, stages, extracts and removes the approved offline Azure Virtual Desktop configuration package.'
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
        BlobName    = 'Configuration.zip'
        PackageType = 'zip'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\avd-configuration-package'

        ExtractedDirectory = 'C:\ProgramData\ImageFactory\Installers\avd-configuration-package\Extracted'
    }

    Validation = @{
        RequireValidSignature  = $false
        ExpectedPublisher      = ''
        RequiredArchiveFiles   = @()
        RequiredExtractedFiles = @()
    }

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Extract   = 'extract.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateBeforeInstall = $true
        ValidateAfterInstall  = $true

        # The ZIP is intentionally staged for extract.ps1.
        CleanupPackage = $false

        FailOnMissingHash = $true
    }
}

