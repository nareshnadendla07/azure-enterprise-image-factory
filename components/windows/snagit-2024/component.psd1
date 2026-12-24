@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'snagit-2024'
        DisplayName = 'TechSmith Snagit 2024'
        Publisher   = 'TechSmith Corporation'
        Category    = 'Productivity'
        Description = 'Installs and validates the approved TechSmith Snagit 2024 application and Microsoft Edge WebView2 Runtime dependency.'
    }

    Release = @{
        Version = '2024'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Dependencies = @()

    Packages = @{
        WebView2 = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'MicrosoftEdgeWebView2RuntimeInstallerX64.exe'
            ExpectedPublisher = 'Microsoft Corporation'
            InstallerType     = 'exe'
        }

        Snagit = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'snagit2024.msi'
            ExpectedPublisher = 'TechSmith Corporation'
            InstallerType     = 'msi'
        }
    }

    Installation = @{
        WorkingDirectory = (
            'C:\ProgramData\ImageFactory\Installers\snagit-2024'
        )

        SnagitMsiLogPath = (
            'C:\ProgramData\ImageFactory\Logs\snagit-2024-msi.log'
        )

        WebView2Arguments = @(
            '/silent'
            '/install'
        )

        SnagitArguments = @(
            'REBOOT=ReallySuppress'
        )

        SuccessExitCodes = @(
            0
        )

        RebootExitCodes = @(
            1641
            3010
        )
    }

    Licensing = @{
        Enabled    = $true
        SecretName = 'Snagit2024LicenseKey'
        MsiProperty = 'TSC_SOFTWARE_KEY'
    }

    Validation = @{
        ExpectedProductName = 'Snagit'
        ExpectedPublisher   = 'TechSmith'
        RequireWebView2     = $true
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

