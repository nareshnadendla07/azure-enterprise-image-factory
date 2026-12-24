# Azure Enterprise Image Factory Inventory

Generated: 2026-08-13 16:47:57

Repository: `D:\Users\nnadendla\azure-enterprise-image-factory\azure-enterprise-image-factory`

## Current Status

| Metric | Value |
|---|---:|
| Components | 50 |
| Complete lifecycle | 50 / 50 |
| Packages | 67 |
| Missing SHA-256 | 61 |
| Invalid SHA-256 | 0 |
| Issues / TODOs | 62 |

## Component Tree

```text
windows
├── 7-zip
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── acrobat-pro-2020
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164657
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── all-custodian-paths
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── avd-configuration-package
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── extract.ps1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── azcopy
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── az-modules
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── azure-cli
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── beyond-compare
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── BrowserDownloadpath
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── bulk-rename-utility
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── custom
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── desktop-shortcuts-avd
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164657
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── desktop-shortcuts-download
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── desktop-shortcuts-forensic
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── desktop-shortcuts-nuix
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── ediscover-tech
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── epiq-ocr-logon
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── express-transfer
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── express-transfer-logon
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── filezilla-pro
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── fslogix
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── git
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── ibm-aspera-connect
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── install-ashurst-script-config
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── install-epiq-opstools-script-config
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── install-office365-files-config
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── install-office-files-config
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── install-visualstudio-pro-script-config
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── IntuneBlocker-Cleanup
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── IntuneBlocker-ServiceCheck
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── nuix-discover-validator
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── nuix-goldimage-configuration
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── nuix-workstations
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── openssl
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── oracle-client
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── outlook-pst-viewer
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── power-bi-desktop
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── powershell
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── putty
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── python-3-14
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── rdcman
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── remote-desktop
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── remote-desktop-logon
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── snagit-2024
│   ├── component.psd1
│   ├── component.psd1.bak-20260813164658
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── ssms
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── tree-size
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── update-explorer-logon
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── vscode
│   ├── component.psd1
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
├── windows-features
│   ├── component.psd1
│   ├── component.psd1.bak
│   ├── install.ps1
│   ├── uninstall.ps1
│   └── validate.ps1
└── windows-platform-baseline
    ├── component.psd1
    ├── component.psd1.bak
    ├── install.ps1
    ├── uninstall.ps1
    └── validate.ps1
```

## Components

| Component | Version | Category | Packages | Install | Validate | Uninstall |
|---|---|---|---:|---|---|---|
| 7-zip | 24.09 | Utilities | 1 | True | True | True |
| acrobat-pro-2020 | 20.0.0.0 | Productivity | 1 | True | True | True |
| all-custodian-paths | 1.0.0 | Utilities | 1 | True | True | True |
| avd-configuration-package | 1.0.0 | AVD | 1 | True | True | True |
| az-copy | 1.0.0 | File Transfer | 1 | True | True | True |
| az-modules | 1.0.0 | PowerShell | 1 | True | True | True |
| azure-cli | 1.0.0 |  | 1 | True | True | True |
| beyond-compare | 5.1.6.31527 | Utilities | 1 | True | True | True |
| BrowserDownloadpath | 1.0.0 |  | 1 | True | True | True |
| bulk-rename-utility | 3.4.4.0 | File Management | 1 | True | True | True |
| custom | 1.0.0 |  | 1 | True | True | True |
| desktop-shortcuts-avd | 1.0.0 | Desktop Configuration | 1 | True | True | True |
| desktop-shortcuts-download | 1.0.0 | Desktop Configuration | 1 | True | True | True |
| desktop-shortcuts-forensic | 1.0.0 | Desktop Configuration | 1 | True | True | True |
| desktop-shortcuts-nuix | 1.0.0 | Desktop Configuration | 1 | True | True | True |
| edisco-tech | 1.0.0 | eDiscovery | 1 | True | True | True |
| epiq-ocr-logon | 2025.01.13.1 | AVD Configuration | 5 | True | True | True |
| express-transfer | 3.5.16 | eDiscovery | 1 | True | True | True |
| express-transfer-logon | 3.5.16 | Application Configuration | 2 | True | True | True |
| filezilla-pro | 3.68.1 | File Transfer | 1 | True | True | True |
| fslogix | 1.0.0 |  | 1 | True | True | True |
| git | 1.0.0 |  | 1 | True | True | True |
| ibm-aspera-connect | 4.2.18.918 | File Transfer | 1 | True | True | True |
| install-ashurst-script-config | 2.0.0 | Nuix | 1 | True | True | True |
| install-epiq-opstools-script-config | 1.0.0 | Nuix | 1 | True | True | True |
| install-office365-files-config | 1.0.0 | Productivity | 1 | True | True | True |
| install-office-files-config | 2016 | Productivity | 1 | True | True | True |
| install-visualstudio-pro-script-config | 2022 | Development | 1 | True | True | True |
| IntuneBlocker-Cleanup | 1.0.0 |  | 1 | True | True | True |
| IntuneBlocker-ServiceCheck | 1.0.0 |  | 1 | True | True | True |
| nuix-discover-validator | 1.8.4 | eDiscovery | 1 | True | True | True |
| nuix-goldimage-configuration | 1.0.0 | eDiscovery | 9 | True | True | True |
| nuix-workstations | 1.0.0 | eDiscovery | 5 | True | True | True |
| openssl | 1.0.0 |  | 1 | True | True | True |
| oracle-client | 1.0.0 |  | 1 | True | True | True |
| outlook-pst-viewer | 1.0.0 | Email Utilities | 1 | True | True | True |
| power-bi-desktop | 1.0.0 | Business Intelligence | 1 | True | True | True |
| powershell | 1.0.0 |  | 1 | True | True | True |
| putty | 0.83 | Remote Access | 1 | True | True | True |
| python-3-14 | 3.14.2 | Development | 1 | True | True | True |
| rdcman | 1.0.0 | Remote Administration | 1 | True | True | True |
| remote-desktop | 1.2.6676.0 | Remote Access | 1 | True | True | True |
| remote-desktop-logon | 1.0.0 | AVD | 1 | True | True | True |
| snagit-2024 | 2024 | Productivity | 2 | True | True | True |
| ssms | 1.0.0 |  | 1 | True | True | True |
| tree-size | 1.0.0 | Disk Management | 1 | True | True | True |
| update-explorer-logon | 1.0.0 | Windows Configuration | 1 | True | True | True |
| vscode | 1.0.0 |  | 1 | True | True | True |
| windows-features | 1.0.0 | Windows Configuration | 1 | True | True | True |
| windows-platform-baseline | 1.0.0 | Windows Configuration | 0 | True | True | True |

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

