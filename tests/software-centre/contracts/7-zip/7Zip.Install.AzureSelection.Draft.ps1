<#
.SYNOPSIS
Installs the approved 7-Zip component.

.EXITCODES
0     Installation succeeded or 7-Zip is already compliant.
3010  Installation succeeded and a reboot is required.
1     Installation or validation failed.
#>

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    ),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$StorageAccountName = $env:STORAGEACCOUNT,

    [Parameter()]
    [string]$ManagedIdentityClientId,

    [Parameter()]
    [switch]$KeepInstallationFiles
)

throw 'Unfinished Azure-only selection draft; do not run.'

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    # Capture the selected release and the validation inputs once.
    $selectedVersion = $null
    $validationInputs = $null
    if (-not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION) -and
        $component.Package -is [hashtable] -and
        $component.Package.ContainsKey('SelectionSources') -and
        $component.Package['SelectionSources']) {
        $selectedVersion = [string]$component.Release.Version
        function ConvertTo-7ZipComparableVersion {
            param([string]$Value)
            if ($Value -notmatch '^\d+(\.\d+){0,3}$') { throw 'Version must have one to four numeric components.' }
            $parsed = ConvertTo-ImageFactoryVersion -Value $Value
            return ('{0}.{1}.{2}.{3}' -f $parsed.Major, $parsed.Minor, [Math]::Max(0, $parsed.Build), [Math]::Max(0, $parsed.Revision))
        }
        $selectedComparable = ConvertTo-7ZipComparableVersion $selectedVersion
        $floorComparable = ConvertTo-7ZipComparableVersion ([string]$component.Validation.MinimumVersion)
        Assert-ImageFactoryMinimumVersion -Name 'Selected 7-Zip' -ActualVersion $selectedComparable -MinimumVersion $floorComparable | Out-Null
        $validationInputs = @{
            DisplayName = [string]$component.Component.DisplayName
            AllowSideBySide = [bool]$component.Behaviour.AllowSideBySide
            MinimumVersion = [string]$component.Validation.MinimumVersion
            ExecutableCandidates = @($component.Validation.ExecutableCandidates | ForEach-Object { [string]$_ })
            RequireSignature = [bool]$component.Validation.RequireSignature
            ExpectedPublisher = [string]$component.Validation.ExpectedPublisher
        }
    }
    function New-7ZipValidationParameters {
        $parameters = @{ ManifestPath = $ManifestPath }
        if ($null -ne $selectedVersion) {
            $parameters.ComponentSnapshot = [pscustomobject]@{
                Component = @{ DisplayName = $validationInputs.DisplayName }
                Behaviour = @{ AllowSideBySide = $validationInputs.AllowSideBySide }
                Validation = @{
                    MinimumVersion = $validationInputs.MinimumVersion
                    ExecutableCandidates = @($validationInputs.ExecutableCandidates | ForEach-Object { $_ })
                    RequireSignature = $validationInputs.RequireSignature
                    ExpectedPublisher = $validationInputs.ExpectedPublisher
                }
            }
            $parameters.ExpectedMinimumVersion = $selectedVersion
        }
        return $parameters
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Starting '$($component.Component.DisplayName)' " +
            "version '$($component.Release.Version)'."
        )

    Assert-ImageFactoryAdministrator

    if ($component.Behaviour.ValidateBeforeInstall) {
        $isCompliant = Test-ImageFactoryComponentCompliance `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters (New-7ZipValidationParameters)

        if ($isCompliant) {
            Write-ImageFactoryLog `
                -Level INFO `
                -Message '7-Zip is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw 'Storage account name was not supplied.'
    }

    if (
        $component.Behaviour.FailOnMissingHash -and
        [string]::IsNullOrWhiteSpace(
            [string]$component.Package['Sha256']
        )
    ) {
        throw (
            'Package SHA-256 has not been approved. ' +
            'Run Update-ImageFactoryComponentPackage first.'
        )
    }

    if ([string]::IsNullOrWhiteSpace($ManagedIdentityClientId)) {
        Connect-ImageFactoryAzure | Out-Null
    }
    else {
        Connect-ImageFactoryAzure `
            -AccountId $ManagedIdentityClientId |
        Out-Null
    }

    $artifact = Get-ImageFactoryArtifact `
        -StorageAccountName $StorageAccountName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -DestinationDirectory (
            $component.Installation.WorkingDirectory
        ) `
        -ExpectedSha256 $component.Package['Sha256'] `
        -ExpectedPublisher $component.Package.ExpectedPublisher `
        -Force

    $result = Invoke-ImageFactoryMsiInstall `
        -Path $artifact.LocalPath `
        -ArgumentList $component.Installation.InstallArguments `
        -LogPath $component.Installation.MsiLogPath `
        -SuccessExitCodes (
            $component.Installation.SuccessExitCodes
        ) `
        -RebootExitCodes (
            $component.Installation.RebootExitCodes
        )

    if ($component.Behaviour.ValidateAfterInstall) {
        Invoke-ImageFactoryValidation `
            -ValidationScriptPath (
                Join-Path `
                    $component.ManifestDirectory `
                    $component.Scripts.Validate
            ) `
            -Parameters (New-7ZipValidationParameters) |
        Out-Null
    }

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message '7-Zip installation completed successfully.'

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            '7-Zip installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}