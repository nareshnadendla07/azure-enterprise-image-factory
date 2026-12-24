@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'desktop-shortcuts-nuix'
        DisplayName = 'Nuix Desktop Shortcuts'
        Publisher   = 'Internal'
        Category    = 'Desktop Configuration'
        Description = 'Creates approved application, administration and Nuix shortcuts on the Windows Public Desktop.'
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
        SourceType = 'None'
        PackageType = 'None'
    }

    Installation = @{
        InstallDirectory = 'C:\Users\Public\Desktop'
    }

    Configuration = @{
        MissingRequiredTargetAction = 'Fail'
        MissingOptionalTargetAction = 'Skip'

        Shortcuts = @(
            @{
                Id               = 'task-manager'
                Name             = 'Task Manager'
                Type             = 'Create'
                Required         = $true
                Target           = 'C:\Windows\System32\Taskmgr.exe'
                Arguments        = ''
                WorkingDirectory = 'C:\Windows\System32'
                Description      = 'Windows Task Manager'
                IconLocation     = 'C:\Windows\System32\Taskmgr.exe,0'
            }

            @{
                Id       = 'agent-ransack'
                Name     = 'Agent Ransack'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Mythicsoft\Agent Ransack\AgentRansack.exe'
                    'C:\Program Files (x86)\Mythicsoft\Agent Ransack\AgentRansack.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Agent Ransack'
                IconLocation     = ''
            }

            @{
                Id       = 'powerpoint'
                Name     = 'PowerPoint'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Microsoft Office\root\Office16\POWERPNT.EXE'
                    'C:\Program Files (x86)\Microsoft Office\root\Office16\POWERPNT.EXE'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Microsoft PowerPoint'
                IconLocation     = ''
            }

            @{
                Id       = 'excel'
                Name     = 'Excel'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Microsoft Office\root\Office16\EXCEL.EXE'
                    'C:\Program Files (x86)\Microsoft Office\root\Office16\EXCEL.EXE'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Microsoft Excel'
                IconLocation     = ''
            }

            @{
                Id       = 'access'
                Name     = 'Access'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Microsoft Office\root\Office16\MSACCESS.EXE'
                    'C:\Program Files (x86)\Microsoft Office\root\Office16\MSACCESS.EXE'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Microsoft Access'
                IconLocation     = ''
            }

            @{
                Id       = 'word'
                Name     = 'Word'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
                    'C:\Program Files (x86)\Microsoft Office\root\Office16\WINWORD.EXE'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Microsoft Word'
                IconLocation     = ''
            }

            @{
                Id       = 'filezilla-pro'
                Name     = 'FileZilla Pro'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\FileZilla Pro\filezilla.exe'
                    'C:\Program Files (x86)\FileZilla Pro\filezilla.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'FileZilla Pro'
                IconLocation     = ''
            }

            @{
                Id       = 'notepad-plus-plus'
                Name     = 'Notepad++'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Notepad++\notepad++.exe'
                    'C:\Program Files (x86)\Notepad++\notepad++.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Notepad++'
                IconLocation     = ''
            }

            @{
                Id                 = 'treesize'
                Name               = 'TreeSize (Administrator)'
                Type               = 'Create'
                Required           = $true
                RunAsAdministrator = $true

                TargetCandidates = @(
                    'C:\Program Files\JAM Software\TreeSize\TreeSize.exe'
                    'C:\Program Files (x86)\JAM Software\TreeSize\TreeSize.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'TreeSize'
                IconLocation     = ''
            }

            @{
                Id       = 'treesize-renamer'
                Name     = 'TreeSize Renamer'
                Type     = 'Copy'
                Required = $true

                SourceCandidates = @(
                    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\TreeSize\TreeSize Renamer.lnk'
                )
            }

            @{
                Id       = 'treesize-duplicate-search'
                Name     = 'TreeSize Duplicate File Search (Administrator)'
                Type     = 'Copy'
                Required = $true

                SourceCandidates = @(
                    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\TreeSize\TreeSize Duplicate File Search (Administrator).lnk'
                )
            }

            @{
                Id       = 'bulk-rename-utility'
                Name     = 'Bulk Rename Utility'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Bulk Rename Utility\Bulk Rename Utility.exe'
                    'C:\Program Files (x86)\Bulk Rename Utility\Bulk Rename Utility.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Bulk Rename Utility'
                IconLocation     = ''
            }

            @{
                Id                   = 'this-pc'
                Name                 = 'This PC'
                Type                 = 'Create'
                Required             = $true
                Target               = '::{20D04FE0-3AEA-1069-A2D8-08002B30309D}'
                Arguments            = ''
                WorkingDirectory     = ''
                Description          = 'This PC'
                IconLocation         = 'imageres.dll,104'
                ValidateTargetExists = $false
            }

            @{
                Id       = 'nuix-10-processing'
                Name     = 'Nuix 10 Processing'
                Type     = 'Create'
                Enabled  = $false
                Required = $false

                TargetCandidates = @(
                    'C:\ProgramData\Nuix\Launchers\Nuix10-Processing.bat'
                )

                Arguments        = ''
                WorkingDirectory = 'C:\ProgramData\Nuix\Launchers'
                Description      = 'Launch Nuix 10 Processing'
                IconLocation     = ''
            }

            @{
                Id       = 'nuix-9-10-processing'
                Name     = 'Nuix 9.10 Processing'
                Type     = 'Create'
                Enabled  = $false
                Required = $false

                TargetCandidates = @(
                    'C:\ProgramData\Nuix\Launchers\Nuix9.10-Processing.bat'
                )

                Arguments        = ''
                WorkingDirectory = 'C:\ProgramData\Nuix\Launchers'
                Description      = 'Launch Nuix 9.10 Processing'
                IconLocation     = ''
            }

            @{
                Id       = 'nuix-9-8-processing'
                Name     = 'Nuix 9.8 Processing'
                Type     = 'Create'
                Enabled  = $false
                Required = $false

                TargetCandidates = @(
                    'C:\ProgramData\Nuix\Launchers\Nuix9.8-Processing.bat'
                )

                Arguments        = ''
                WorkingDirectory = 'C:\ProgramData\Nuix\Launchers'
                Description      = 'Launch Nuix 9.8 Processing'
                IconLocation     = ''
            }
        )
    }

    Validation = @{
        ValidateShortcutTarget = $true
        ValidateArguments      = $true
        ValidateDescription    = $true
        ValidateIcon           = $true
    }

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateBeforeInstall = $false
        ValidateAfterInstall  = $true
        CleanupPackage        = $false
    }
}
