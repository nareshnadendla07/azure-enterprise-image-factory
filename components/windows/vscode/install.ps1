[CmdletBinding()]
param(
    [string]$ManifestPath = (Join-Path $PSScriptRoot 'component.psd1'),
    [string]$StorageAccountName = $env:STORAGEACCOUNT,
    [string]$ManagedIdentityClientId,
    [switch]$KeepInstallationFiles
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ImageFactory.Component -ErrorAction Stop
$exitCode = 1
$staging = $null
$stagedFile = $null
$stagingCreated = $false
$cleanup = $false
try {
    $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath
    Assert-ImageFactoryAdministrator
    $version = [string]$component.Release.Version
    $installDir = [string]$component.Installation['InstallDirectory']
    $workDir = [string]$component.Installation['WorkingDirectory']
    $blob = [string]$component.Package['BlobName']
    $container = [string]$component.Package['Container']
    $hash = [string]$component.Package['Sha256']
    if ($version -notmatch '\A\d+\.\d+\.\d+\z') { throw 'Set the exact VS Code product version in Release.Version.' }
    foreach ($path in @($installDir, $workDir)) {
        if ($path -notmatch '\A[A-Za-z]:\\[^<>:"|?*\x00-\x1F]+\z' -or [IO.Path]::GetFullPath($path).Length -le 3) { throw 'VS Code directories must be non-root, fully qualified local paths.' }
    }
    $installDir = [IO.Path]::GetFullPath($installDir)
    $workDir = [IO.Path]::GetFullPath($workDir)
    $source = [string]$component.Package['SourceType']
    if ($source -eq 'AzureStorage') {
        if ([string]::IsNullOrWhiteSpace($StorageAccountName) -or [string]::IsNullOrWhiteSpace($container)) { throw 'Set the Azure storage account and container.' }
        if ($blob -notmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\.exe\z') { throw 'VS Code BlobName must be a simple EXE filename.' }
        $fileName = $blob
    } elseif ($source -eq 'S3') {
        $bucket = [string]$component.Package['BucketName']
        $key = [string]$component.Package['Key']
        $region = [string]$component.Package['Region']
        $fileName = [string]$component.Package['FileName']
        foreach ($value in @($bucket, $key, $region)) {
            if ([string]::IsNullOrWhiteSpace($value)) { throw 'Set the S3 bucket, key and region.' }
        }
        if ($fileName.Length -gt 120 -or $fileName -notmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\.exe\z' -or $fileName -match '\A(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|\z)') { throw 'VS Code FileName must be a safe simple EXE filename.' }
    } else {
        throw 'VS Code package SourceType must be AzureStorage or S3.'
    }
    if ($hash -notmatch '\A[0-9a-fA-F]{64}\z') { throw 'Set the approved VS Code package SHA-256.' }
    $cleanup = [bool]$component.Behaviour.CleanupPackage -and -not $KeepInstallationFiles
    New-Item -Path $workDir -ItemType Directory -Force -ErrorAction Stop | Out-Null
    $staging = Join-Path $workDir ([guid]::NewGuid().ToString('N'))
    New-Item -Path $staging -ItemType Directory -ErrorAction Stop | Out-Null
    $stagingCreated = $true
    $stagedFile = Join-Path $staging $fileName
    if ($source -eq 'AzureStorage') {
        if ([string]::IsNullOrWhiteSpace($ManagedIdentityClientId)) {
            Connect-ImageFactoryAzure | Out-Null
        } else {
            Connect-ImageFactoryAzure -AccountId $ManagedIdentityClientId | Out-Null
        }
        $artifact = Get-ImageFactoryArtifact -StorageAccountName $StorageAccountName -ContainerName $container -BlobName $blob -DestinationDirectory $staging -ExpectedSha256 $hash
    } else {
        $artifact = Get-ImageFactoryS3Artifact -BucketName $bucket -Key $key -Region $region -DestinationDirectory $staging -FileName $fileName -ExpectedSha256 $hash
    }
    if ([IO.Path]::GetFullPath([string]$artifact.LocalPath) -ne [IO.Path]::GetFullPath($stagedFile) -or -not (Test-Path -LiteralPath $stagedFile -PathType Leaf)) {
        throw 'Artifact helper did not return the expected staged EXE.'
    }
    $arguments = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', '/MERGETASKS=!runcode', '/COPILOTCLI=none', ('/DIR="{0}"' -f $installDir))
    Invoke-ImageFactoryProcess -FilePath $stagedFile -ArgumentList $arguments -SuccessExitCodes @(0) | Out-Null
    Invoke-ImageFactoryValidation -ValidationScriptPath (Join-Path $component.ManifestDirectory $component.Scripts.Validate) -Parameters @{ ManifestPath = $ManifestPath } | Out-Null
    $exitCode = 0
} catch {
    Write-ImageFactoryLog -Level ERROR -Message $_.Exception.Message
} finally {
    if ($stagingCreated -and $cleanup) {
        try {
            if (Test-Path -LiteralPath $stagedFile -PathType Leaf) {
                Remove-Item -LiteralPath $stagedFile -Force -ErrorAction Stop
            }
            [IO.Directory]::Delete($staging, $false)
        } catch {
            $exitCode = 1
            Write-ImageFactoryLog -Level ERROR -Message ("Staging cleanup failed: " + $_.Exception.Message)
        }
    }
}
exit $exitCode
