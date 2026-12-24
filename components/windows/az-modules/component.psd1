@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'az-modules'
        DisplayName = 'Azure PowerShell Modules'
        Publisher   = 'Microsoft'
        Category    = 'PowerShell'
        Description = 'Installs and validates approved, version-pinned Azure PowerShell modules for all users.'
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
        SourceType  = 'PowerShellRepository'
        Repository  = 'PSGallery'
        PackageType = 'PowerShellModule'
    }

    Configuration = @{
        RequiredModules = @{
            'Az.Accounts' = '4.2.0'
            'Az.Storage'  = '8.3.0'
        }

        RequiredCommands = @{
            'Connect-AzAccount'        = 'Az.Accounts'
            'Get-AzStorageAccount'     = 'Az.Storage'
            'New-AzStorageContext'     = 'Az.Storage'
            'Get-AzStorageBlobContent' = 'Az.Storage'
        }
    }

    Installation = @{
        Scope = 'AllUsers'

        ModulePaths = @(
            'C:\Program Files\WindowsPowerShell\Modules'
            'C:\Program Files\PowerShell\Modules'
        )
    }

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateBeforeInstall   = $true
        ValidateAfterInstall    = $true
        CleanupPackage          = $false
        AllowSideBySideVersions = $true
        SkipPublisherCheck      = $false
    }
}
