# Environment configuration

The root `.env` is a local, non-secret configuration file. `.env.example` is the shareable blank template. If `.env` is missing, copy the template to `.env` and edit the local copy. Git ignores `.env` and `.env.*` except `.env.example`; ignore rules do not protect data already tracked or otherwise shared.

## Use

Edit the needed values. From the repository root, import explicitly in the PowerShell process that will run the component: `& .\scripts\Import-ImageFactoryEnvironment.ps1`

The file is not loaded automatically. Child processes inherit the values; user and machine settings are unchanged. Existing nonempty process values win and blanks are skipped. To pick up edits, start a new process or clear the relevant process variables first.

## Supported values

`STORAGEACCOUNT` is the Azure storage account name used by supported installers. `KEYVAULTNAME` is the Key Vault name used by applicable components. `IMAGE_FACTORY_ARTIFACT_SELECTION` is an existing absolute path to approved per-component selection data; leave it blank to retain manifest behavior.

Selection is a preview, not a global provider switch for every component. See [Artifact Selection](Artifact-Selection.md) for the supported components, schema, approval and validation rules. S3 bucket, key, region, version and SHA-256 belong in approved component selection data, not global `.env` settings. Git and VS Code support S3 selection; 7-Zip and PuTTY selection supports Azure Storage. Other components retain their manifests.

Do not put account keys, SAS tokens, connection strings, passwords or AWS credentials in these files. Azure authentication and permissions remain with the component workflow. The S3 helper requires AWS.Tools.S3 and existing AWS SDK credentials; this loader does not configure authentication or install modules. The portal is an example-data UI without backend, storage or job integration; these settings do not connect it to Azure or S3.

Use one uppercase `NAME=value` per line, unquoted. Blank lines and lines beginning with `#` are allowed. Values are trimmed and treated as literal data: substitution, `export`, quotes and inline comments are not supported. Unknown or duplicate names and malformed lines fail before any values are set. A nonblank selection path must be an existing absolute file; the component validates its contents.

With Pester 5 available, run `Invoke-Pester -Path .\tests\Environment.Tests.ps1` from the repository root. The tests use temporary files and fake values; they do not contact cloud services.