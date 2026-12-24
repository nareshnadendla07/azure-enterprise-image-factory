@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'update-explorer-logon'
        DisplayName = 'Update Explorer At Logon'
        Publisher   = 'Internal'
        Category    = 'Windows Configuration'
        Description = 'Stages the approved UpdateExplorer PowerShell script and creates the managed scheduled task used to run it at logon.'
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
        BlobName    = 'UpdateExplorer.ps1'
        PackageType = 'PowerShellScript'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\update-explorer-logon'

        ScriptDirectory = 'C:\ProgramData\ImageFactory\Scripts\update-explorer-logon'

        ScriptName = 'UpdateExplorer.ps1'
    }

    ScheduledTask = @{
        Name = 'UpdateExplorerAtLogon'

        Execute = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'

        Arguments = @(
            '-NoProfile'
            '-NonInteractive'
            '-ExecutionPolicy'
            'Bypass'
        )

        Trigger = 'AtLogon'

        PrincipalGroup = 'BUILTIN\Administrators'

        RunLevel = 'Highest'

        AllowStartIfOnBatteries    = $true
        DontStopIfGoingOnBatteries = $true
        StartWhenAvailable         = $true
    }

    Validation = @{
        RequireScriptHash = $true
        RequireTask       = $true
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

