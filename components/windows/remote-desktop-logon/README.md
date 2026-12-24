# Remote Desktop installer
`RDP.ps1` targets the existing 1.2.6676.0 x64 MSI contract. It skips installation when Remote Desktop 1.2.6676.0 or newer is already installed for the machine.
Run from an elevated PowerShell session with a locally staged, Microsoft-signed MSI and its independently approved SHA-256:
```powershell
.\RDP.ps1 -MsiPath 'C:\Packages\RemoteDesktop_1.2.6676.0_x64.msi' -ExpectedSha256 '<approved 64-character SHA-256>'
```
The default MSI path is next to the script. No MSI or hash is supplied here, and the script does not download one. It verifies the hash and signature, installs silently for all users, and returns 0 on success, 3010 when a reboot is required, 1641 when a reboot was initiated, or 1 on failure.
The existing logon task invokes the script without parameters and stages only the script. If Remote Desktop is missing, it cannot install until the MSI and approved hash are staged and the caller is configured to pass the hash. Publish the script to the configured source separately; this file alone does not change the deployed task.
Microsoft discontinued the standalone Remote Desktop client; 1.2.7391 was the last public MSI and is no longer available. See https://learn.microsoft.com/en-us/previous-versions/remote-desktop-client/whats-new-windows