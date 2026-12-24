[CmdletBinding()]
param(
    [string]$ManifestPath = (Join-Path $PSScriptRoot 'component.psd1')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module ImageFactory.Component -ErrorAction Stop

try {
    $component = Import-ImageFactoryComponent -ManifestPath $ManifestPath
    $version = [string]$component.Release.Version
    $directory = [string]$component.Installation['InstallDirectory']
    if ($version -notmatch '^\d[\w.-]*$') { throw 'Set the full Git for Windows Release.Version.' }
    if ($directory -notmatch '\A[A-Za-z]:\\[^<>:"|?*\x00-\x1F]+\z' -or [IO.Path]::GetFullPath($directory).Length -le 3) { throw 'Git InstallDirectory must be a non-root, fully qualified local path.' }
    $directory = [IO.Path]::GetFullPath($directory)
    $exe = Join-Path $directory 'cmd\git.exe'
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "Git executable not found: $exe" }
    $output = New-TemporaryFile
    try {
        $process = Start-Process -FilePath $exe -ArgumentList '--version' -NoNewWindow -Wait -PassThru -RedirectStandardOutput $output.FullName
        if ($process.ExitCode -ne 0) { throw "git --version failed with exit code $($process.ExitCode)." }
        $reported = (Get-Content -LiteralPath $output.FullName -Raw).Trim()
        if ($reported -cne "git version $version") { throw "Unexpected Git version: $reported" }
        $process = Start-Process -FilePath $exe -ArgumentList @('version', '--build-options') -NoNewWindow -Wait -PassThru -RedirectStandardOutput $output.FullName
        if ($process.ExitCode -ne 0) { throw "Git build-options failed with exit code $($process.ExitCode)." }
        $buildOptions = Get-Content -LiteralPath $output.FullName -Raw
        if ($buildOptions -notmatch '(?m)^cpu:[ \t]*x86_64[ \t]*\r?$') { throw 'Git build is not x64.' }
    } finally {
        Remove-Item -LiteralPath $output.FullName -Force -ErrorAction SilentlyContinue
    }
    Write-ImageFactoryLog -Level INFO -Message "Git $version validated."
    exit 0
} catch {
    Write-ImageFactoryLog -Level ERROR -Message $_.Exception.Message
    exit 1
}
