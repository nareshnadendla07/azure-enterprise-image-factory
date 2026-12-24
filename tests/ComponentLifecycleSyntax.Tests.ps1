# Static syntax checks only; these tests do not execute lifecycle scripts.
BeforeDiscovery {
    $root = Join-Path (Split-Path -Parent $PSScriptRoot) 'components/windows'
    $cases = @(Get-ChildItem -LiteralPath $root -Directory | ForEach-Object {
        @{ Component = $_.Name; Manifest = (Join-Path $_.FullName 'component.psd1') }
    })
}
Describe 'Windows component lifecycle syntax' {
    It 'discovers component directories' {
        $root = Join-Path (Split-Path -Parent $PSScriptRoot) 'components/windows'
        @(Get-ChildItem -LiteralPath $root -Directory).Count | Should -BeGreaterThan 0
    }
    It '<Component> has parseable lifecycle scripts' -ForEach $cases {
        param($Manifest, $Component)
        $data = Import-PowerShellDataFile -LiteralPath $Manifest -ErrorAction Stop
        if ($data.Scripts -isnot [hashtable]) { throw 'Scripts must be a hashtable' }
        $base = [IO.Path]::GetFullPath((Split-Path -Parent $Manifest)).TrimEnd('\') + '\'
        $failures = @(
            foreach ($slot in 'Install','Validate','Uninstall') {
                $relative = [string]$data.Scripts[$slot]
                if ([string]::IsNullOrWhiteSpace($relative)) {
                    '{0}: missing reference' -f $slot
                    continue
                }
                try {
                    if ([IO.Path]::IsPathRooted($relative)) { throw 'rooted path' }
                    $path = [IO.Path]::GetFullPath((Join-Path $base $relative))
                    if (-not $path.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) { throw 'path escapes component' }
                    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'file missing' }
                    $tokens = $null; $parseErrors = $null
                    [void][Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$parseErrors)
                    foreach ($e in $parseErrors) {
                        '{0} ({1}:{2}): {3}' -f $slot, $relative, $e.Extent.StartLineNumber, $e.Message
                    }
                } catch {
                    '{0} ({1}): {2}' -f $slot, $relative, $_.Exception.Message
                }
            }
        )
        if ($failures.Count -gt 0) { throw ($failures -join [Environment]::NewLine) }
    }
}
