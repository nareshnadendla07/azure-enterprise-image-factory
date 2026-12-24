@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'az-copy'
        DisplayName = 'Microsoft AzCopy'
        Publisher   = 'Microsoft Corporation'
        Category    = 'File Transfer'
        Description = 'Installs the approved Microsoft AzCopy executable for secure high-performance data transfer to and from Azure Storage.'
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
        SourceType        = 'AzureStorage'
        Container         = 'installers'
        BlobName          = 'azcopy.exe'
        ExpectedPublisher = 'Microsoft Corporation'
        PackageType       = 'Executable'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\AzCopy'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\az-copy'
    }

    Validation = @{
        ExpectedExecutable = 'azcopy.exe'
        ExpectedPublisher  = 'Microsoft Corporation'
        MinimumVersion     = ''
        RequireSignature   = $true
        RequireMachinePath = $true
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

