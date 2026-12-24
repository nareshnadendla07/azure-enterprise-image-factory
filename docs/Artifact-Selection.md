# Artifact selection (preview)
The process environment variable IMAGE_FACTORY_ARTIFACT_SELECTION points to a local PowerShell data file (.psd1). It selects a version, source, object and SHA-256 together for each opted-in component. The file is data, not executable configuration.
Scope: Git and VS Code support AzureStorage or S3; 7-Zip and PuTTY support AzureStorage. Other components retain existing manifests. This does not discover latest automatically; provide an approved version, object and matching digest.
Unset the variable for manifest defaults. When set, a marked component requires an entry; invalid or mixed fields fail before mutation.
Example (replace placeholders):
```powershell
@{
  git = @{ SourceType='S3'; Version='<version>'; Sha256='<64 hex>'; BucketName='<bucket>'; Key='<key>'; Region='<region>'; FileName='<safe exe filename>' }
  vscode = @{ SourceType='AzureStorage'; Version='<version>'; Sha256='<64 hex>'; Container='<container>'; BlobName='<simple exe name>' }
  '7-zip' = @{ SourceType='AzureStorage'; Version='<numeric version>'; Sha256='<64 hex>'; Container='<container>'; BlobName='<path/to/approved.msi>' }
  putty = @{ SourceType='AzureStorage'; Version='<numeric version>'; Sha256='<64 hex>'; Container='<container>'; BlobName='path/to/approved.msi' }
}
```
Set IMAGE_FACTORY_ARTIFACT_SELECTION to the full file path in the process running the installer; the file must be accessible there.
For Azure, supply the existing StorageAccountName parameter or STORAGEACCOUNT environment variable and identity. S3 uses the existing AWS authentication path. Do not put credentials in the selection file.
Component-specific validation still applies, including full version and safe local EXE names. The digest must match the exact artifact.
For 7-Zip, the selected numeric version must be at least the manifest minimum. Validation treats it as a minimum, so an already newer installation can remain.
For PuTTY, the selected version must be numeric (2-4 components) and at least the manifest minimum. Validation uses it as a minimum for registry DisplayVersion; a newer installation can remain.

Test without cloud access: Invoke-Pester -Path ./tests/ArtifactSelection.Draft.Tests.ps1, ./tests/ArtifactSelection.Integration.Tests.ps1
7-Zip isolated tests: Invoke-Pester -Path ./tests/7Zip.AzureSelection.Tests.ps1, ./tests/7Zip.Validate.AzureSelection.Tests.ps1
PuTTY local tests (run each with Invoke-Pester -Path in a fresh NoProfile process): ./tests/Putty.ArtifactSelection.Integration.Tests.ps1, ./tests/Putty.Install.AzureSelection.Tests.ps1, ./tests/Putty.Validate.AzureSelection.Tests.ps1
PuTTY composition (run alone in a fresh NoProfile process): Invoke-Pester -Path ./tests/Putty.Composition.Isolated.ps1. It combines the real importer with pinned TestDrive installer/validator projections and mocked external operations, not a live deployment.

Artifact-Inventory.csv is a static snapshot of Package fields from 50 primary Windows manifests. It includes configuration packages and placeholders, and does not cover hardcoded paths inside scripts or establish provider support.
Install-Script-References.csv is a raw, static extension search in primary Windows install.ps1 files for .exe, .msi, .msix and .zip. It includes comments, installed paths and archive-internal names, not just downloadable objects; it omits dynamic references and other scripts. Review each hit before changing it.

## Latest among supplied candidates
For an opted-in component, an entry can use Mode = 'Latest' and Candidates = @(...) instead of a single explicit tuple. Each candidate must contain the same source-specific fields as an explicit entry: AzureStorage uses Version, Sha256, Container and BlobName; S3 uses Version, Sha256, BucketName, Key, Region and FileName.

The selector chooses the numerically highest 2-4 part version among the supplied approved tuples. It rejects malformed candidates, disabled sources, duplicate normalized versions and unexpected wrapper fields before changing the component. It does not list Azure or S3, discover new releases or verify that the supplied list is complete. Supply a trusted, matching version, object and SHA-256 for every candidate.

Each candidate also requires SourceType set to AzureStorage or S3. Example entry (replace placeholders):
```powershell
git = @{ Mode='Latest'; Candidates=@(@{ SourceType='AzureStorage'; Version='1.9'; Sha256='<64 hex>'; Container='<container>'; BlobName='old.exe' }, @{ SourceType='AzureStorage'; Version='1.10'; Sha256='<64 hex>'; Container='<container>'; BlobName='new.exe' }) }
```

Test without cloud access: Invoke-Pester -Path ./tests/ArtifactSelection.Latest.Tests.ps1, ./tests/ArtifactSelection.Latest.S3.Tests.ps1, ./tests/ArtifactSelection.Latest.Integration.Tests.ps1