@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'rdcman'
        DisplayName = 'Remote Desktop Connection Manager'
        Publisher   = 'Microsoft'
        Category    = 'Remote Administration'
        Description = 'Installs and validates the approved portable Remote Desktop Connection Manager application.'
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
        BlobName    = 'RDCMan.zip'
        PackageType = 'zip'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\RDCMan'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\rdcman'

        ExtractionDirectory = 'C:\ProgramData\ImageFactory\Installers\rdcman\Extracted'

        ExecutableName = 'RDCMan.exe'

        ShortcutPath = 'C:\Users\Public\Desktop\RDCMan.lnk'
    }

    Validation = @{
        ExpectedExecutable = 'RDCMan.exe'
        MinimumVersion     = ''
        ExpectedPublisher  = ''
        RequireSignature   = $false
        RequireShortcut    = $true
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

