Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$publicPath  = Join-Path $PSScriptRoot 'Public'
$privatePath = Join-Path $PSScriptRoot 'Private'

#
# Load private functions first.
#
if (Test-Path -LiteralPath $privatePath -PathType Container) {

    $privateFiles = @(
        Get-ChildItem `
            -Path $privatePath `
            -Filter '*.ps1' `
            -File `
            -Recurse |
        Sort-Object FullName
    )

    foreach ($file in $privateFiles) {
        . $file.FullName
    }
}

#
# Load public functions.
#
$publicFunctions = @()

if (Test-Path -LiteralPath $publicPath -PathType Container) {

    $publicFiles = @(
        Get-ChildItem `
            -Path $publicPath `
            -Filter '*.ps1' `
            -File `
            -Recurse |
        Sort-Object FullName
    )

    foreach ($file in $publicFiles) {

        . $file.FullName

        $publicFunctions += $file.BaseName
    }
}

#
# Export public functions only.
#
Export-ModuleMember `
    -Function $publicFunctions