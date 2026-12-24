<#
.SYNOPSIS
Installs the approved offline Microsoft Office 2016 package.

.EXITCODES
0     Installation succeeded or Office is already compliant.
3010  Installation succeeded and reboot is required.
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

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Microsoft Office 2016 installation.'

    Assert-ImageFactoryAdministrator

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
                -Message 'Microsoft Office 2016 is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw (
            'Storage account name was not supplied.'
        )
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
        Connect-ImageFactoryAzure |
            Out-Null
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
        -Force

    $extractionDirectory = [string](
        $component.Installation.ExtractionDirectory
    )

    if (Test-Path -LiteralPath $extractionDirectory) {
        Remove-Item `
            -LiteralPath $extractionDirectory `
            -Recurse `
            -Force `
            -ErrorAction Stop
    }

    New-Item `
        -Path $extractionDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Expand-Archive `
        -LiteralPath $artifact.LocalPath `
        -DestinationPath $extractionDirectory `
        -Force `
        -ErrorAction Stop

    $setupPath = Join-Path `
        $extractionDirectory `
        $component.Installation.SetupRelativePath

    $mspPath = Join-Path `
        $extractionDirectory `
        $component.Installation.MspRelativePath

    if (-not (
        Test-Path `
            -LiteralPath $setupPath `
            -PathType Leaf
    )) {
        throw (
            "Office setup.exe was not found: '$setupPath'."
        )
    }

    if (-not (
        Test-Path `
            -LiteralPath $mspPath `
            -PathType Leaf
    )) {
        throw (
            "Office MSP file was not found: '$mspPath'."
        )
    }

    $arguments = @(
        $component.Installation.InstallArguments
        "`"$mspPath`""
    )

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Office 2016 setup.'

    $result = Invoke-ImageFactoryProcess `
        -FilePath $setupPath `
        -ArgumentList $arguments `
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
            -Parameters @{
                ManifestPath = $ManifestPath
            } |
        Out-Null
    }

    Complete-ImageFactoryComponentCleanup `
        -Component $component `
        -KeepInstallationFiles:$KeepInstallationFiles

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            'Microsoft Office 2016 installation completed successfully.'
        )

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Microsoft Office 2016 installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}