<#
.SYNOPSIS
Installs the approved Azure PowerShell modules.

.DESCRIPTION
Installs exact, version-pinned Azure PowerShell modules from the configured
PowerShell repository for all users.

Multiple module versions may coexist side-by-side. Compliance requires the
exact versions configured in component.psd1.

.EXITCODES
0  Installation succeeded or approved versions are already compliant.
1  Installation or validation failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    ),

    [Parameter()]
    [switch]$SkipPublisherCheck
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Azure PowerShell module installation.'

    Assert-ImageFactoryAdministrator

    $requiredModules = $component.Configuration.RequiredModules
    $repositoryName = [string]$component.Package.Repository

    if (
        $null -eq $requiredModules -or
        $requiredModules.Count -eq 0
    ) {
        throw (
            'No approved PowerShell modules are configured ' +
            'in component.psd1.'
        )
    }

    #
    # Skip when already compliant.
    #
    if ($component.Behaviour.ValidateBeforeInstall) {
        $isCompliant = Test-ImageFactoryComponentCompliance `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters @{
                ManifestPath = $ManifestPath
            }

        if ($isCompliant) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    'Approved Azure PowerShell modules are already compliant.'
                )

            exit 0
        }
    }

    #
    # TLS 1.2 for Windows PowerShell / PowerShellGet compatibility.
    #
    if (
        -not (
            [Net.ServicePointManager]::SecurityProtocol -band
            [Net.SecurityProtocolType]::Tls12
        )
    ) {
        [Net.ServicePointManager]::SecurityProtocol = (
            [Net.ServicePointManager]::SecurityProtocol -bor
            [Net.SecurityProtocolType]::Tls12
        )
    }

    #
    # Ensure NuGet package provider exists.
    #
    $minimumNuGetVersion = [version]'2.8.5.201'

    $nuget = Get-PackageProvider `
        -Name NuGet `
        -ListAvailable `
        -ErrorAction SilentlyContinue |
        Where-Object {
            [version]$_.Version -ge $minimumNuGetVersion
        } |
        Sort-Object Version -Descending |
        Select-Object -First 1

    if (-not $nuget) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message 'Installing NuGet package provider.'

        Install-PackageProvider `
            -Name NuGet `
            -MinimumVersion $minimumNuGetVersion.ToString() `
            -Scope AllUsers `
            -Force `
            -Confirm:$false `
            -ErrorAction Stop |
        Out-Null
    }

    #
    # Validate PowerShell repository.
    #
    $repository = Get-PSRepository `
        -Name $repositoryName `
        -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace(
        [string]$repository.SourceLocation
    )) {
        throw (
            "PowerShell repository '$repositoryName' does not " +
            'have a source location.'
        )
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Using PowerShell repository '$repositoryName'."
        )

    #
    # Install exact approved versions.
    #
    foreach ($moduleName in (
        $requiredModules.Keys |
            Sort-Object
    )) {
        $requiredVersion = ConvertTo-ImageFactoryVersion `
            -Value ([string]$requiredModules[$moduleName])

        $approvedModule = Get-Module `
            -ListAvailable `
            -Name $moduleName `
            -ErrorAction SilentlyContinue |
            Where-Object {
                [version]$_.Version -eq $requiredVersion
            } |
            Select-Object -First 1

        if ($approvedModule) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "'$moduleName' version '$requiredVersion' " +
                    'is already installed.'
                )

            continue
        }

        $existingVersions = @(
            Get-Module `
                -ListAvailable `
                -Name $moduleName `
                -ErrorAction SilentlyContinue |
                Select-Object `
                    -ExpandProperty Version `
                    -Unique |
                Sort-Object -Descending
        )

        if ($existingVersions.Count -gt 0) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message (
                    "Existing versions of '$moduleName': " +
                    "$($existingVersions -join ', '). " +
                    "Installing approved version '$requiredVersion'."
                )
        }

        $installParameters = @{
            Name            = [string]$moduleName
            RequiredVersion = $requiredVersion.ToString()
            Repository      = $repositoryName
            Scope           = $component.Installation.Scope
            Force           = $true
            AllowClobber    = $true
            Confirm         = $false
            ErrorAction     = 'Stop'
        }

        if (
            $SkipPublisherCheck -or
            $component.Behaviour.SkipPublisherCheck
        ) {
            $installParameters.SkipPublisherCheck = $true

            Write-ImageFactoryLog `
                -Level WARN `
                -Message (
                    "Publisher check is disabled for '$moduleName'."
                )
        }

        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Installing '$moduleName' version '$requiredVersion'."
            )

        Install-Module @installParameters

        $installedModule = Get-Module `
            -ListAvailable `
            -Name $moduleName `
            -ErrorAction SilentlyContinue |
            Where-Object {
                [version]$_.Version -eq $requiredVersion
            } |
            Select-Object -First 1

        if (-not $installedModule) {
            throw (
                "'$moduleName' installation completed, but approved " +
                "version '$requiredVersion' was not detected."
            )
        }
    }

    #
    # Remove managed modules from current session before validation.
    #
    foreach ($moduleName in $requiredModules.Keys) {
        Remove-Module `
            -Name $moduleName `
            -Force `
            -ErrorAction SilentlyContinue
    }

    #
    # Validate.
    #
    if ($component.Behaviour.ValidateAfterInstall) {
        Invoke-ImageFactoryValidation `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters @{
                ManifestPath = $ManifestPath
            } |
        Out-Null
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Azure PowerShell modules installed and validated successfully.'
        )

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Azure PowerShell module installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}