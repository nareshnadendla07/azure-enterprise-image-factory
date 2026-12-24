function Get-ImageFactoryInstalledApplication {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [switch]$ExactMatch,

        [Parameter()]
        [string[]]$ExcludeNamePattern = @()
    )

    $registryPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $entries = Get-ItemProperty `
        -Path $registryPaths `
        -ErrorAction SilentlyContinue

    foreach ($entry in $entries) {
        $displayName = [string]$entry.DisplayName

        if ([string]::IsNullOrWhiteSpace($displayName)) {
            continue
        }

        if ($ExactMatch) {
            if (-not [string]::Equals(
                $displayName,
                $Name,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                continue
            }
        }
        else {
            if ($displayName -notlike "*$Name*") {
                continue
            }
        }

        $excluded = $false

        foreach ($pattern in $ExcludeNamePattern) {
            if ($displayName -match $pattern) {
                $excluded = $true
                break
            }
        }

        if ($excluded) {
            continue
        }

        [PSCustomObject]@{
            DisplayName          = $displayName
            DisplayVersion       = [string]$entry.DisplayVersion
            Publisher            = [string]$entry.Publisher
            InstallLocation      = [string]$entry.InstallLocation
            ProductCode          = [string]$entry.PSChildName
            UninstallString      = [string]$entry.UninstallString
            QuietUninstallString = [string]$entry.QuietUninstallString
            RegistryPath         = [string]$entry.PSPath
        }
    }
}