@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'express-transfer-logon'
        DisplayName = 'Express Transfer Logon Installation'
        Publisher   = 'Internal'
        Category    = 'Application Configuration'
        Description = 'Stages the approved Express Transfer installer and logon installation script and configures the managed scheduled task.'
    }

    Release = @{
        Version = '3.5.16'
    }

    SupportedPlatforms = @(
        @{
            OperatingSystem = 'windows'
            Architecture    = 'x64'
        }
    )

    Dependencies = @()

    Packages = @{
        Installer = @{
            SourceType        = 'AzureStorage'
            Container         = 'installers'
            BlobName          = 'Express Transfer Setup 3.5.16.exe'
            ExpectedPublisher = ''
            PackageType       = 'exe'
        }

        Script = @{
            SourceType  = 'AzureStorage'
            Container   = 'installers'
            BlobName    = 'ExpressFile.ps1'
            PackageType = 'PowerShellScript'
        }
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\express-transfer-logon'

        RuntimeDirectory = 'C:\ProgramData\ImageFactory\Scripts\express-transfer-logon'

        ScriptName = 'ExpressFile.ps1'

        InstallerName = 'Express Transfer Setup 3.5.16.exe'
    }

    ScheduledTask = @{
        Name = 'ExpressFileInstallAtLogon'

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
        RequireScriptHash    = $true
        RequireInstallerHash = $true
        RequireTask          = $true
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
        # Runtime files must remain because the scheduled task
        # executes after the image has been deployed.
        #
        CleanupPackage = $true

        FailOnMissingHash = $true
    }
}

