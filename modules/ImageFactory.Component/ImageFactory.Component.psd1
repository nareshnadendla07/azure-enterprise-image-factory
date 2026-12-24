@{
    RootModule = 'ImageFactory.Component.psm1'

    ModuleVersion = '1.0.0'

    GUID = '00000000-0000-0000-0000-000000000001'

    Author = 'Cloud Platform Engineering'

    CompanyName = 'Internal'

    Copyright = '(c) Cloud Platform Engineering. All rights reserved.'

    Description = (
        'Shared PowerShell framework for the Enterprise Image Factory. ' +
        'Provides reusable logging, Azure authentication, artifact retrieval, ' +
        'security validation, process execution and component validation.'
    )

    PowerShellVersion = '5.1'

    FunctionsToExport = @(
        'Assert-ImageFactoryAdministrator'
        'Assert-ImageFactoryFileHash'
        'Assert-ImageFactorySignature'
        'Connect-ImageFactoryAzure'
        'Get-ImageFactoryArtifact'
        'Get-ImageFactoryS3Artifact'
        'Import-ImageFactoryComponent'
        'Invoke-ImageFactoryProcess'
        'Invoke-ImageFactoryValidation'
        'Remove-ImageFactoryTemporaryFile'
        'Write-ImageFactoryLog'
        'Get-ImageFactoryInstalledApplication'
        'ConvertTo-ImageFactoryVersion'
        'Assert-ImageFactoryMinimumVersion'
        'Invoke-ImageFactoryMsiInstall'
        'Invoke-ImageFactoryMsiUninstall'
        'Test-ImageFactoryComponentCompliance'
        'Complete-ImageFactoryComponentCleanup'
        'Update-ImageFactoryComponentPackage'
    )

    CmdletsToExport = @()

    VariablesToExport = @()

    AliasesToExport = @()

    PrivateData = @{
        PSData = @{
            Tags = @(
                'ImageFactory'
                'Azure'
                'Packer'
                'Automation'
            )

            ProjectUri = ''
            LicenseUri = ''
            ReleaseNotes = 'Initial ImageFactory.Component module.'
        }
    }
}