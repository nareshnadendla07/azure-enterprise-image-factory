# Explicit fresh-process Pester only. Projected validator; no executable or cloud.
# Test-only substitutions skip real version, machine PATH and command resolution; exits become return/throw.
# Process PATH is temporarily modified and restored; run only in a fresh process.
throw 'WIP: review projection before run.'
BeforeAll {
function Connect-FixtureAzure {
            [CmdletBinding(PositionalBinding=$false)] param([string]$AccountId)
            if ($AccountId -and $AccountId -cne 'fixture-client') { throw 'Unexpected identity' }
            return 'fixture connection'
        }
function Get-FixtureArtifact {
            [CmdletBinding(PositionalBinding=$false)] param([string]$StorageAccountName, [string]$ContainerName, [string]$BlobName, [string]$DestinationDirectory, [string]$ExpectedSha256, [string[]]$ExpectedPublisher, [switch]$Force)
            if ($StorageAccountName -cne 'fixture-account' -or $ContainerName -cne 'fixture-container' -or $BlobName -cne 'fixture-blob' -or $DestinationDirectory -cne $global:AzHelperRoot -or $ExpectedSha256 -cne $global:AzHelperHash -or $null -eq $ExpectedPublisher -or @($ExpectedPublisher).Count -ne 1 -or $ExpectedPublisher[0] -cne 'fixture-publisher' -or -not $Force) { throw 'Unexpected artifact request' }
            return [pscustomobject]@{ LocalPath = $global:AzHelperStage }
        }
function Assert-FixtureHash {
            [CmdletBinding(PositionalBinding=$false)] param([string]$Path, [string]$ExpectedSha256)
            if ($Path -cne $global:AzHelperInstalled -or $ExpectedSha256 -cne $global:AzHelperHash) { throw 'Unexpected hash request' }
            if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -cne $ExpectedSha256) { throw 'Fixture hash mismatch' }
            return $true
        }
    function Copy-FixtureFile {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$LiteralPath, [string]$Destination, [switch]$Force)
            if ($LiteralPath -cne $global:AzFixtureStage -or $Destination -cne $global:AzFixtureInstalled -or -not $Force) { throw 'Unexpected fixture transfer' }
            [IO.File]::Copy($LiteralPath, $Destination, $true)
        }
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
    . (Join-Path $PSScriptRoot '..\..\..\..\modules/ImageFactory.Component/Public/Validation/Test-ImageFactoryComponentCompliance.ps1'); function Write-ImageFactoryLog { param($Level, $Message) }    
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
    It 'precheck rejects the old version and accepts the selected version' { $global:AzCopyFakeVersion = '10.30.0'; (Test-ImageFactoryComponentCompliance -ValidationScriptPath $script:projected -Parameters $script:parameters) | Should -BeFalse; $global:AzCopyFakeVersion = '10.31.0'; (Test-ImageFactoryComponentCompliance -ValidationScriptPath $script:projected -Parameters $script:parameters) | Should -BeTrue }
    It 'ties fake pre and post versions to copied fixture bytes' {
        # Validator projection only: no installer, provider, or real executable.
        $source = [IO.File]::ReadAllText($script:projected)
        $tok = $null; $err = $null
        $ast = [Management.Automation.Language.Parser]::ParseInput($source, [ref]$tok, [ref]$err)
        $fn = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-AzCopyVersion' }, $true))
        if ($err.Count -ne 0 -or $fn.Count -ne 1) { throw 'Unexpected validator fixture' }
        $stub = 'function Get-AzCopyVersion { param([string]$ExecutablePath) if ($ExecutablePath -ne $global:AzCopyAllowedPath) { throw "Unexpected fixture path" }; switch -Exact ([IO.File]::ReadAllText($ExecutablePath)) { "old fixture bytes" { return "10.30.0" } "fake data only" { return "10.31.0" } default { throw "Unexpected fixture bytes" } } }'
        $candidate = $source.Remove($fn[0].Extent.StartOffset, $fn[0].Extent.EndOffset - $fn[0].Extent.StartOffset).Insert($fn[0].Extent.StartOffset, $stub)
        $tok = $null; $err = $null
        $checked = [Management.Automation.Language.Parser]::ParseInput($candidate, [ref]$tok, [ref]$err)
        if ($err.Count -ne 0 -or @($checked.FindAll({ param($n) $n -is [Management.Automation.Language.ExitStatementAst] }, $true)).Count -ne 0) { throw 'Unsafe transition projection' }
        $projection = Join-Path $TestDrive 'validate-transition.ps1'
        $stage = Join-Path $TestDrive 'selected-fixture.txt'
        if ($script:fakeExe -ne (Join-Path $TestDrive 'azcopy.exe') -or $script:fakeExe -ne $global:AzCopyAllowedPath) { throw 'Unexpected installed fixture path' }
        [IO.File]::WriteAllText($projection, $candidate)
        [IO.File]::WriteAllText($stage, 'fake data only')
        (Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash | Should -Be $script:expectedHash
        $priorStage = Get-Variable -Name AzFixtureStage -Scope Global -ErrorAction SilentlyContinue
        $hadStage = $null -ne $priorStage
        $priorStageValue = if ($hadStage) { $priorStage.Value } else { $null }
        $priorInstalled = Get-Variable -Name AzFixtureInstalled -Scope Global -ErrorAction SilentlyContinue
        $hadInstalled = $null -ne $priorInstalled
        $priorInstalledValue = if ($hadInstalled) { $priorInstalled.Value } else { $null }
        $helperNames = @('AzHelperRoot', 'AzHelperStage', 'AzHelperInstalled', 'AzHelperHash')
        $helperPrior = @{}
        foreach ($name in $helperNames) {
            $v = Get-Variable -Name $name -Scope Global -ErrorAction SilentlyContinue
            $helperPrior[$name] = @{ Exists = ($null -ne $v); Value = if ($null -ne $v) { $v.Value } else { $null } }
        }
        try {
            $global:AzFixtureStage = $stage
            $global:AzFixtureInstalled = $script:fakeExe
            $global:AzHelperRoot = $TestDrive
            $global:AzHelperStage = $stage
            $global:AzHelperInstalled = $script:fakeExe
            $global:AzHelperHash = $script:expectedHash
            [IO.File]::WriteAllText($script:fakeExe, 'old fixture bytes')
            { Invoke-ImageFactoryValidation -ValidationScriptPath $projection -Parameters $script:parameters } | Should -Throw '*Hash mismatch*'
            (Test-ImageFactoryComponentCompliance -ValidationScriptPath $projection -Parameters $script:parameters) | Should -BeFalse
            Connect-FixtureAzure -AccountId 'fixture-client' | Should -Be 'fixture connection'
            $artifact = Get-FixtureArtifact -StorageAccountName 'fixture-account' -ContainerName 'fixture-container' -BlobName 'fixture-blob' -DestinationDirectory $TestDrive -ExpectedSha256 $script:expectedHash -ExpectedPublisher @('fixture-publisher') -Force
            $artifact.LocalPath | Should -BeExactly $stage
            Copy-FixtureFile -LiteralPath $artifact.LocalPath -Destination $script:fakeExe -Force
            Assert-FixtureHash -Path $script:fakeExe -ExpectedSha256 $script:expectedHash | Should -BeTrue
            (Test-ImageFactoryComponentCompliance -ValidationScriptPath $projection -Parameters $script:parameters) | Should -BeTrue
            { Invoke-ImageFactoryValidation -ValidationScriptPath $projection -Parameters $script:parameters } | Should -Not -Throw
            [IO.File]::WriteAllText($script:fakeExe, 'unknown fixture bytes')
            { Invoke-ImageFactoryValidation -ValidationScriptPath $projection -Parameters $script:parameters } | Should -Throw '*Hash mismatch*'
        } finally {
            try {
            try { [IO.File]::WriteAllText($script:fakeExe, 'fake data only') } finally {
                if ($hadStage) { $global:AzFixtureStage = $priorStageValue } else { Remove-Variable -Name AzFixtureStage -Scope Global -ErrorAction SilentlyContinue }
                if ($hadInstalled) { $global:AzFixtureInstalled = $priorInstalledValue } else { Remove-Variable -Name AzFixtureInstalled -Scope Global -ErrorAction SilentlyContinue }
            }
            } finally {
                foreach ($name in $helperNames) {
                    if ($helperPrior[$name].Exists) { Set-Variable -Name $name -Scope Global -Value $helperPrior[$name].Value }
                    else { Remove-Variable -Name $name -Scope Global -ErrorAction SilentlyContinue }
                }
            }
        }
    }
}
AfterAll { Remove-Variable AzCopyFakeVersion -Scope Global -ErrorAction SilentlyContinue; Remove-Variable AzCopyAllowedPath -Scope Global -ErrorAction SilentlyContinue ; if (Get-Variable hadExitCode -Scope Script -ErrorAction SilentlyContinue) { if ($script:hadExitCode) { $global:LASTEXITCODE = $script:oldExitCode } else { Remove-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue } }}

