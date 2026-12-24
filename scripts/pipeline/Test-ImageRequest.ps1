[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ImageProfile,

    [Parameter(Mandatory)]
    [ValidateSet("dev", "test", "prod")]
    [string]$Environment,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ImageVersion,

    [Parameter(Mandatory)]
    [ValidateSet("australiaeast", "australiasoutheast")]
    [string]$AzureRegion,

    [Parameter(Mandatory)]
    [ValidateSet(
        "Standard_D2s_v5",
        "Standard_D4s_v5",
        "Standard_D8s_v5"
    )]
    [string]$VmSize,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ChangeReference,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$RepositoryRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-ValidationSuccess {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "##[section]PASS: $Message"
}

function Assert-SemanticVersion {
    param(
        [Parameter(Mandatory)]
        [string]$Version
    )

    if ($Version -notmatch '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$') {
        throw "Image version '$Version' is invalid. Use semantic versioning such as 1.0.0."
    }

    Write-ValidationSuccess "Semantic version is valid: $Version"
}

function Assert-ChangeReference {
    param(
        [Parameter(Mandatory)]
        [string]$Reference
    )

    if ($Reference -eq "CHG-PENDING") {
        throw "Replace CHG-PENDING with an approved change or work-item reference."
    }

    if ($Reference -notmatch '^[A-Za-z]+-[A-Za-z0-9-]+$') {
        throw "Change reference '$Reference' does not match the expected format, for example CHG-123456."
    }

    Write-ValidationSuccess "Change reference is valid: $Reference"
}

function Assert-ImageProfile {
    param(
        [Parameter(Mandatory)]
        [string]$Profile,

        [Parameter(Mandatory)]
        [string]$Root
    )

    $profilePath = Join-Path `
        -Path $Root `
        -ChildPath "image-profiles\$Profile.yml"

    if (-not (Test-Path -LiteralPath $profilePath -PathType Leaf)) {
        throw "Image profile was not found: $profilePath"
    }

    Write-ValidationSuccess "Image profile exists: $profilePath"
}

Write-Host "Validating Enterprise Image Factory request..."
Write-Host "Image profile : $ImageProfile"
Write-Host "Environment   : $Environment"
Write-Host "Image version : $ImageVersion"
Write-Host "Azure region  : $AzureRegion"
Write-Host "VM size       : $VmSize"
Write-Host "Change ref    : $ChangeReference"

Assert-SemanticVersion -Version $ImageVersion
Assert-ChangeReference -Reference $ChangeReference
Assert-ImageProfile `
    -Profile $ImageProfile `
    -Root $RepositoryRoot

Write-ValidationSuccess "Environment is approved: $Environment"
Write-ValidationSuccess "Azure region is approved: $AzureRegion"
Write-ValidationSuccess "Packer VM size is approved: $VmSize"

Write-Host "##[section]Image request validation completed successfully."