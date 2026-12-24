@{
    SchemaVersion = '1.0'

    Component = @{
        Id          = 'windows-platform-baseline'
        DisplayName = 'Windows Platform Baseline'
        Publisher   = 'Internal'
        Category    = 'Windows Configuration'
        Description = 'Applies and validates approved Windows, .NET and browser platform configuration required by enterprise applications.'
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

    Configuration = @{

        #
        # .NET Framework strong cryptography
        #
        DotNetStrongCryptography = @{
            Enabled = $true

            RegistrySettings = @(
                @{
                    Path = 'HKLM:\SOFTWARE\Microsoft\.NetFramework\v4.0.30319'

                    Name  = 'SchUseStrongCrypto'
                    Type  = 'DWord'
                    Value = 1
                }

                @{
                    Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\.NetFramework\v4.0.30319'

                    Name  = 'SchUseStrongCrypto'
                    Type  = 'DWord'
                    Value = 1
                }
            )
        }

        #
        # Browser download behaviour
        #
        BrowserDownloadPolicies = @{
            Enabled = $true

            RegistrySettings = @(
                @{
                    Product = 'Microsoft Edge'

                    Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'

                    Name  = 'PromptForDownloadLocation'
                    Type  = 'DWord'
                    Value = 1
                }

                @{
                    Product = 'Google Chrome'

                    Path = 'HKLM:\SOFTWARE\Policies\Google\Chrome'

                    Name  = 'PromptForDownloadLocation'
                    Type  = 'DWord'
                    Value = 1
                }
            )
        }
    }

    Scripts = @{
        Install   = 'install.ps1'
        Validate  = 'validate.ps1'
        Uninstall = 'uninstall.ps1'
    }

    Behaviour = @{
        ValidateBeforeInstall = $true
        ValidateAfterInstall  = $true
    }
}