# Installer projection preflight only. It cannot execute while the in-script guard remains.
Describe 'Installer projection preflight' {
    BeforeAll {
    $installerPath = Join-Path $PSScriptRoot 'AzCopy.install.AzureSelection.Draft.ps1'
    if ((Get-FileHash -LiteralPath $installerPath -Algorithm SHA256).Hash -ne '896F831D942206B72360BF0A039CD65D6F0C0D7C8283703ABD9FF37C80BA0691') { throw 'Installer draft changed; review first.' }
    $installerSource = [IO.File]::ReadAllText($installerPath)
    $itok = $null; $ierr = $null
    $iast = [Management.Automation.Language.Parser]::ParseInput($installerSource, [ref]$itok, [ref]$ierr)
    if ($ierr.Count) { throw 'Installer draft parse failed.' }
    $machine = @($iast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Add-ToMachinePath' }, $true))
    $iimports = @($iast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module' }, $true))
    if ($machine.Count -ne 1 -or $iimports.Count -ne 1 -or $machine[0].Extent.StartOffset -lt $iimports[0].Extent.EndOffset) { throw 'Unexpected installer shape.' }
    $blockedMachine = "function Add-ToMachinePath { throw 'Installer projection incomplete.' }"
    $icopy = $installerSource.Remove($machine[0].Extent.StartOffset, $machine[0].Extent.EndOffset - $machine[0].Extent.StartOffset).Insert($machine[0].Extent.StartOffset, $blockedMachine)
    $blockedImport = "throw 'Installer projection incomplete: stubs not installed.'"
    $icopy = $icopy.Remove($iimports[0].Extent.StartOffset, $iimports[0].Extent.EndOffset - $iimports[0].Extent.StartOffset).Insert($iimports[0].Extent.StartOffset, $blockedImport)
    $draftGuard = "throw 'Draft only; do not run.'"
    if ([regex]::Matches($icopy, [regex]::Escape($draftGuard)).Count -ne 1) { throw 'Installer guard changed.' }
    $icopy = $icopy.Replace($draftGuard, '')
    $exit0 = '(?m)^([ \t]*)exit 0[ \t]*(\r?\n|$)'
    $exit1 = '(?m)^([ \t]*)exit 1[ \t]*(\r?\n|$)'
    if ([regex]::Matches($icopy, $exit0).Count -ne 2 -or [regex]::Matches($icopy, $exit1).Count -ne 1) { throw 'Unexpected installer exits.' }
    $icopy = [regex]::Replace($icopy, $exit0, '$1return$2')
    $icopy = [regex]::Replace($icopy, $exit1, '$1throw$2')
    $ptok = $null; $perr = $null
    $past = [Management.Automation.Language.Parser]::ParseInput($icopy, [ref]$ptok, [ref]$perr)
    $remainingExits = @($past.FindAll({ param($n) $n -is [Management.Automation.Language.ExitStatementAst] }, $true))
    $remainingImports = @($past.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Import-Module' }, $true))
    if ($perr.Count -or $remainingExits.Count -or $remainingImports.Count -or -not $icopy.Contains($blockedImport)) { throw 'Unsafe installer projection.' }
    if (@($past.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and ($null -eq $n.GetCommandName() -or $n.InvocationOperator -in @([Management.Automation.Language.TokenKind]::Ampersand, [Management.Automation.Language.TokenKind]::Dot)) }, $true)).Count) { throw 'Dynamic invocation remains in installer projection.' }    
    # Static whitelist is a review gate, not a substitute for fail-closed stubs.
    $script:reviewedInstallerCommands = @(
        'Add-ToMachinePath', 'Assert-ImageFactoryAdministrator', 'Assert-ImageFactoryFileHash', 'Assert-ImageFactorySignature',
        'Complete-ImageFactoryComponentCleanup', 'Connect-ImageFactoryAzure', 'ConvertTo-ImageFactoryVersion',
        'Copy-Item', 'Get-ImageFactoryArtifact', 'Import-ImageFactoryComponent', 'Invoke-ImageFactoryValidation',
        'Join-Path', 'New-AzCopyValidationParameters', 'New-Item', 'Out-Null', 'Set-StrictMode',
        'Test-ImageFactoryComponentCompliance', 'Where-Object', 'Write-ImageFactoryLog'
    )
    function Test-FixtureInstallerCommands {
        param([string[]]$Names)
        foreach ($name in $Names) { if ([string]::IsNullOrWhiteSpace($name) -or $script:reviewedInstallerCommands -notcontains $name) { return $false } }
        return $true
    }
    $names = @($past.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() })
    if (-not (Test-FixtureInstallerCommands $names)) { throw 'Unreviewed installer command.' }
        # Static rehearsal only: placeholders are not executable stubs. The blocker stays.
        $script:bindings = @{
            'Add-ToMachinePath'='Fixture-MachinePath'
            'Assert-ImageFactoryAdministrator'='Fixture-Administrator'
            'Assert-ImageFactoryFileHash'='Fixture-FileHash'
            'Assert-ImageFactorySignature'='Fixture-Signature'
            'Complete-ImageFactoryComponentCleanup'='Fixture-Cleanup'
            'Connect-ImageFactoryAzure'='Fixture-Connect'
            'Copy-Item'='Fixture-Copy'
            'Get-ImageFactoryArtifact'='Fixture-Artifact'
            'Import-ImageFactoryComponent'='Fixture-Component'
            'Invoke-ImageFactoryValidation'='Fixture-Validation'
            'New-Item'='Fixture-NewItem'
            'Test-ImageFactoryComponentCompliance'='Fixture-Compliance'
            'Write-ImageFactoryLog'='Fixture-Log'
        }
        $allCalls = @($past.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true))
        $script:bindingCounts = @{}
        foreach ($name in $script:bindings.Keys) {
            $matches = @($allCalls | Where-Object { $_.GetCommandName() -eq $name })
            if ($matches.Count -lt 1) { throw "Missing reviewed call: $name" }
            $script:bindingCounts[$name] = $matches.Count
        }
        $targets = @($allCalls | Where-Object { $script:bindings.ContainsKey($_.GetCommandName()) } | Sort-Object { $_.CommandElements[0].Extent.StartOffset } -Descending)
        $bound = $icopy
        foreach ($call in $targets) {
            $first = $call.CommandElements[0]
            $name = $call.GetCommandName()
            if ($first -isnot [Management.Automation.Language.StringConstantExpressionAst] -or $first.Extent.Text -cne $name) { throw 'Unexpected command shape' }
            $bound = $bound.Remove($first.Extent.StartOffset, $first.Extent.EndOffset - $first.Extent.StartOffset).Insert($first.Extent.StartOffset, $script:bindings[$name])
        }
        $btok = $null; $berr = $null
        $boundAst = [Management.Automation.Language.Parser]::ParseInput($bound, [ref]$btok, [ref]$berr)
        if ($berr.Count -or [regex]::Matches($bound, 'Installer projection incomplete: stubs not installed').Count -ne 1) { throw 'Bound rehearsal parse or blocker changed' }
        if (@($boundAst.FindAll({ param($n) $n -is [Management.Automation.Language.ExitStatementAst] }, $true)).Count -ne 0) { throw 'Exit remains in rehearsal' }
        $boundCalls = @($boundAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true))
        foreach ($call in $boundCalls) {
            $name = $call.GetCommandName()
            if ([string]::IsNullOrWhiteSpace($name) -or $call.InvocationOperator -in @([Management.Automation.Language.TokenKind]::Ampersand,[Management.Automation.Language.TokenKind]::Dot)) { throw 'Dynamic invocation in rehearsal' }
            if ($script:reviewedInstallerCommands -notcontains $name -and $script:bindings.Values -notcontains $name) { throw "Unexpected rehearsal command: $name" }
        }
        foreach ($name in $script:bindings.Keys) {
            $oldCount = @($boundCalls | Where-Object { $_.GetCommandName() -eq $name }).Count
            $newCount = @($boundCalls | Where-Object { $_.GetCommandName() -eq $script:bindings[$name] }).Count
            if ($oldCount -ne 0 -or $newCount -ne $script:bindingCounts[$name]) { throw "Rehearsal count changed: $name" }
        }
        $script:boundInstallerProjection = $bound
    $script:installerProjection = $icopy
    }
    It 'rejects unexpected or qualified commands in the static gate' {
        (Test-FixtureInstallerCommands @('Copy-Item')) | Should -BeTrue
        (Test-FixtureInstallerCommands @('Copy-Item', 'Invoke-Unreviewed')) | Should -BeFalse
        (Test-FixtureInstallerCommands @('Microsoft.PowerShell.Management\Copy-Item')) | Should -BeFalse
        (Test-FixtureInstallerCommands @('')) | Should -BeFalse
    }
    It 'rehearses reviewed call renames with the blocker intact' {
        $script:boundInstallerProjection | Should -Match 'Installer projection incomplete: stubs not installed'
        $script:bindings.Count | Should -Be 13
        foreach ($name in $script:bindings.Keys) {
            $script:bindingCounts[$name] | Should -BeGreaterThan 0
        }
    }
    It 'retains the execution blocker until stubs are reviewed' {
        $script:installerProjection | Should -Match 'Installer projection incomplete: stubs not installed'
    }
}

