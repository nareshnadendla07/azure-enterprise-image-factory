# VS Code system setup

This component expects an approved x64 VS Code Windows system-setup EXE (Inno Setup). Verify the package architecture and system scope before deployment; the scripts do not independently verify those properties.

Set `Release.Version` to the exact three-part ProductVersion of Code.exe. The placeholder version and blank package values fail closed.

For Azure Storage, set `Package.SourceType` to `AzureStorage`, provide the storage account and container, a simple flat EXE `BlobName`, and its approved `Sha256`. For S3, set `Package.SourceType` to `S3` and provide `BucketName`, opaque `Key`, `Region`, a separate safe flat EXE `FileName`, and its approved `Sha256`. S3 requires AWS.Tools.S3 and read credentials through the AWS credential chain. S3 retrieval has only been tested with mocks, not a live download.

Installation and working directories must be non-root, fully qualified local paths. Installation requires an administrator and runs the approved EXE silently, then checks Code.exe product and version metadata. Uninstall uses the Inno uninstaller under the configured install directory.

The Pester tests mock retrieval, process execution and metadata. No live system install, uninstall or image build has been verified. Test the approved package and lifecycle in a disposable image before deployment.