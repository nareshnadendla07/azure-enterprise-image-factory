function Get-ImageFactoryArtifact {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$StorageAccountName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ContainerName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$BlobName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$DestinationDirectory,

        [Parameter()]
        [ValidatePattern('^[A-Fa-f0-9]{64}$')]
        [string]$ExpectedSha256,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$ExpectedPublisher,

        [Parameter()]
        [switch]$Force
    )

    if (-not (
        Get-Command `
            -Name 'Get-AzStorageBlobContent' `
            -ErrorAction SilentlyContinue
    )) {
        throw (
            "Required command 'Get-AzStorageBlobContent' is unavailable. " +
            "Ensure Az.Storage is installed and imported."
        )
    }

    if (-not (
        Test-Path `
            -LiteralPath $DestinationDirectory `
            -PathType Container
    )) {
        New-Item `
            -Path $DestinationDirectory `
            -ItemType Directory `
            -Force `
            -ErrorAction Stop |
        Out-Null
    }

    $destinationPath = Join-Path `
        -Path $DestinationDirectory `
        -ChildPath $BlobName

    try {
        #
        # Create storage context using the Managed Identity
        # authenticated Azure session.
        #
        $storageContext = New-AzStorageContext `
            -StorageAccountName $StorageAccountName `
            -UseConnectedAccount `
            -ErrorAction Stop

        #
        # Download artifact.
        #
        Get-AzStorageBlobContent `
            -Container $ContainerName `
            -Blob $BlobName `
            -Destination $destinationPath `
            -Context $storageContext `
            -Force:$Force `
            -ErrorAction Stop |
        Out-Null

        #
        # Confirm download.
        #
        if (-not (
            Test-Path `
                -LiteralPath $destinationPath `
                -PathType Leaf
        )) {
            throw (
                "Artifact '$BlobName' was not downloaded to " +
                "'$destinationPath'."
            )
        }

        $file = Get-Item `
            -LiteralPath $destinationPath `
            -ErrorAction Stop

        if ($file.Length -eq 0) {
            throw "Downloaded artifact '$BlobName' is empty."
        }

        #
        # SHA-256 validation.
        #
        if (-not [string]::IsNullOrWhiteSpace($ExpectedSha256)) {
            Assert-ImageFactoryFileHash `
                -Path $destinationPath `
                -ExpectedSha256 $ExpectedSha256
        }

        #
        # Authenticode validation.
        #
        if (-not [string]::IsNullOrWhiteSpace($ExpectedPublisher)) {
            Assert-ImageFactorySignature `
                -Path $destinationPath `
                -ExpectedPublisher $ExpectedPublisher
        }

        #
        # Return useful artifact information to the caller.
        #
        [PSCustomObject]@{
            BlobName      = $BlobName
            ContainerName = $ContainerName
            LocalPath     = $destinationPath
            SizeBytes     = $file.Length
            Sha256        = (
                Get-FileHash `
                    -LiteralPath $destinationPath `
                    -Algorithm SHA256
            ).Hash
        }
    }
    catch {
        throw (
            "Failed to retrieve artifact '$BlobName' from storage account " +
            "'$StorageAccountName'. $($_.Exception.Message)"
        )
    }
}