Describe 'Fixture filesystem stubs' {
    BeforeAll {
        $global:AzFixtureRoot = Join-Path $TestDrive ('fixture-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($global:AzFixtureRoot)
        $global:AzFixtureStage = Join-Path $global:AzFixtureRoot 'stage.bin'
        $global:AzFixtureInstalled = Join-Path $global:AzFixtureRoot 'installed.bin'
        [IO.File]::WriteAllText($global:AzFixtureStage, 'selected fixture bytes')
        [IO.File]::WriteAllText($global:AzFixtureInstalled, 'old fixture bytes')
        function New-FixtureDirectory {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$Path, [string]$ItemType, [switch]$Force)
            if ($Path -cne $global:AzFixtureRoot -or $ItemType -cne 'Directory' -or -not $Force) { throw 'Unexpected fixture directory' }
        }
        
    }
    BeforeEach { [IO.File]::WriteAllText($global:AzFixtureInstalled, 'old fixture bytes') }
    It 'accepts only the fixture directory request' {
        { New-FixtureDirectory -Path $global:AzFixtureRoot -ItemType Directory -Force } | Should -Not -Throw
        { New-FixtureDirectory -Path ($global:AzFixtureRoot + '-other') -ItemType Directory -Force } | Should -Throw 'Unexpected fixture directory'
        { New-FixtureDirectory -Path $global:AzFixtureRoot -ItemType File -Force } | Should -Throw 'Unexpected fixture directory'
        { New-FixtureDirectory -Path $global:AzFixtureRoot -ItemType Directory } | Should -Throw 'Unexpected fixture directory'
    }
    It 'rejects unexpected transfer paths and missing force without writing' {
        { Copy-FixtureFile -LiteralPath ($global:AzFixtureStage + '-other') -Destination $global:AzFixtureInstalled -Force } | Should -Throw 'Unexpected fixture transfer'
        { Copy-FixtureFile -LiteralPath $global:AzFixtureStage -Destination ($global:AzFixtureInstalled + '-other') -Force } | Should -Throw 'Unexpected fixture transfer'
        { Copy-FixtureFile -LiteralPath $global:AzFixtureStage -Destination $global:AzFixtureInstalled } | Should -Throw 'Unexpected fixture transfer'
        [IO.File]::ReadAllText($global:AzFixtureInstalled) | Should -BeExactly 'old fixture bytes'
    }
    It 'copies only the selected fixture bytes' {
        Copy-FixtureFile -LiteralPath $global:AzFixtureStage -Destination $global:AzFixtureInstalled -Force -ErrorAction Stop
        [IO.File]::ReadAllText($global:AzFixtureInstalled) | Should -BeExactly 'selected fixture bytes'
    }
    AfterAll { Remove-Variable AzFixtureRoot, AzFixtureStage, AzFixtureInstalled -Scope Global -ErrorAction SilentlyContinue }
}

