# Enterprise Image Factory

A reusable Azure Golden Image factory built with Azure DevOps, Packer, PowerShell, Terraform, Azure Compute Gallery, Azure Update Manager, and Azure Automation.

## Primary goals

- Build reusable Windows Golden Images from approved variables.
- Support multiple image profiles through one pipeline.
- Require approvals before build and publish.
- Generate auditable image and software manifests.
- Publish versioned images to Azure Compute Gallery.
- Maintain existing AVD session hosts independently.
