<#
.SYNOPSIS
Installs Adobe Acrobat Pro 2020.
#>

[CmdletBinding()]
param(
    [string]$ManifestPath = (
        Join-Path $PSScriptRoot 'component.psd1'
    ),

    [string]$StorageAccountName = $env:STORAGEACCOUNT,

    [string]$KeyVaultName = $env:KEYVAULTNAME,

    [string]$SerialSecretName = 'AcrobatPro2020Serial',

    [string]$ManagedIdentityClientId,

    [switch]$KeepInstallationFiles
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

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
            exit 0
        }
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

    $sevenZipPath = 'C:\Program Files\7-Zip\7z.exe'

    if (-not (
        Test-Path -LiteralPath $sevenZipPath -PathType Leaf
    )) {
        throw 'Required 7-Zip dependency was not found.'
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

    Invoke-ImageFactoryProcess `
        -FilePath $sevenZipPath `
        -ArgumentList @(
            'x'
            $artifact.LocalPath
            "-o$($component.Installation.ExtractionDirectory)"
            '-y'
        ) `
        -SuccessExitCodes @(0) |
    Out-Null

    $setupPath = Join-Path `
        $component.Installation.ExtractionDirectory `
        $component.Package.SetupRelativePath

    if (-not (
        Test-Path -LiteralPath $setupPath -PathType Leaf
    )) {
        throw "Adobe Setup.exe was not found at '$setupPath'."
    }

    $serialNumber = Get-AzKeyVaultSecret `
        -VaultName $KeyVaultName `
        -Name $SerialSecretName `
        -AsPlainText `
        -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace($serialNumber)) {
        throw 'Adobe serial secret is empty.'
    }

    $arguments = @(
        $component.Installation.InstallArguments
    )

    $arguments += "/serial=$serialNumber"

    try {
        $result = Invoke-ImageFactoryProcess `
            -FilePath $setupPath `
            -ArgumentList $arguments `
            -SuccessExitCodes (
                $component.Installation.SuccessExitCodes
            ) `
            -RebootExitCodes (
                $component.Installation.RebootExitCodes
            )
    }
    finally {
        $serialNumber = $null
    }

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

    if ($result.RebootRequired) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Adobe Acrobat installation failed. ' +
            $_.Exception.Message
        )

    exit 1
}