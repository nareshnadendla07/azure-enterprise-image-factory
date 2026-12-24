@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'remote-desktop-logon'
        DisplayName = 'Remote Desktop Logon Configuration'
        Publisher   = 'Internal'
        Category    = 'AVD'
        Description = 'Stages the approved Remote Desktop logon script and creates the managed scheduled task used to run it at user logon.'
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

    Dependencies = @(
        'remote-desktop'
    )

    Package = @{
        SourceType  = 'AzureStorage'
        Container   = 'installers'
        BlobName    = 'RDP.ps1'
        PackageType = 'PowerShellScript'
    }

    Installation = @{
        WorkingDirectory = 'C:\ProgramData\ImageFactory\Installers\remote-desktop-logon'

        ScriptDirectory = 'C:\ProgramData\ImageFactory\Scripts\remote-desktop-logon'

        ScriptName = 'RDP.ps1'
    }

    ScheduledTask = @{
        Name = 'RemoteDesktopAtLogon'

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

        AllowStartIfOnBatteries     = $true
        DontStopIfGoingOnBatteries  = $true
        StartWhenAvailable          = $true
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

