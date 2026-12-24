[CmdletBinding()]
param([string]$ManifestPath = (Join-Path $PSScriptRoot 'component.psd1'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ImageFactory.Component -ErrorAction Stop
try {
    $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath
    $version = [string]$component.Release.Version
    $directory = [string]$component.Installation.InstallDirectory
    if ($version -notmatch '\A\d+\.\d+\.\d+\z') { throw 'Set the exact VS Code release version.' }
    if ($directory -notmatch '\A[A-Za-z]:\\[^<>:"|?*\x00-\x1F]+\z' -or [IO.Path]::GetFullPath($directory).Length -le 3) { throw 'VS Code InstallDirectory must be a non-root, fully qualified local path.' }
    $directory = [IO.Path]::GetFullPath($directory)
    $exe = Join-Path $directory 'Code.exe'
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "VS Code executable not found: $exe" }
    $info = (Get-Item -LiteralPath $exe -ErrorAction Stop).VersionInfo
    if ($info.ProductName -ne 'Visual Studio Code' -or $info.ProductVersion -ne $version) { throw 'VS Code product name or version does not match the manifest.' }
    Write-ImageFactoryLog -Level INFO -Message "VS Code $version validated."
    exit 0
} catch {
    Write-ImageFactoryLog -Level ERROR -Message $_.Exception.Message
    exit 1
}
