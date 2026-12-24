Describe 'Windows component manifests' {
    It 'imports each manifest and references existing lifecycle scripts' {
        $root = Split-Path -Parent $PSScriptRoot
        Import-Module (Join-Path $root 'modules/ImageFactory.Component/ImageFactory.Component.psd1') -Force
        $files = @(Get-ChildItem (Join-Path $root 'components/windows') -Recurse -Filter component.psd1)
        $files.Count | Should -BeGreaterThan 0
        foreach ($file in $files) {
            $component = Import-ImageFactoryComponent -ManifestPath $file.FullName
            foreach ($name in @('Install', 'Validate', 'Uninstall')) {
                $path = Join-Path $component.ManifestDirectory $component.Scripts[$name]
                Test-Path -LiteralPath $path -PathType Leaf | Should -BeTrue -Because "$($file.FullName) must reference an existing $name script"
            }
        }
    }
}