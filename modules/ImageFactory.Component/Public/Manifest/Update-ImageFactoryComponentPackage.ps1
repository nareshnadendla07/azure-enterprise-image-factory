function Update-ImageFactoryComponentPackage {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ManifestPath,

        [Parameter(Mandatory)]
        [ValidateScript({
            Test-Path -LiteralPath $_ -PathType Leaf
        })]
        [string]$PackagePath,

        [Parameter()]
        [switch]$SkipSignatureValidation
    )

    $resolvedManifestPath = (
        Resolve-Path `
            -LiteralPath $ManifestPath `
            -ErrorAction Stop
    ).Path

    $resolvedPackagePath = (
        Resolve-Path `
            -LiteralPath $PackagePath `
            -ErrorAction Stop
    ).Path

    $component = Import-PowerShellDataFile `
        -LiteralPath $resolvedManifestPath `
        -ErrorAction Stop

    if (-not $component.ContainsKey('Package')) {
        throw 'The component manifest does not contain a Package section.'
    }

    $sha256 = (
        Get-FileHash `
            -LiteralPath $resolvedPackagePath `
            -Algorithm SHA256 `
            -ErrorAction Stop
    ).Hash.ToUpperInvariant()

    if (
        -not $SkipSignatureValidation -and
        -not [string]::IsNullOrWhiteSpace(
            [string]$component.Package.ExpectedPublisher
        )
    ) {
        Assert-ImageFactorySignature `
            -Path $resolvedPackagePath `
            -ExpectedPublisher (
                $component.Package.ExpectedPublisher
            ) |
        Out-Null
    }

    $content = Get-Content `
        -LiteralPath $resolvedManifestPath `
        -Raw `
        -ErrorAction Stop

    $escapedHash = [regex]::Escape(
        [string]$component.Package.Sha256
    )

    if (
        [string]::IsNullOrWhiteSpace(
            [string]$component.Package.Sha256
        )
    ) {
        $pattern = "(?m)(^\s*Sha256\s*=\s*)''"
    }
    else {
        $pattern = (
            "(?m)(^\s*Sha256\s*=\s*)'" +
            $escapedHash +
            "'"
        )
    }

    $replacement = '${1}' + "'$sha256'"

    $updatedContent = [regex]::Replace(
        $content,
        $pattern,
        $replacement,
        1
    )

    if ($updatedContent -eq $content) {
        throw (
            'Unable to locate Package.Sha256 in the component manifest. ' +
            'Expected the property to use a single-line quoted value.'
        )
    }

    if ($PSCmdlet.ShouldProcess(
        $resolvedManifestPath,
        "Update Package.Sha256 to $sha256"
    )) {
        Set-Content `
            -LiteralPath $resolvedManifestPath `
            -Value $updatedContent `
            -Encoding UTF8 `
            -ErrorAction Stop
    }

    [PSCustomObject]@{
        ComponentId = [string]$component.Component.Id
        PackagePath = $resolvedPackagePath
        BlobName    = [System.IO.Path]::GetFileName(
            $resolvedPackagePath
        )
        Sha256      = $sha256
        ManifestPath = $resolvedManifestPath
    }
}