# Standalone fixture models; not bound to the installer projection.
Describe 'Fixture artifact helper stubs' {
    BeforeAll {
        $global:AzHelperRoot = Join-Path $TestDrive ('helpers-' + [guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($global:AzHelperRoot)
        $global:AzHelperStage = Join-Path $global:AzHelperRoot 'stage.bin'
        $global:AzHelperInstalled = Join-Path $global:AzHelperRoot 'installed.bin'
        [IO.File]::WriteAllText($global:AzHelperStage, 'selected fixture bytes')
        [IO.File]::WriteAllText($global:AzHelperInstalled, 'selected fixture bytes')
        $global:AzHelperHash = (Get-FileHash -LiteralPath $global:AzHelperStage -Algorithm SHA256).Hash
        
        
        
        function Assert-FixtureSignature {
            [CmdletBinding(PositionalBinding=$false)] param([string]$Path, [string[]]$ExpectedPublisher)
            if ($Path -cne $global:AzHelperInstalled -or $null -eq $ExpectedPublisher -or @($ExpectedPublisher).Count -ne 1 -or $ExpectedPublisher[0] -cne 'fixture-publisher') { throw 'Unexpected signature request' }
            return $true
        }
    }
    It 'accepts only the fixture identity' {
        Connect-FixtureAzure | Should -Be 'fixture connection'
        Connect-FixtureAzure -AccountId 'fixture-client' | Should -Be 'fixture connection'
        { Connect-FixtureAzure -AccountId 'other' } | Should -Throw '*Unexpected identity*'
    }
    It 'accepts only the fixture artifact tuple' {
        $good = @{ StorageAccountName='fixture-account'; ContainerName='fixture-container'; BlobName='fixture-blob'; DestinationDirectory=$global:AzHelperRoot; ExpectedSha256=$global:AzHelperHash; ExpectedPublisher='fixture-publisher'; Force=$true }
        (Get-FixtureArtifact @good).LocalPath | Should -Be $global:AzHelperStage
        foreach ($key in @('StorageAccountName','ContainerName','BlobName','DestinationDirectory','ExpectedSha256','ExpectedPublisher')) {
            $bad = $good.Clone(); $bad[$key] = 'other'
            { Get-FixtureArtifact @bad } | Should -Throw '*Unexpected artifact request*'
        }
        $bad = $good.Clone(); $bad.Force = $false
        { Get-FixtureArtifact @bad } | Should -Throw '*Unexpected artifact request*'
    }
    It 'hashes only fixture bytes and rejects a mismatch' {
        Assert-FixtureHash -Path $global:AzHelperInstalled -ExpectedSha256 $global:AzHelperHash | Should -BeTrue
        { Assert-FixtureHash -Path 'other' -ExpectedSha256 $global:AzHelperHash } | Should -Throw '*Unexpected hash request*'
        { Assert-FixtureHash -Path $global:AzHelperInstalled -ExpectedSha256 'other' } | Should -Throw '*Unexpected hash request*'
        try {
            [IO.File]::WriteAllText($global:AzHelperInstalled, 'changed fixture bytes')
            { Assert-FixtureHash -Path $global:AzHelperInstalled -ExpectedSha256 $global:AzHelperHash } | Should -Throw '*Fixture hash mismatch*'
        } finally { [IO.File]::WriteAllText($global:AzHelperInstalled, 'selected fixture bytes') }
    }
    It 'models signature requests without validating a real signature' {
        Assert-FixtureSignature -Path $global:AzHelperInstalled -ExpectedPublisher 'fixture-publisher' | Should -BeTrue
        { Assert-FixtureSignature -Path 'other' -ExpectedPublisher 'fixture-publisher' } | Should -Throw '*Unexpected signature request*'
        { Assert-FixtureSignature -Path $global:AzHelperInstalled -ExpectedPublisher 'other' } | Should -Throw '*Unexpected signature request*'
    }
    AfterAll { Remove-Variable AzHelperRoot, AzHelperStage, AzHelperInstalled, AzHelperHash -Scope Global -ErrorAction SilentlyContinue }
}

Describe 'Fixture control helpers only' {
    BeforeAll {
        $global:controlManifest = Join-Path $TestDrive 'fixture-manifest.psd1'
        $global:controlDirectory = Join-Path $TestDrive 'fixture-install'
        $global:controlComponent = @{ ManifestPath = $global:controlManifest }
        $global:controlEvents = [System.Collections.Generic.List[string]]::new()
        function Import-FixtureComponent {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$ManifestPath)
            if ($ManifestPath -cne $global:controlManifest) { throw 'Unexpected manifest' }
            $global:controlEvents.Add('import')
            return $global:controlComponent
        }
        function Assert-FixtureAdministrator {
            [CmdletBinding(PositionalBinding=$false)]
            param()
            $global:controlEvents.Add('admin')
        }
        function Add-FixtureMachinePath {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$Directory)
            if ($Directory -cne $global:controlDirectory) { throw 'Unexpected PATH directory' }
            $global:controlEvents.Add('path')
        }
        function Complete-FixtureCleanup {
            [CmdletBinding(PositionalBinding=$false)]
            param([hashtable]$Component, [switch]$KeepInstallationFiles)
            if (-not [object]::ReferenceEquals($Component,$global:controlComponent)) { throw 'Unexpected component' }
            $global:controlEvents.Add("cleanup:$KeepInstallationFiles")
        }
        function Write-FixtureLog {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$Level, [string]$Message)
            if ($Level -cnotin @('INFO','ERROR') -or [string]::IsNullOrWhiteSpace($Message)) { throw 'Unexpected log' }
            $global:controlEvents.Add("log:$Level")
        }
    }
    BeforeEach { $global:controlEvents.Clear() }
    AfterAll {
        Remove-Variable -Name controlManifest,controlDirectory,controlComponent,controlEvents -Scope Global -ErrorAction SilentlyContinue
    }
    It 'accepts only the fixture manifest and records simulated admin and PATH calls' {
        $found = Import-FixtureComponent -ManifestPath $global:controlManifest
        [object]::ReferenceEquals($found,$global:controlComponent) | Should -BeTrue
        Assert-FixtureAdministrator
        $before = $env:Path
        Add-FixtureMachinePath -Directory $global:controlDirectory
        $env:Path | Should -Be $before
        ($global:controlEvents -join ',') | Should -Be 'import,admin,path'
    }
    It 'rejects missing or unexpected paths without recording an operation' {
        { Import-FixtureComponent -ManifestPath 'outside' } | Should -Throw '*Unexpected manifest*'
        { Import-FixtureComponent } | Should -Throw '*Unexpected manifest*'
        { Add-FixtureMachinePath -Directory 'outside' } | Should -Throw '*Unexpected PATH directory*'
        { Add-FixtureMachinePath } | Should -Throw '*Unexpected PATH directory*'
        $global:controlEvents.Count | Should -Be 0
    }
    It 'records cleanup only for the same fixture component' {
        { Complete-FixtureCleanup -Component @{} } | Should -Throw '*Unexpected component*'
        Complete-FixtureCleanup -Component $global:controlComponent -KeepInstallationFiles:$true
        Complete-FixtureCleanup -Component $global:controlComponent -KeepInstallationFiles:$false
        ($global:controlEvents -join ',') | Should -Be 'cleanup:True,cleanup:False'
    }
    It 'records only expected log levels with non-empty messages' {
        { Write-FixtureLog -Level WARN -Message 'test' } | Should -Throw '*Unexpected log*'
        { Write-FixtureLog -Level INFO -Message '' } | Should -Throw '*Unexpected log*'
        Write-FixtureLog -Level INFO -Message 'test'
        Write-FixtureLog -Level ERROR -Message 'test'
        ($global:controlEvents -join ',') | Should -Be 'log:INFO,log:ERROR'
    }
}

