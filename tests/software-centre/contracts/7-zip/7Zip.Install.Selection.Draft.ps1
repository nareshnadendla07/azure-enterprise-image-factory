# Unfinished draft; do not run or promote without mocked tests.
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
    [string]$StorageAccountName = $env:STORAGEACCOUNT,

    [Parameter()]
    [string]$ManagedIdentityClientId,

    [Parameter()]
    [switch]$KeepInstallationFiles
)
throw 'Unfinished draft; do not run.'

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop
$s3Stage = $null; $s3Path = $null; $s3Verified = $false; $s3Created = $false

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

    $source = [string]$component.Package['SourceType']
    if ([string]::IsNullOrWhiteSpace($source)) { $source = 'AzureStorage' }
    if ($source -notin @('AzureStorage', 'S3')) { throw 'Unsupported 7-Zip package source.' }
    if ($source -eq 'AzureStorage' -and [string]::IsNullOrWhiteSpace($StorageAccountName)) {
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

    if ($source -eq 'AzureStorage') {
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
    } else {
        $bucket = [string]$component.Package.BucketName
        $key = [string]$component.Package.Key
        $region = [string]$component.Package.Region
        $fileName = [string]$component.Package.FileName
        foreach ($value in @($bucket, $key, $region)) {
            if ([string]::IsNullOrWhiteSpace($value)) { throw 'Set the S3 bucket, key and region.' }
        }
        if ($fileName.Length -gt 120 -or $fileName -notmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\.msi\z' -or $fileName -match '\A(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|\z)') { throw '7-Zip FileName must be a safe simple MSI filename.' }
        $hash = [string]$component.Package.Sha256
        if ($hash -notmatch '\A[0-9a-fA-F]{64}\z') { throw 'Set the approved 7-Zip SHA-256.' }
        if ([string]::IsNullOrWhiteSpace([string]$component.Package.ExpectedPublisher)) { throw 'Set the expected 7-Zip publisher.' }
        $workDir = [string]$component.Installation.WorkingDirectory
        if ([string]::IsNullOrWhiteSpace($workDir)) { throw 'Set the 7-Zip working directory.' }
        New-Item -Path $workDir -ItemType Directory -Force -ErrorAction Stop | Out-Null
        $s3Stage = Join-Path $workDir ([guid]::NewGuid().ToString('N'))
        New-Item -Path $s3Stage -ItemType Directory -ErrorAction Stop | Out-Null
        $s3Created = $true
        $s3Path = Join-Path $s3Stage $fileName
        $artifact = Get-ImageFactoryS3Artifact -BucketName $bucket -Key $key -Region $region -DestinationDirectory $s3Stage -FileName $fileName -ExpectedSha256 $hash
        if ([IO.Path]::GetFullPath([string]$artifact.LocalPath) -ne [IO.Path]::GetFullPath($s3Path) -or -not (Test-Path -LiteralPath $s3Path -PathType Leaf)) { throw 'Artifact helper did not return the expected staged MSI.' }
        Assert-ImageFactorySignature -Path $s3Path -ExpectedPublisher $component.Package.ExpectedPublisher | Out-Null
        $s3Verified = $true
    }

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

    if ($source -eq 'AzureStorage') {
        Complete-ImageFactoryComponentCleanup `
            -Component $component `
            -KeepInstallationFiles:$KeepInstallationFiles
    }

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
finally {
    if ($s3Created -and (-not $s3Verified -or (-not $KeepInstallationFiles -and $component.Behaviour.CleanupPackage))) {
        try {
            if (-not [string]::IsNullOrWhiteSpace($s3Path) -and (Test-Path -LiteralPath $s3Path -PathType Leaf)) {
                Remove-Item -LiteralPath $s3Path -Force -ErrorAction Stop
            }
            if (Test-Path -LiteralPath $s3Stage -PathType Container) {
                [IO.Directory]::Delete($s3Stage, $false)
            }
        }
        catch {
            try { Write-ImageFactoryLog -Level ERROR -Message ('S3 staging cleanup failed: ' + $_.Exception.Message) }
            finally { exit 1 }
        }
    }
}
