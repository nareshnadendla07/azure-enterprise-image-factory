[CmdletBinding()]
param([string]$ManifestPath = (Join-Path $PSScriptRoot 'component.psd1'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ImageFactory.Component -ErrorAction Stop
$exitCode = 1
try {
    $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath
    Assert-ImageFactoryAdministrator
    $installDir = [string]$component.Installation['InstallDirectory']
    if ($installDir -notmatch '\A[A-Za-z]:\\[^<>:"|?*\x00-\x1F]+\z' -or [IO.Path]::GetFullPath($installDir).Length -le 3) { throw 'VS Code installation directory must be a non-root, fully qualified local path.' }
    $installDir = [IO.Path]::GetFullPath($installDir)
    $uninstaller = Join-Path $installDir 'unins000.exe'
    $codeExe = Join-Path $installDir 'Code.exe'
    if (-not (Test-Path -LiteralPath $uninstaller -PathType Leaf)) { throw 'VS Code uninstaller not found.' }
    Invoke-ImageFactoryValidation -ValidationScriptPath (Join-Path $component.ManifestDirectory $component.Scripts.Validate) -Parameters @{ ManifestPath = $ManifestPath } | Out-Null
    Invoke-ImageFactoryProcess -FilePath $uninstaller -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') -SuccessExitCodes @(0) | Out-Null
    if (Test-Path -LiteralPath $codeExe -PathType Leaf) { throw 'VS Code executable remains after uninstall.' }
    $exitCode = 0
} catch {
    Write-ImageFactoryLog -Level ERROR -Message $_.Exception.Message
}
exit $exitCode
