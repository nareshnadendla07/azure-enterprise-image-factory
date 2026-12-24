@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'vscode'
        DisplayName = 'vscode'
        Publisher   = ''
        Category    = ''
        Description = ''
    }

    Release = @{
        Version = 'SET_AT_DEPLOYMENT'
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
        InstallDirectory = 'C:\Program Files\Microsoft VS Code'
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\vscode'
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