| Component | Dependencies |
|---|---|
| acrobat-pro-2020 | 7-zip |
| desktop-shortcuts-avd | snagit-2024, tree-size, 7-zip, bulk-rename-utility |
| desktop-shortcuts-download | snagit-2024, tree-size, 7-zip, filezilla-pro, office-odt-x64 |
| desktop-shortcuts-forensic | snagit-2024, 7-zip, bulk-rename-utility, tree-size |
| nuix-goldimage-configuration | 7-zip, nuix-workstations |
| remote-desktop-logon | remote-desktop |

## Special Components

- Scheduled-task components: **4**
- Licensing/secret components: **4**
- Desktop shortcut components: **4**
- Windows/platform components: **3**
- Multi-package components: **5**

## Issues and Remaining Work

| Severity | Component | Issue |
|---|---|---|
| TODO | 7-zip | SHA-256 is missing for '7z2409-x64.msi'. |
| TODO | acrobat-pro-2020 | SHA-256 is missing for 'Acrobat_2020_Web_WWMUI.exe'. |
| TODO | all-custodian-paths | SHA-256 is missing for 'AllCustodianPaths.zip'. |
| TODO | avd-configuration-package | SHA-256 is missing for 'Configuration.zip'. |
| TODO | az-copy | SHA-256 is missing for 'azcopy.exe'. |
| TODO | azure-cli | SHA-256 is missing for ''. |
| TODO | beyond-compare | SHA-256 is missing for 'BCompare-5.1.6.31527.exe'. |
| TODO | BrowserDownloadpath | SHA-256 is missing for ''. |
| TODO | bulk-rename-utility | SHA-256 is missing for 'BRU_setup_3.4.4.0.exe'. |
| TODO | custom | SHA-256 is missing for ''. |
| TODO | edisco-tech | SHA-256 is missing for 'eDiscoTECH.msi'. |
| TODO | epiq-ocr-logon | SHA-256 is missing for 'eppeauavdepiqocr.ps1'. |
| TODO | epiq-ocr-logon | SHA-256 is missing for 'Epiq OCR 2025.01.13.1-UK-Q2.zip'. |
| TODO | epiq-ocr-logon | SHA-256 is missing for 'epiqocronhostname.ps1'. |
| TODO | epiq-ocr-logon | SHA-256 is missing for 'Epiq OCR 2025.01.13.1-AU-Q2.zip'. |
| TODO | epiq-ocr-logon | SHA-256 is missing for 'eppsgbavdepiqocr.ps1'. |
| TODO | express-transfer | SHA-256 is missing for 'Express Transfer Setup 3.5.16.exe'. |
| TODO | express-transfer-logon | SHA-256 is missing for 'Express Transfer Setup 3.5.16.exe'. |
| TODO | express-transfer-logon | SHA-256 is missing for 'ExpressFile.ps1'. |
| TODO | filezilla-pro | SHA-256 is missing for 'FileZilla_Pro_3.68.1_win64-setup.exe'. |
| TODO | fslogix | SHA-256 is missing for ''. |
| TODO | git | SHA-256 is missing for ''. |
| TODO | ibm-aspera-connect | SHA-256 is missing for 'ibm-aspera-connect_4.2.18.918-HEAD_win32_AMD64.msi'. |
| TODO | install-ashurst-script-config | SHA-256 is missing for '2.0.0/nuix-cloud-asia-2.0.0.msi'. |
| TODO | install-epiq-opstools-script-config | SHA-256 is missing for 'epiqepiq-nuix-opstools.zip'. |
| TODO | install-office365-files-config | SHA-256 is missing for 'Office_Deployment_Tools_2019_-3_MLF_X22-09817.EXE'. |
| TODO | install-office-files-config | SHA-256 is missing for 'Office2016.zip'. |
| TODO | install-visualstudio-pro-script-config | SHA-256 is missing for 'VisualStudioSetup.exe'. |
| TODO | IntuneBlocker-Cleanup | SHA-256 is missing for ''. |
| TODO | IntuneBlocker-ServiceCheck | SHA-256 is missing for ''. |
| TODO | nuix-discover-validator | SHA-256 is missing for 'NuixDiscoverValidator-1.8.4.zip'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'ffprobe.exe'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'Batchfiles.zip'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'nuix-ocr-addon-12.5.15.275.msi'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'config.yml'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'ffmpeg.exe'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for '3 Nuix ProgramData.zip'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'Nuix Engine.zip'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'ffplay.exe'. |
| TODO | nuix-goldimage-configuration | SHA-256 is missing for 'nuix-automate_8.4.12-singleserver.msi'. |
| TODO | nuix-workstations | SHA-256 is missing for 'nuix-amd64-9.8.15.741.msi'. |
| TODO | nuix-workstations | SHA-256 is missing for 'nuix-amd64-9.6.22.1045.msi'. |
| TODO | nuix-workstations | SHA-256 is missing for 'nuix-amd64-10.0.0.126.msi'. |
| TODO | nuix-workstations | SHA-256 is missing for 'engine-dist-win32-amd64-9.10.33.1749.zip'. |
| TODO | nuix-workstations | SHA-256 is missing for 'nuix-amd64-9.10.33.1749.msi'. |
| TODO | openssl | SHA-256 is missing for ''. |
| TODO | oracle-client | SHA-256 is missing for ''. |
| TODO | outlook-pst-viewer | SHA-256 is missing for 'outlook-pst-viewer.exe'. |
| TODO | power-bi-desktop | SHA-256 is missing for 'PBIDesktopSetup_x64.exe'. |
| TODO | powershell | SHA-256 is missing for ''. |
| TODO | putty | SHA-256 is missing for 'putty-64bit-0.83-installer.msi'. |
| TODO | python-3-14 | SHA-256 is missing for 'python-3.14.2-amd64.exe'. |
| TODO | rdcman | SHA-256 is missing for 'RDCMan.zip'. |
| TODO | remote-desktop | SHA-256 is missing for 'RemoteDesktop_1.2.6676.0_x64.msi'. |
| TODO | remote-desktop-logon | SHA-256 is missing for 'RDP.ps1'. |
| TODO | snagit-2024 | SHA-256 is missing for 'snagit2024.msi'. |
| TODO | snagit-2024 | SHA-256 is missing for 'MicrosoftEdgeWebView2RuntimeInstallerX64.exe'. |
| TODO | ssms | SHA-256 is missing for ''. |
| TODO | tree-size | SHA-256 is missing for 'TreeSize-Setup.exe'. |
| TODO | update-explorer-logon | SHA-256 is missing for 'UpdateExplorer.ps1'. |
| TODO | vscode | SHA-256 is missing for ''. |
| WARN | desktop-shortcuts-download | Dependency 'office-odt-x64' does not match a discovered component ID. |

## Source Code Review

| Severity | Finding | Count | File |
|---|---|---:|---|
| REVIEW | Raw Get-AuthenticodeSignature | 1 | `components\windows\all-custodian-paths\validate.ps1` |

## Recommended Next Steps

1. Resolve all missing or placeholder SHA-256 values.
2. Complete missing install/validate/uninstall lifecycle scripts.
3. Review dependency names against actual component IDs.
4. Remove remaining direct Azure authentication and storage download code from individual components.
5. Replace remaining raw Start-Process calls with ImageFactory.Component process helpers where applicable.
6. Remove any remaining Invoke-Expression usage.
7. Remove remaining C:\installers dependencies from persistent runtime components.
8. Run the complete Pester unit-test suite.
9. Add component-manifest/schema validation.
10. Build standard component templates for MSI, EXE, ZIP, scheduled-task, multi-artifact and configuration components.
11. Create the final Windows component orchestrator.
12. Integrate the component orchestrator into the Packer image-build pipeline.
13. Run final image validation before Sysprep.
14. Run the consolidated Windows image-finalization/Sysprep workflow.
