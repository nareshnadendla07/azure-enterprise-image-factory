# Azure Enterprise Image Factory Inventory

> Component tree, dependencies and backlog updated by static review on 2026-12-24; package and generated-status rows remain the 2026-08-13 snapshot. See [Future work and test plan](#future-work-and-test-plan-2026-12-24).

## Review note — 2026-12-24
Static inventory-level review, not a line-by-line audit or runtime test. Package rows and generated status are the 2026-08-13 snapshot; component directories and declared dependencies were checked on 2026-12-24. The repository path below is from the generating machine.

Project: the README describes profile-driven Windows/AVD golden images built with Packer and PowerShell, audited and published as versioned images to Azure Compute Gallery; host maintenance is independent. The AVD Update Workarounds chat proposes a consumer-like Enterprise App Store for approved Windows/AVD applications, reusing component definitions for images, self-service and automation. Multi-cloud and cost efficiency are goals, not demonstrated implementation.

Current folder-level metadata sweep: an anchored Component.Id search matched one entry in each of 50 current component.psd1 files; the surrounding display name, publisher, category and visible description lines were reviewed alongside the snapshot rows. This is not a full audit of those manifests or lifecycle scripts. The set mixes end-user applications, runtimes and tools with machine configuration: desktop-shortcuts-* create Public Desktop links; epiq-ocr-logon, express-transfer-logon, remote-desktop-logon and update-explorer-logon describe staged scripts and managed scheduled tasks; windows-features and windows-platform-baseline describe platform changes. Nuix gold-image configuration is a broad runtime and service configuration. Treat these as distinct from self-service app candidates; descriptions state intent, not verified behavior or approval to publish.

Current searches: Id assignments were found in 50 component.psd1 files. Fourteen explicitly empty quoted Sha256 assignments occur in 13 manifests; this does not count absent fields or placeholders. The snapshot's 50 lifecycle-file sets and 67 package records are different measures, not 50 completed packages out of 67. File presence is not proof of working behavior.

An earlier literal `TODO: Implement` search matched 38 files under components/windows. Textual matches alone do not establish lifecycle status. Git and VS Code have since received lifecycle work with targeted mocked tests; recheck the current scripts and implement and test remaining stubs before claiming readiness.

A literal Sha256 search across components/windows/**/component.psd1 found 14 occurrences in 13 files, all empty assignments, including the stub components and install-epiq-opstools-script-config. The other 37 of the 50 manifests contain no literal Sha256. Separately, FailOnMissingHash is set to true in 31 manifests and referenced in 31 install.ps1 files. These are textual counts, not proof of enforcement or of every hash source; verify overlays, callers and assets before use.

desktop-shortcuts-download references office-odt-x64, not found by Quick Open; verify its source. Some TODO stubs retain copied 7zip paths. Reconcile the current tree, dependencies and hashes, implement stubs, then test install, validate and uninstall before claiming readiness.

Personas and target: The chat describes standard AVD/Windows users browsing approved applications and installing with one click without local administrator rights. IT administrators curate application versions and availability, control licensing, and need an audit of installs, upgrades, failures and removals. The proposed portal, API and trusted endpoint service reuse the component lifecycle for images and endpoints; this is a target design, not proof of implementation or deployment.

Targeted secret-handling check: a literal AsPlainText search found six install.ps1 files: acrobat-pro-2020, bulk-rename-utility, filezilla-pro, nuix-goldimage-configuration, snagit-2024 and tree-size. Some form plaintext installer arguments; Nuix also specifies an MSI log path. Review command-line and installer-log exposure and redaction before use. Actual exposure was not tested, and this search does not cover every secret path.

Validation sample: 7-zip checks version, optional signature and command output; desktop-shortcuts-download checks shortcut targets. A literal exit 0 search matched 38 validate.ps1 files, which does not establish that validation is correct.

Integrity behavior: modules/ImageFactory.Component/Public/Azure/Get-ImageFactoryArtifact.ps1 compares a downloaded file to ExpectedSha256 only when that value is nonblank; it checks a publisher only when supplied, then records a computed hash. A computed hash alone is not a comparison to an approved value. Other retrieval paths were not audited; verify enforcement for each package before use.

7-zip example: its current component.psd1 omits Package.Sha256 and sets FailOnMissingHash to true. install.ps1 checks for a missing hash under that flag before retrieval and passes the expected hash and publisher to the helper. Reconcile the package metadata and test the behavior; no installation was run.

Beyond Compare sample: component.psd1 omits Sha256 under both Package and License while Behaviour.FailOnMissingHash is true. install.ps1 checks both hashes under that flag before retrieval; validate.ps1 checks executable version and signature and calls Assert-ImageFactoryFileHash for the licence file. uninstall.ps1 requires administrator context, has a directory boundary and refuses a running process unless termination is explicitly allowed. Reconcile the metadata and test these paths, including shared-host impact; no runtime test was performed.

Remote Desktop logon sample (static): the manifest depends on remote-desktop, omits Package.Sha256 and sets FailOnMissingHash to true. On the noncompliant path, install.ps1 requires administrator context, checks the missing-hash flag before retrieval, stages the script and registers a logon task. validate.ps1 checks the staged file and selected task properties. Verify the effective identity, privileges, arguments and trigger scope in a controlled test; absent-property behavior and uninstall were not tested.

Engineering persona (AVD Update Workarounds, Enterprise App Store AI Engineering Master Prompt): principal cloud architect, senior full-stack engineer, Windows endpoint specialist, DevSecOps engineer, QA engineer and SaaS product engineer. The user requested a code-only brief with no deployment. Its proposed architecture is a React/TypeScript PWA, ASP.NET Core modular monolith, PostgreSQL and a C# Windows service with local SQLite, reusing the PowerShell lifecycle scripts. Entra is the starting identity provider, with provider-independent interfaces for future environments. This is a target, not evidence of implementation or deployment.

Publication and shared-host constraints in that brief: it describes ten self-service candidates, none approved for publication, and proposes 7-zip as the first pilot; verify the current candidate list and catalogue/schema before relying on that statement. It calls for default-deny user and device authorization, host eligibility and entitlements, signed immutable release manifests with approved hashes, no arbitrary user commands or embedded credentials, and licensing review. Pooled AVD machine-wide actions can affect other sessions; the proposed design protects active sessions and coordinates disruptive operations and reboots. These are proposed controls, not verified implementation.

Generated: 2026-08-13 16:47:57

Repository: `D:\Users\nnadendla\azure-enterprise-image-factory\azure-enterprise-image-factory`

## Generated snapshot status (2026-08-13)

| Metric | Value |
|---|---:|
| Components | 50 |
| Complete lifecycle | 50 / 50 |
| Packages | 67 |
| Missing SHA-256 | 61 |
| Invalid SHA-256 | 0 |
| Issues / TODOs | 62 |

## Component Tree

Folder-level view, checked 2026-12-24: these 50 names are sibling directories under `components/windows/`. Each has a component manifest and lifecycle script files in the snapshot; file presence does not establish working behavior. Consult the source directory for helper scripts and backups, omitted here.

7-zip, acrobat-pro-2020, all-custodian-paths, avd-configuration-package, az-modules, azcopy, azure-cli, beyond-compare, BrowserDownloadpath, bulk-rename-utility, custom, desktop-shortcuts-avd, desktop-shortcuts-download, desktop-shortcuts-forensic, desktop-shortcuts-nuix, ediscover-tech, epiq-ocr-logon, express-transfer, express-transfer-logon, filezilla-pro, fslogix, git, ibm-aspera-connect, install-ashurst-script-config, install-epiq-opstools-script-config, install-office-files-config, install-office365-files-config, install-visualstudio-pro-script-config, IntuneBlocker-Cleanup, IntuneBlocker-ServiceCheck, nuix-discover-validator, nuix-goldimage-configuration, nuix-workstations, openssl, oracle-client, outlook-pst-viewer, power-bi-desktop, powershell, putty, python-3-14, rdcman, remote-desktop, remote-desktop-logon, snagit-2024, ssms, tree-size, update-explorer-logon, vscode, windows-features, windows-platform-baseline.

## Packages

| Component | Package | Type | Blob | SHA-256 |
|---|---|---|---|---|
| 7-zip | Package | msi | 7z2409-x64.msi | Missing |
| acrobat-pro-2020 | Package | exe | Acrobat_2020_Web_WWMUI.exe | Missing |
| all-custodian-paths | Package | zip | AllCustodianPaths.zip | Missing |
| avd-configuration-package | Package | zip | Configuration.zip | Missing |
| az-copy | Package | Executable | azcopy.exe | Missing |
| az-modules | Package | PowerShellModule |  | Not required |
| azure-cli | Package |  |  | Missing |
| beyond-compare | Package | exe | BCompare-5.1.6.31527.exe | Missing |
| BrowserDownloadpath | Package |  |  | Missing |
| bulk-rename-utility | Package | exe | BRU_setup_3.4.4.0.exe | Missing |
| custom | Package |  |  | Missing |
| desktop-shortcuts-avd | Package | None |  | Not required |
| desktop-shortcuts-download | Package | None |  | Not required |
| desktop-shortcuts-forensic | Package | None |  | Not required |
| desktop-shortcuts-nuix | Package | None |  | Not required |
| edisco-tech | Package | msi | eDiscoTECH.msi | Missing |
| epiq-ocr-logon | OcrAU | zip | Epiq OCR 2025.01.13.1-AU-Q2.zip | Missing |
| epiq-ocr-logon | UkScript | PowerShellScript | eppsgbavdepiqocr.ps1 | Missing |
| epiq-ocr-logon | OcrUK | zip | Epiq OCR 2025.01.13.1-UK-Q2.zip | Missing |
| epiq-ocr-logon | ControllerScript | PowerShellScript | epiqocronhostname.ps1 | Missing |
| epiq-ocr-logon | AuScript | PowerShellScript | eppeauavdepiqocr.ps1 | Missing |
| express-transfer | Package | exe | Express Transfer Setup 3.5.16.exe | Missing |
| express-transfer-logon | Installer | exe | Express Transfer Setup 3.5.16.exe | Missing |
| express-transfer-logon | Script | PowerShellScript | ExpressFile.ps1 | Missing |
| filezilla-pro | Package | exe | FileZilla_Pro_3.68.1_win64-setup.exe | Missing |
| fslogix | Package |  |  | Missing |
| git | Package |  |  | Missing |
| ibm-aspera-connect | Package | msi | ibm-aspera-connect_4.2.18.918-HEAD_win32_AMD64.msi | Missing |
| install-ashurst-script-config | Package | msi | 2.0.0/nuix-cloud-asia-2.0.0.msi | Missing |
| install-epiq-opstools-script-config | Package | zip | epiqepiq-nuix-opstools.zip | Missing |
| install-office365-files-config | Package | exe | Office_Deployment_Tools_2019_-3_MLF_X22-09817.EXE | Missing |
| install-office-files-config | Package | zip | Office2016.zip | Missing |
| install-visualstudio-pro-script-config | Package | exe | VisualStudioSetup.exe | Missing |
| IntuneBlocker-Cleanup | Package |  |  | Missing |
| IntuneBlocker-ServiceCheck | Package |  |  | Missing |
| nuix-discover-validator | Package | zip | NuixDiscoverValidator-1.8.4.zip | Missing |
| nuix-goldimage-configuration | Ffprobe | exe | ffprobe.exe | Missing |
| nuix-goldimage-configuration | BatchFiles | zip | Batchfiles.zip | Missing |
| nuix-goldimage-configuration | OcrAddon | msi | nuix-ocr-addon-12.5.15.275.msi | Missing |
| nuix-goldimage-configuration | AutomateConfig | configuration | config.yml | Missing |
| nuix-goldimage-configuration | Ffmpeg | exe | ffmpeg.exe | Missing |
| nuix-goldimage-configuration | NuixProgramData | zip | 3 Nuix ProgramData.zip | Missing |
| nuix-goldimage-configuration | NuixEngine | zip | Nuix Engine.zip | Missing |
| nuix-goldimage-configuration | Ffplay | exe | ffplay.exe | Missing |
| nuix-goldimage-configuration | NuixAutomate | msi | nuix-automate_8.4.12-singleserver.msi | Missing |
| nuix-workstations | Nuix980 | msi | nuix-amd64-9.8.15.741.msi | Missing |
| nuix-workstations | Nuix960 | msi | nuix-amd64-9.6.22.1045.msi | Missing |
| nuix-workstations | Nuix100 | msi | nuix-amd64-10.0.0.126.msi | Missing |
| nuix-workstations | Engine910 | zip | engine-dist-win32-amd64-9.10.33.1749.zip | Missing |
| nuix-workstations | Nuix910 | msi | nuix-amd64-9.10.33.1749.msi | Missing |
| openssl | Package |  |  | Missing |
| oracle-client | Package |  |  | Missing |
| outlook-pst-viewer | Package | exe | outlook-pst-viewer.exe | Missing |
| power-bi-desktop | Package | exe | PBIDesktopSetup_x64.exe | Missing |
| powershell | Package |  |  | Missing |
| putty | Package | msi | putty-64bit-0.83-installer.msi | Missing |
| python-3-14 | Package | exe | python-3.14.2-amd64.exe | Missing |
| rdcman | Package | zip | RDCMan.zip | Missing |
| remote-desktop | Package | msi | RemoteDesktop_1.2.6676.0_x64.msi | Missing |
| remote-desktop-logon | Package | PowerShellScript | RDP.ps1 | Missing |
| snagit-2024 | Snagit | msi | snagit2024.msi | Missing |
| snagit-2024 | WebView2 | exe | MicrosoftEdgeWebView2RuntimeInstallerX64.exe | Missing |
| ssms | Package |  |  | Missing |
| tree-size | Package | exe | TreeSize-Setup.exe | Missing |
| update-explorer-logon | Package | PowerShellScript | UpdateExplorer.ps1 | Missing |
| vscode | Package |  |  | Missing |
| windows-features | Package | None |  | Not required |

## Dependencies

Non-empty `Dependencies` declarations in the current manifests, checked 2026-12-24, are listed below. Empty or absent declarations do not rule out implicit prerequisites. `office-odt-x64` is referenced by desktop-shortcuts-download but has no matching folder in this tree; verify its source and resolution before use.

| Component | Dependencies |
|---|---|
| acrobat-pro-2020 | 7-zip |
| desktop-shortcuts-avd | snagit-2024, tree-size, 7-zip, bulk-rename-utility |
| desktop-shortcuts-download | snagit-2024, tree-size, 7-zip, filezilla-pro, office-odt-x64 |
| desktop-shortcuts-forensic | snagit-2024, 7-zip, bulk-rename-utility, tree-size |
| nuix-goldimage-configuration | 7-zip, nuix-workstations |
| remote-desktop-logon | remote-desktop |

## Special Components

These counts are from the 2026-08-13 generated snapshot; recheck classifications against the current tree.

- Scheduled-task components: **4**
- Licensing/secret components: **4**
- Desktop shortcut components: **4**
- Windows/platform components: **3**
- Multi-package components: **5**

## Issues and Remaining Work

Artifact integrity: the package table is a historical snapshot, not an approved digest catalog. Reconcile every artifact, license and script with an approved version, object and independently trusted SHA-256; do not infer approval from a name or upload time. RDP.ps1 remains deferred until its trusted hash and test scope are supplied.

Lifecycle and dependencies: resolve the `office-odt-x64` reference, re-scan remaining TODOs and implement and test the outstanding install, validate and uninstall paths. Review secret handling and shared-host effects; file presence and mocked tests are not readiness evidence.

Selection and testing: Git and VS Code support Azure Storage or S3 selection; 7-Zip and PuTTY support Azure Storage. AzCopy drafts are unpromoted. Latest selects only from supplied approved candidates, not blob discovery. Extend and test coverage deliberately, rerun the full suite and use a disposable VM for approved pilot tests; no live cloud, installer or image-build test has been run here.

## Source Code Review

| Severity | Finding | Count | File |
|---|---|---:|---|
| REVIEW | Raw Get-AuthenticodeSignature | 1 | `components\windows\all-custodian-paths\validate.ps1` |

## Future work and test plan (2026-12-24)

This is a prioritized backlog, not a readiness certificate. The package and source-review rows above are historical snapshots; recheck each item against the current tree before implementing or closing it.

### Current baseline

Artifact selection is a preview: Git and VS Code support Azure Storage or S3; 7-Zip and PuTTY support Azure Storage. Other components retain their existing manifests. See docs/Artifact-Selection.md.

Latest selects only among supplied approved candidates; it does not discover blobs. Targeted mocked tests passed, but no live cloud, installer or image-build test has been run.

### Azure pilot

- [ ] Choose a non-production account, container and blob for one supported component. Supply its approved version and independently trusted SHA-256, plus a read-only identity and network reachability; do not put keys or SAS tokens in this file.
- [ ] Start with read-only access and retrieval to temporary storage. Verify the approved digest, rejection of a wrong digest and cleanup; record results without running the artifact.
- [ ] Then, with a disposable Windows VM and approved test scope, test install, validation, rerun, uninstall, failure handling and rollback for that component. Keep production and this host untouched.

### Future code TODO

- [ ] Refresh the inventory from the current tree; reconcile component IDs, dependencies, lifecycle stubs and stale hash findings before assigning work.
- [ ] Establish a trusted version/object/hash source for each asset, including RDP.ps1 and licenses. Never invent a digest or infer approval from a filename or upload time.
- [ ] Extend selection and retrieval one component at a time, with provider guards and tests for version, hash, failure and cleanup. Do not imply automatic discovery or universal provider support.
- [ ] Implement and test remaining install, validate and uninstall stubs; review paths, process invocation, secret handling and shared-host effects. Promote drafts only after isolated tests and review.
- [ ] Run the full local test suite and resolve failures; add manifest/schema checks and CI. Integrate the orchestrator and Packer only after component tests pass, then validate and finalize an isolated image.
- [ ] Connect the portal prototype to a tested backend and endpoint service, with authorization, job status and audit before enabling real actions.