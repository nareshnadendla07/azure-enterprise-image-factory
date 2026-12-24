function Import-ImageFactoryComponent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ManifestPath
    )

    if (-not (
        Test-Path `
            -LiteralPath $ManifestPath `
            -PathType Leaf
    )) {
        throw "Component manifest was not found: '$ManifestPath'."
    }

    try {
        $component = Import-PowerShellDataFile `
            -LiteralPath $ManifestPath `
            -ErrorAction Stop
    }
    catch {
        throw (
            "Failed to import component manifest '$ManifestPath'. " +
            $_.Exception.Message
        )
    }

    if ($null -eq $component) {
        throw "Component manifest is empty: '$ManifestPath'."
    }

    $requiredSections = @(
        'SchemaVersion'
        'Component'
        'Release'
        'SupportedPlatforms'
        'Scripts'
        'Behaviour'
    )

    foreach ($section in $requiredSections) {
        if (-not $component.ContainsKey($section)) {
            throw (
                "Component manifest '$ManifestPath' is missing required " +
                "section '$section'."
            )
        }
    }

    if (-not $component.Component.ContainsKey('Id')) {
        throw "Component section is missing required property 'Id'."
    }

    if ([string]::IsNullOrWhiteSpace(
        [string]$component.Component.Id
    )) {
        throw "Component Id cannot be empty."
    }

    if (-not $component.Release.ContainsKey('Version')) {
        throw "Release section is missing required property 'Version'."
    }

    if ([string]::IsNullOrWhiteSpace(
        [string]$component.Release.Version
    )) {
        throw "Component release version cannot be empty."
    }

    if (
        $null -eq $component.SupportedPlatforms -or
        @($component.SupportedPlatforms).Count -eq 0
    ) {
        throw 'SupportedPlatforms must contain at least one platform.'
    }

    if (-not $component.Scripts.ContainsKey('Install')) {
        throw "Scripts section is missing required property 'Install'."
    }

    if (-not $component.Scripts.ContainsKey('Validate')) {
        throw "Scripts section is missing required property 'Validate'."
    }

    if (-not $component.Scripts.ContainsKey('Uninstall')) {
        throw "Scripts section is missing required property 'Uninstall'."
    }

    foreach ($scriptName in @('Install', 'Validate', 'Uninstall')) {
        if ($component.Scripts[$scriptName] -isnot [string] -or [string]::IsNullOrWhiteSpace($component.Scripts[$scriptName])) {
            throw "Scripts.$scriptName must be a non-empty string."
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($env:IMAGE_FACTORY_ARTIFACT_SELECTION)) { Update-ImageFactoryArtifactSelection -Component $component -SelectionPath $env:IMAGE_FACTORY_ARTIFACT_SELECTION }
    
    [PSCustomObject]@{
        ManifestPath = (
            Resolve-Path `
                -LiteralPath $ManifestPath `
                -ErrorAction Stop
        ).Path

        ManifestDirectory = Split-Path `
            -Path (
                Resolve-Path `
                    -LiteralPath $ManifestPath `
                    -ErrorAction Stop
            ).Path `
            -Parent

        SchemaVersion = [string]$component.SchemaVersion
        Component     = $component.Component
        Release       = $component.Release
        Platforms     = @($component.SupportedPlatforms)
        Package       = $component['Package']
        Installation  = $component['Installation']
        Configuration = $component['Configuration']
        Validation    = $component['Validation']
        Scripts       = $component.Scripts
        Behaviour     = $component.Behaviour
        Raw            = $component
    }
}