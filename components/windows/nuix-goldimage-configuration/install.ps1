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
    [ValidateNotNullOrEmpty()]
    [string]$KeyVaultName = $env:KEYVAULTNAME,

    [Parameter()]
    [string]$ManagedIdentityClientId,

    [Parameter()]
    [switch]$KeepInstallationFiles
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent `
        -ManifestPath $ManifestPath

    Write-ImageFactoryLog `
        -Level INFO `
        -Message 'Starting Nuix gold image configuration.'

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
                -Message 'Nuix gold image configuration is already compliant.'

            exit 0
        }
    }

    if ([string]::IsNullOrWhiteSpace($StorageAccountName)) {
        throw 'Storage account name was not supplied.'
    }

    if ($component.Behaviour.FailOnMissingHash) {
        foreach ($name in $component.Packages.Keys) {
            if ([string]::IsNullOrWhiteSpace(
                [string]$component.Packages[$name].Sha256
            )) {
                throw "Approved SHA-256 is missing for '$name'."
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($ManagedIdentityClientId)) {
        Connect-ImageFactoryAzure | Out-Null
    }
    else {
        Connect-ImageFactoryAzure `
            -AccountId $ManagedIdentityClientId |
        Out-Null
    }

    #
    # Download every approved artifact.
    #
    $artifacts = @{}

    foreach ($name in $component.Packages.Keys) {
        $package = $component.Packages[$name]

        $parameters = @{
            StorageAccountName   = $StorageAccountName
            ContainerName        = $package.Container
            BlobName             = $package.BlobName
            DestinationDirectory = $component.Installation.WorkingDirectory
            ExpectedSha256       = $package.Sha256
            Force                = $true
        }

        if (
            $package.ContainsKey('ExpectedPublisher') -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$package.ExpectedPublisher
            )
        ) {
            $parameters.ExpectedPublisher = $package.ExpectedPublisher
        }

        $artifacts[$name] = Get-ImageFactoryArtifact @parameters
    }

    #
    # ProgramData Nuix profiles.
    #
    $programDataTemp = Join-Path `
        $component.Installation.WorkingDirectory `
        'NuixProgramData'

    if (Test-Path -LiteralPath $programDataTemp) {
        Remove-Item $programDataTemp -Recurse -Force
    }

    Expand-Archive `
        -LiteralPath $artifacts.NuixProgramData.LocalPath `
        -DestinationPath $programDataTemp `
        -Force

    $nestedProgramData = Join-Path `
        $programDataTemp `
        '3 Nuix ProgramData'

    $programDataSource = if (
        Test-Path -LiteralPath $nestedProgramData
    ) {
        $nestedProgramData
    }
    else {
        $programDataTemp
    }

    New-Item `
        -Path $component.Installation.NuixProgramDataDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Copy-Item `
        -Path (Join-Path $programDataSource '*') `
        -Destination $component.Installation.NuixProgramDataDirectory `
        -Recurse `
        -Force

    #
    # OCR.
    #
    $ocrResult = Invoke-ImageFactoryMsiInstall `
        -Path $artifacts.OcrAddon.LocalPath `
        -ArgumentList @() `
        -LogPath (
            Join-Path `
                $component.Installation.MsiLogDirectory `
                'nuix-ocr-install.log'
        ) `
        -SuccessExitCodes $component.Installation.SuccessExitCodes `
        -RebootExitCodes $component.Installation.RebootExitCodes

    #
    # FFmpeg binaries.
    #
    foreach ($destination in $component.Installation.FfmpegDestinations) {
        if (-not (Test-Path -LiteralPath $destination -PathType Container)) {
            throw (
                "Nuix bin directory does not exist: '$destination'."
            )
        }

        foreach ($artifactName in @(
            'Ffmpeg'
            'Ffplay'
            'Ffprobe'
        )) {
            Copy-Item `
                -LiteralPath $artifacts[$artifactName].LocalPath `
                -Destination $destination `
                -Force
        }
    }

    #
    # Public Desktop launchers.
    #
    Expand-Archive `
        -LiteralPath $artifacts.BatchFiles.LocalPath `
        -DestinationPath $component.Installation.PublicDesktop `
        -Force

    #
    # D: directories.
    #
    foreach ($directory in $component.Installation.DataDirectories) {
        New-Item `
            -Path $directory `
            -ItemType Directory `
            -Force |
        Out-Null
    }

    #
    # Nuix Engine.
    #
    $engineDirectory = $component.Installation.NuixEngineDirectory

    New-Item `
        -Path $engineDirectory `
        -ItemType Directory `
        -Force |
    Out-Null

    Expand-Archive `
        -LiteralPath $artifacts.NuixEngine.LocalPath `
        -DestinationPath $engineDirectory `
        -Force

    #
    # Nuix Automate Single Server.
    #
    if ([string]::IsNullOrWhiteSpace($KeyVaultName)) {
        throw 'Key Vault name is required for Nuix Automate installation.'
    }

    $credentialText = Get-AzKeyVaultSecret `
        -VaultName $KeyVaultName `
        -Name $component.Automate.CredentialSecretName `
        -AsPlainText `
        -ErrorAction Stop

    if ([string]::IsNullOrWhiteSpace($credentialText)) {
        throw 'Nuix Automate installer credential is empty.'
    }

    #
    # Recommended Key Vault value format:
    # username|password
    #
    $credentialParts = $credentialText.Split('|', 2)

    if ($credentialParts.Count -ne 2) {
        throw (
            'Nuix Automate credential secret is not in expected ' +
            'username|password format.'
        )
    }

    try {
        $automateResult = Invoke-ImageFactoryMsiInstall `
            -Path $artifacts.NuixAutomate.LocalPath `
            -ArgumentList @(
                "USERNAME=$($credentialParts[0])"
                "PASSWORD=$($credentialParts[1])"
            ) `
            -LogPath (
                Join-Path `
                    $component.Installation.MsiLogDirectory `
                    'nuix-automate-install.log'
            ) `
            -SuccessExitCodes $component.Installation.SuccessExitCodes `
            -RebootExitCodes $component.Installation.RebootExitCodes
    }
    finally {
        $credentialText = $null
        $credentialParts = $null
    }

    #
    # Scheduler configuration.
    #
    $configDestination = (
        $component.Installation.AutomateConfigDestination
    )

    New-Item `
        -Path (Split-Path $configDestination -Parent) `
        -ItemType Directory `
        -Force |
    Out-Null

    Copy-Item `
        -LiteralPath $artifacts.AutomateConfig.LocalPath `
        -Destination $configDestination `
        -Force

    #
    # Configure services to gMSA and start.
    #
    foreach ($serviceName in $component.Automate.Services) {
        $service = Get-CimInstance `
            -ClassName Win32_Service `
            -Filter "Name='$serviceName'" `
            -ErrorAction Stop

        $changeResult = Invoke-CimMethod `
            -InputObject $service `
            -MethodName Change `
            -Arguments @{
                StartName     = $component.Automate.GmsaAccount
                StartPassword = $null
            } `
            -ErrorAction Stop

        if ($changeResult.ReturnValue -ne 0) {
            throw (
                "Failed to configure '$serviceName' with gMSA. " +
                "Return code: $($changeResult.ReturnValue)."
            )
        }

        Start-Service `
            -Name $serviceName `
            -ErrorAction Stop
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

    if (
        $ocrResult.RebootRequired -or
        $automateResult.RebootRequired
    ) {
        exit 3010
    }

    exit 0
}
catch {
    Write-ImageFactoryLog `
        -Level ERROR `
        -Message (
            'Nuix gold image configuration failed. ' +
            $_.Exception.Message
        )

    exit 1
}