@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'epiq-ocr-logon'
        DisplayName = 'Epiq OCR Logon Configuration'
        Publisher   = 'Internal'
        Category    = 'AVD Configuration'
        Description = 'Stages the approved regional OCR packages and scripts and creates the managed OCR installation scheduled task.'
    }

    Release = @{
        Version = '2025.01.13.1'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Dependencies = @()

    Packages = @{
        OcrAU = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'Epiq OCR 2025.01.13.1-AU-Q2.zip'
            PackageType = 'zip'
        }

        OcrUK = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'Epiq OCR 2025.01.13.1-UK-Q2.zip'
            PackageType = 'zip'
        }

        AuScript = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'eppeauavdepiqocr.ps1'
            PackageType = 'PowerShellScript'
        }

        UkScript = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'eppsgbavdepiqocr.ps1'
            PackageType = 'PowerShellScript'
        }

        ControllerScript = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'epiqocronhostname.ps1'
            PackageType = 'PowerShellScript'
        }
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\epiq-ocr-logon'

        RuntimeDirectory = 'C:\ProgramData\ImageFactory\Scripts\epiq-ocr-logon'

        ControllerScriptName = 'epiqocronhostname.ps1'
    }

    ScheduledTask = @{
        Name = 'OCRAUInstallAtLogon'

        Execute = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'

        Arguments = @(
            '-NoProfile'
            '-NonInteractive'
            '-ExecutionPolicy'
            'Bypass'
            '-WindowStyle'
            'Hidden'
        )

        Trigger = 'AtLogon'

        PrincipalGroup = 'BUILTIN\Administrators'

        RunLevel = 'Highest'

        AllowStartIfOnBatteries    = $true
        DontStopIfGoingOnBatteries = $true
        StartWhenAvailable         = $true
    }

    Validation = @{
        RequireArtifactHashes = $true
        RequireTask           = $true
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

