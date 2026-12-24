@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'install-visualstudio-pro-script-config'
        DisplayName = 'Visual Studio 2022 Professional'
        Publisher   = 'Microsoft Corporation'
        Category    = 'Development'
        Description = 'Installs and validates the approved Visual Studio 2022 Professional development environment and workloads.'
    }

    Release = @{
        Version = '2022'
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
        BlobName          = 'VisualStudioSetup.exe'
        ExpectedPublisher = 'Microsoft Corporation'
        InstallerType     = 'exe'
    }

    Installation = @{
        InstallDirectory = 'C:\Program Files\Microsoft Visual Studio\2022\Professional'

        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\visual-studio-professional'

        InstallArguments = @(
            '--quiet'
            '--wait'
            '--norestart'

            '--add'
            'Microsoft.VisualStudio.Workload.CoreEditor'

            '--add'
            'Microsoft.VisualStudio.Workload.ManagedDesktop'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Validation = @{
        ExpectedProductName = 'Visual Studio Professional 2022'

        RequiredWorkloads = @(
            'Microsoft.VisualStudio.Workload.CoreEditor'
            'Microsoft.VisualStudio.Workload.ManagedDesktop'
        )

        ExpectedExecutable = 'Common7\IDE\devenv.exe'

        ExpectedPublisher = 'Microsoft Corporation'
        RequireSignature  = $true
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

