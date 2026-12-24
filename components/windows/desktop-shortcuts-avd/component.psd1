@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'desktop-shortcuts-avd'
        DisplayName = 'AVD Desktop Shortcuts'
        Publisher   = 'Internal'
        Category    = 'Desktop Configuration'
        Description = 'Creates approved application and administration shortcuts on the Windows Public Desktop for AVD session hosts.'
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
        'snagit-2024'
        'tree-size'
        '7-zip'
        'bulk-rename-utility'
    )

    Package = @{
        SourceType  = 'None'
        PackageType = 'None'
    }

    Installation = @{
        InstallDirectory = 'C:\Users\Public\Desktop'
    }

    Configuration = @{
        Shortcuts = @(

            @{
                Id       = 'keepass'
                Name     = 'KeePass 2'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\KeePass Password Safe 2\KeePass.exe'
                    'C:\Program Files (x86)\KeePass Password Safe 2\KeePass.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'KeePass Password Safe'
                IconLocation     = ''
            }

            @{
                Id       = 'snagit'
                Name     = 'Snagit 2024'
                Type     = 'Copy'
                Required = $true

                SourceCandidates = @(
                    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\TechSmith\Snagit 2024.lnk'
                )
            }

            @{
                Id       = 'snagit-editor'
                Name     = 'Snagit 2024 Editor'
                Type     = 'Copy'
                Required = $true

                SourceCandidates = @(
                    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\TechSmith\Snagit 2024 Editor.lnk'
                )
            }

            @{
                Id       = 'relativity-staging-explorer'
                Name     = 'RelativityOne Staging Explorer'
                Type     = 'Copy'
                Required = $true

                SourceCandidates = @(
                    'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\RelativityOne Staging Explorer\RelativityOne Staging Explorer.lnk'
                )
            }

            @{
                Id       = 'word'
                Name     = 'WORD'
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
                Id       = 'powerpoint'
                Name     = 'POWERPOINT'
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
                Name     = 'EXCEL'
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
                Id       = 'visio'
                Name     = 'VISIO'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\Microsoft Office\root\Office16\VISIO.EXE'
                    'C:\Program Files (x86)\Microsoft Office\root\Office16\VISIO.EXE'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Microsoft Visio'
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
                Id       = '7zip-file-manager'
                Name     = '7zip File Manager'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\7-Zip\7zFM.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = '7-Zip File Manager'
                IconLocation     = ''
            }

            @{
                Id       = 'treesize'
                Name     = 'TreeSize(Administrator)'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\JAM Software\TreeSize\TreeSize.exe'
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
                Id       = 'powertoys'
                Name     = 'Power Toys (Preview)'
                Type     = 'Create'
                Required = $true

                TargetCandidates = @(
                    'C:\Program Files\PowerToys\PowerToys.exe'
                )

                Arguments        = ''
                WorkingDirectory = ''
                Description      = 'Microsoft PowerToys'
                IconLocation     = ''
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
                Id       = 'agent-ransack'
                Name     = 'AgentRansack'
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
