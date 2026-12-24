# Git for Windows lifecycle

This component expects an approved Git for Windows x64 system-wide Inno Setup EXE. Before deployment set `Release.Version` to the exact suffix of `git --version` (for example `2.49.0.windows.1`); `SET_AT_DEPLOYMENT` is not a release.

For Azure, set `Package.SourceType` to `AzureStorage`, supply `StorageAccountName` at invocation, and set `Package.Container`, `Package.BlobName` (a simple flat EXE filename), and `Package.Sha256` (the approved artifact's 64-hex SHA-256).

For S3, set `Package.SourceType` to `S3` and supply `Package.BucketName`, `Package.Key`, `Package.Region`, `Package.FileName` (a separate safe flat EXE filename), and `Package.Sha256`. The key is opaque and is not used as the local filename. The runtime needs AWS.Tools.S3 and credentials with access to the object through the AWS credential chain. S3 retrieval and the Git branch have only been tested with mocks, not against AWS.

`Installation.InstallDirectory` and `Installation.WorkingDirectory` must be fully qualified, non-root local paths. Install requires administrator rights, stages the verified EXE in a unique subdirectory, runs it silently for all users, then validates the exact version and `cpu: x86_64`.

Uninstall first validates the configured version and architecture, then runs `unins000.exe` silently and checks that `cmd\git.exe` is absent. Tests mock retrieval and processes; no live install, uninstall, or image build has been verified.