Describe 'Fixture validation delegates only' {
    BeforeAll {
        $script:guardManifest = Join-Path $TestDrive 'bound-manifest.psd1'
        $script:guardParams = @{ ManifestPath = $script:guardManifest; ComponentSnapshot = $script:parameters.ComponentSnapshot }
        $script:previousAllowed = Get-Variable AzCopyAllowedPath -Scope Global -ErrorAction SilentlyContinue
        $script:previousVersion = Get-Variable AzCopyFakeVersion -Scope Global -ErrorAction SilentlyContinue
        $script:previousExit = Get-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
        $script:hadAllowed = $null -ne $script:previousAllowed; $script:oldAllowed = if ($script:hadAllowed) { $script:previousAllowed.Value } else { $null }
        $script:hadVersion = $null -ne $script:previousVersion; $script:oldVersion = if ($script:hadVersion) { $script:previousVersion.Value } else { $null }
        $script:hadExit = $null -ne $script:previousExit; $script:oldExit = if ($script:hadExit) { $script:previousExit.Value } else { $null }
        $script:previousEvents = Get-Variable validationEvents -Scope Global -ErrorAction SilentlyContinue
        $script:hadEvents = $null -ne $script:previousEvents; $script:oldEvents = if ($script:hadEvents) { $script:previousEvents.Value } else { $null }
        $global:AzCopyAllowedPath = $script:fakeExe
        $global:validationEvents = [System.Collections.Generic.List[string]]::new()
        function Assert-FixtureValidationRequest {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$ValidationScriptPath, [hashtable]$Parameters)
            if ($ValidationScriptPath -cne $script:projected -or $null -eq $Parameters -or $Parameters.Count -ne 2 -or $Parameters.ManifestPath -cne $script:guardManifest) { throw 'Unexpected validation request' }
            $s = $Parameters.ComponentSnapshot
            if ($s -isnot [hashtable] -or $s.Count -ne 4 -or $s.Installation -isnot [hashtable] -or $s.Installation.Count -ne 1 -or $s.Installation.InstallDirectory -cne $TestDrive) { throw 'Unexpected validation snapshot' }
            if ($s.Package -isnot [hashtable] -or $s.Package.Count -ne 1 -or $s.Package.Sha256 -cne $script:expectedHash -or $s.Release -isnot [hashtable] -or $s.Release.Count -ne 1 -or $s.Release.Version -cne '10.31') { throw 'Unexpected validation snapshot' }
            $v = $s.Validation
            if ($v -isnot [hashtable] -or $v.Count -ne 5 -or $v.ExpectedExecutable -cne 'azcopy.exe' -or $v.ExpectedPublisher -cne '' -or $v.MinimumVersion -cne '') { throw 'Unexpected validation snapshot' }
            if ($v.RequireSignature -isnot [bool] -or $v.RequireSignature -or $v.RequireMachinePath -isnot [bool] -or $v.RequireMachinePath) { throw 'Unexpected validation snapshot' }
        }
        function Fixture-Compliance {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$ValidationScriptPath, [hashtable]$Parameters)
            Assert-FixtureValidationRequest -ValidationScriptPath $ValidationScriptPath -Parameters $Parameters
            $global:validationEvents.Add('pre')
            return Test-ImageFactoryComponentCompliance -ValidationScriptPath $ValidationScriptPath -Parameters $Parameters
        }
        function Fixture-Validation {
            [CmdletBinding(PositionalBinding=$false)]
            param([string]$ValidationScriptPath, [hashtable]$Parameters)
            Assert-FixtureValidationRequest -ValidationScriptPath $ValidationScriptPath -Parameters $Parameters
            $global:validationEvents.Add('post')
            Invoke-ImageFactoryValidation -ValidationScriptPath $ValidationScriptPath -Parameters $Parameters
        }
    }
    BeforeEach {
        $global:validationEvents.Clear()
        $global:LASTEXITCODE = 0
        $global:AzCopyFakeVersion = '10.31.0'
    }
    It 'rejects unrelated paths or snapshots before delegation' {
        $bad = @{ ManifestPath = $script:guardManifest; ComponentSnapshot = @{} }
        { Fixture-Validation -ValidationScriptPath 'outside' -Parameters $script:guardParams } | Should -Throw '*Unexpected validation request*'
        { Fixture-Compliance -ValidationScriptPath $script:projected -Parameters $bad } | Should -Throw '*Unexpected validation snapshot*'
        $global:validationEvents.Count | Should -Be 0
    }
    It 'delegates precheck and rejects the older fixture version' {
        $global:AzCopyFakeVersion = '10.30.0'
        (Fixture-Compliance -ValidationScriptPath $script:projected -Parameters $script:guardParams) | Should -BeFalse
        ($global:validationEvents -join ',') | Should -Be 'pre'
    }
    It 'delegates postcheck and accepts the selected fixture version' {
        { Fixture-Validation -ValidationScriptPath $script:projected -Parameters $script:guardParams } | Should -Not -Throw
        ($global:validationEvents -join ',') | Should -Be 'post'
    }
    AfterAll {
        if ($script:hadAllowed) { $global:AzCopyAllowedPath = $script:oldAllowed } else { Remove-Variable AzCopyAllowedPath -Scope Global -ErrorAction SilentlyContinue }
        if ($script:hadVersion) { $global:AzCopyFakeVersion = $script:oldVersion } else { Remove-Variable AzCopyFakeVersion -Scope Global -ErrorAction SilentlyContinue }
        if ($script:hadExit) { $global:LASTEXITCODE = $script:oldExit } else { Remove-Variable LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue }
        if ($script:hadEvents) { $global:validationEvents = $script:oldEvents } else { Remove-Variable validationEvents -Scope Global -ErrorAction SilentlyContinue }
    }
}

