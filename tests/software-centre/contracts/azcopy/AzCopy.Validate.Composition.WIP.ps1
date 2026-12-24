# Explicit fresh-process Pester only. Projected validator; no executable or cloud.
# Test-only substitutions skip real version, machine PATH and command resolution; exits become return/throw.
# Process PATH is temporarily modified and restored; run only in a fresh process.
throw 'WIP: review projection before run.'
BeforeAll {
    $path = Join-Path $PSScriptRoot 'AzCopy.validate.AzureSelection.Draft.ps1'
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne '45B0BC8346934EBDA96D86FD8C42F699DC2B5F05687CEAEA8022ACDABF122B03') { throw 'Validator draft changed; review first.' }
    $source = [IO.File]::ReadAllText($path)
    $tok = $null; $err = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput($source, [ref]$tok, [ref]$err)
    if ($err.Count) { throw 'Draft parse failed.' }
    $fn = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-AzCopyVersion' }, $true))
    $imports = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module' }, $true))
    if ($fn.Count -ne 1 -or $imports.Count -ne 1 -or $imports[0].Extent.StartOffset -ge $fn[0].Extent.StartOffset) { throw 'Unexpected draft shape.' }
    $fakeVersion = 'function Get-AzCopyVersion { param([string]$ExecutablePath) if ($ExecutablePath -ne $global:AzCopyAllowedPath) { throw "Unexpected path" }; return $global:AzCopyFakeVersion }'
    $copy = $source.Remove($fn[0].Extent.StartOffset, $fn[0].Extent.EndOffset - $fn[0].Extent.StartOffset).Insert($fn[0].Extent.StartOffset, $fakeVersion)
    $machineFn = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-MachinePathEntry' }, $true))
    if ($machineFn.Count -ne 1 -or $machineFn[0].Extent.StartOffset -le $imports[0].Extent.StartOffset -or $machineFn[0].Extent.EndOffset -ge $fn[0].Extent.StartOffset) { throw 'Unexpected machine PATH function shape.' }
    $fakeMachine = 'function Test-MachinePathEntry { param([string]$Directory) if ($Directory -ne (Split-Path -Parent $global:AzCopyAllowedPath)) { throw "Unexpected directory" }; return $true }'
    $fakeMachine += "`n" + 'function Get-Command { param([string]$Name,[string]$CommandType,[string]$ErrorAction) if ($Name -ne "azcopy.exe" -or $CommandType -ne "Application" -or $ErrorAction -ne "SilentlyContinue") { throw "Unexpected command query" }; return [pscustomobject]@{ Path = $global:AzCopyAllowedPath; Source = $global:AzCopyAllowedPath } }'    
    $copy = $copy.Remove($machineFn[0].Extent.StartOffset, $machineFn[0].Extent.EndOffset - $machineFn[0].Extent.StartOffset).Insert($machineFn[0].Extent.StartOffset, $fakeMachine)    
    $stubs = 'function Import-ImageFactoryComponent { throw "Unexpected import" }' + "`n" + 'function Write-ImageFactoryLog { param($Level,$Message) }' + "`n" + 'function Assert-ImageFactorySignature { throw "Unexpected signature call" }' + "`n" + 'function Assert-ImageFactoryFileHash { param($Path,$ExpectedSha256) if ($Path -ne $global:AzCopyAllowedPath) { throw "Unexpected hash path" }; if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $ExpectedSha256) { throw "Hash mismatch" } }'
    $copy = $copy.Remove($imports[0].Extent.StartOffset, $imports[0].Extent.EndOffset - $imports[0].Extent.StartOffset).Insert($imports[0].Extent.StartOffset, $stubs)
    $guard = "throw 'Draft only; do not run.'"
    if ([regex]::Matches($copy, [regex]::Escape($guard)).Count -ne 1) { throw 'Draft guard changed.' }
    $copy = $copy.Replace($guard, '')
    if ([regex]::Matches($copy, '(?m)^[ \t]*exit 0[ \t]*\r?$').Count -ne 1) { throw 'Unexpected exit shape.' }
    $copy = [regex]::Replace($copy, '(?m)^([ \t]*)exit 0[ \t]*(\r?)$', '$1return$2')
    if ([regex]::Matches($copy, '(?m)^[ \t]*exit 1[ \t]*\r?$').Count -ne 1) { throw 'Unexpected failure exit shape.' }
    $copy = [regex]::Replace($copy, '(?m)^([ \t]*)exit 1([ \t]*\r?$)', '$1throw$2')
    $tok2 = $null; $err2 = $null
    $projectedAst = [Management.Automation.Language.Parser]::ParseInput($copy, [ref]$tok2, [ref]$err2)
    $unsafe = @($projectedAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and ($n.GetCommandName() -eq 'Import-Module' -or $n.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand) }, $true))
    if ($err2.Count -or $unsafe.Count) { throw 'Unsafe projection.' }
    if (@($projectedAst.FindAll({ param($n) $n -is [Management.Automation.Language.ExitStatementAst] }, $true)).Count -ne 0) { throw 'Exit remains in projection.' }
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Common/ConvertTo-ImageFactoryVersion.ps1')
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Validation/Assert-ImageFactoryMinimumVersion.ps1')
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Validation/Invoke-ImageFactoryValidation.ps1')
    $script:oldExitCodeVar = Get-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
    $script:hadExitCode = $null -ne $script:oldExitCodeVar
    $script:oldExitCode = if ($script:hadExitCode) { $script:oldExitCodeVar.Value } else { $null }
    $script:projected = Join-Path $TestDrive 'validate.ps1'
    [IO.File]::WriteAllText($script:projected, $copy)
    $script:fakeExe = Join-Path $TestDrive 'azcopy.exe'
    $global:AzCopyAllowedPath = $script:fakeExe
    [IO.File]::WriteAllText($script:fakeExe, 'fake data only')
    $script:expectedHash = (Get-FileHash -LiteralPath $script:fakeExe -Algorithm SHA256).Hash
    $script:parameters = @{ ManifestPath = 'ignored'; ComponentSnapshot = @{ Installation = @{ InstallDirectory = $TestDrive }; Package = @{ Sha256 = $script:expectedHash }; Release = @{ Version = '10.31' }; Validation = @{ ExpectedExecutable = 'azcopy.exe'; ExpectedPublisher = ''; RequireSignature = $false; MinimumVersion = ''; RequireMachinePath = $false } } }
}
Describe 'AzCopy validator draft through validation wrapper' {
    BeforeEach { $global:LASTEXITCODE = 0 }
    It 'rejects an older version with the selected snapshot' {
        $global:AzCopyFakeVersion = '10.30.0'
        { Invoke-ImageFactoryValidation -ValidationScriptPath $script:projected -Parameters $script:parameters } | Should -Throw '*does not match selected version*'
    }
    It 'accepts the selected version and matching bytes' {
        $global:AzCopyFakeVersion = '10.31.0'
        { Invoke-ImageFactoryValidation -ValidationScriptPath $script:projected -Parameters $script:parameters } | Should -Not -Throw
    }
    It 'rejects bytes that do not match the selected digest' {
        $global:AzCopyFakeVersion = '10.31.0'
        try { $script:parameters.ComponentSnapshot.Package.Sha256 = ('F' * 64); { Invoke-ImageFactoryValidation -ValidationScriptPath $script:projected -Parameters $script:parameters } | Should -Throw '*Hash mismatch*' }
        finally { $script:parameters.ComponentSnapshot.Package.Sha256 = $script:expectedHash }
    }
}
AfterAll { Remove-Variable AzCopyFakeVersion -Scope Global -ErrorAction SilentlyContinue; Remove-Variable AzCopyAllowedPath -Scope Global -ErrorAction SilentlyContinue ; if (Get-Variable hadExitCode -Scope Script -ErrorAction SilentlyContinue) { if ($script:hadExitCode) { $global:LASTEXITCODE = $script:oldExitCode } else { Remove-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue } }}