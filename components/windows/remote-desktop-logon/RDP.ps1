[CmdletBinding()]
param(
    [string]$MsiPath = (Join-Path $PSScriptRoot 'RemoteDesktop_1.2.6676.0_x64.msi'),
    [string]$ExpectedSha256 = ''
)
$ErrorActionPreference = 'Stop'
$minimumVersion = [version]'1.2.6676.0'
function Test-RemoteDesktopInstalled {
    $keys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
    foreach ($key in $keys) {
        foreach ($app in @(Get-ItemProperty -Path $key -ErrorAction SilentlyContinue)) {
            $v = $null
            if ($app.DisplayName -eq 'Remote Desktop' -and $app.Publisher -eq 'Microsoft Corporation' -and [version]::TryParse([string]$app.DisplayVersion, [ref]$v) -and $v -ge $minimumVersion) { return $true }
        }
    }
    return $false
}
try {
    if (Test-RemoteDesktopInstalled) { Write-Output 'Remote Desktop is already installed.'; exit 0 }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }
    if ($ExpectedSha256 -notmatch '^[0-9a-fA-F]{64}$') { throw 'Supply the approved MSI SHA-256 using -ExpectedSha256.' }
    if ($MsiPath -notmatch '^[A-Za-z]:\\' -or [IO.Path]::GetFileName($MsiPath) -ne 'RemoteDesktop_1.2.6676.0_x64.msi') { throw 'Supply the approved local x64 MSI path.' }
    $file = Get-Item -LiteralPath $MsiPath
    if ($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'The MSI must be a regular local file.' }
    $path = $file.FullName
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $ExpectedSha256) { throw 'MSI SHA-256 mismatch.' }
    $signature = Get-AuthenticodeSignature -LiteralPath $path
    if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate -or $signature.SignerCertificate.GetNameInfo([Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) -ne 'Microsoft Corporation') { throw 'MSI signature is not valid Microsoft Corporation.' }
    if (-not [Environment]::Is64BitOperatingSystem) { throw 'This MSI requires 64-bit Windows.' }
    $msiexec = Join-Path $env:SystemRoot 'System32\msiexec.exe'
    $arguments = @('/i', ('"{0}"' -f $path), '/qn', '/norestart', 'ALLUSERS=1')
    $process = Start-Process -FilePath $msiexec -ArgumentList $arguments -Wait -PassThru
    if ($process.ExitCode -notin @(0, 3010, 1641)) { throw "MSI installation failed with exit code $($process.ExitCode)." }
    if ($process.ExitCode -eq 0 -and -not (Test-RemoteDesktopInstalled)) { throw 'Installation completed but Remote Desktop validation failed.' }
    exit $process.ExitCode
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}