Describe 'Static fixture call-shape audit (not runtime binding)' {
BeforeAll {
$sourcePath = Join-Path $PSScriptRoot 'AzCopy.install.AzureSelection.Draft.ps1'
$fixturePath = Join-Path $PSScriptRoot 'AzCopy.InstallComposition.WIP.ps1'
$tok = $null; $err = $null
$sourceAst = [Management.Automation.Language.Parser]::ParseFile($sourcePath, [ref]$tok, [ref]$err)
if ($err.Count) { throw 'Installer draft parse failed' }
$tok = $null; $err = $null
$fixtureAst = [Management.Automation.Language.Parser]::ParseFile($fixturePath, [ref]$tok, [ref]$err)
if ($err.Count) { throw 'Fixture file parse failed' }
$calls = @($sourceAst.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true))
$defs = @($fixtureAst.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true))
$map = @{
'Add-ToMachinePath' = 'Add-FixtureMachinePath'
'Assert-ImageFactoryAdministrator' = 'Assert-FixtureAdministrator'
'Assert-ImageFactoryFileHash' = 'Assert-FixtureHash'
'Assert-ImageFactorySignature' = 'Assert-FixtureSignature'
'Complete-ImageFactoryComponentCleanup' = 'Complete-FixtureCleanup'
'Connect-ImageFactoryAzure' = 'Connect-FixtureAzure'
'Copy-Item' = 'Copy-FixtureFile'
'Get-ImageFactoryArtifact' = 'Get-FixtureArtifact'
'Import-ImageFactoryComponent' = 'Import-FixtureComponent'
'Invoke-ImageFactoryValidation' = 'Fixture-Validation'
'New-Item' = 'New-FixtureDirectory'
'Test-ImageFactoryComponentCompliance' = 'Fixture-Compliance'
'Write-ImageFactoryLog' = 'Write-FixtureLog'
}
}
It 'maps calls to unique declarations with compatible named parameters' {
$map.Count | Should -Be 13
@($map.Values | Sort-Object -Unique).Count | Should -Be 13
foreach ($name in $map.Keys) {
$hit = @($calls | Where-Object { $_.GetCommandName() -eq $name })
$def = @($defs | Where-Object { $_.Name -eq $map[$name] })
if ($hit.Count -lt 1 -or $def.Count -ne 1) { throw "Missing call or unique fixture declaration: $name" }
$declared = @($def[0].Body.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })
foreach ($call in $hit) {
$used = @($call.CommandElements | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] } | ForEach-Object { $_.ParameterName })
foreach ($parameter in $used) {
if ($name -eq 'Copy-Item' -and $parameter -eq 'ErrorAction') {
$attributes = @($def[0].Body.ParamBlock.Attributes | ForEach-Object { $_.TypeName.Name })
if ($attributes -notcontains 'CmdletBinding') { throw 'Copy fixture lacks common parameters' }
} elseif ($declared -notcontains $parameter) { throw "$name fixture lacks named parameter $parameter" }
}
}
}
}
}
