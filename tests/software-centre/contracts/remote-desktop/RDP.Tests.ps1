BeforeAll {
    $source = Join-Path $PSScriptRoot '..\..\..\..\components/windows/remote-desktop-logon/RDP.ps1'
    $code = [IO.File]::ReadAllText((Resolve-Path $source))
    $adminPattern = '(?m)^    if \(-not \$principal\.IsInRole.*$'
    $processPattern = '(?m)^    \$process = Start-Process.*$'
    if ([regex]::Matches($code, $adminPattern).Count -ne 1 -or [regex]::Matches($code, $processPattern).Count -ne 1) { throw 'Fixture replacement targets changed.' }
    $fixtureCode = [regex]::Replace($code, $adminPattern, '    # Elevation bypassed only in this test copy.')
    $fixtureCode = [regex]::Replace($fixtureCode, $processPattern, '    $process = Invoke-FakeMsi -FilePath $msiexec -ArgumentList $arguments')
    if ($fixtureCode -match 'Start-Process') { throw 'Unsafe fixture.' }
    function global:Invoke-FakeMsi {
        param($FilePath, $ArgumentList)
        $global:FakeCalls++
        $global:FakeArgs = $ArgumentList
        if ($global:FakeInstalls) { $global:Installed = $true }
        [pscustomobject]@{ ExitCode = $global:FakeExit }
    }
}
AfterAll { Remove-Item Function:\global:Invoke-FakeMsi -ErrorAction SilentlyContinue }
Describe 'RDP installer (isolated fixture)' {
    BeforeEach {
        $global:Installed = $false; $global:FakeCalls = 0; $global:FakeExit = 0; $global:FakeInstalls = $true
        $global:ActualHash = 'A' * 64
        $cert = [pscustomobject]@{}
        $cert | Add-Member ScriptMethod GetNameInfo { param($type, $issuer) 'Microsoft Corporation' }
        $global:Signature = [pscustomobject]@{ Status = 'Valid'; SignerCertificate = $cert }
        $fixture = Join-Path $TestDrive 'RDP-fixture.ps1'
        [IO.File]::WriteAllText($fixture, $fixtureCode)
        $msi = Join-Path $TestDrive 'RemoteDesktop_1.2.6676.0_x64.msi'
        Set-Content -LiteralPath $msi -Value 'fake MSI' -Force
        Mock Get-ItemProperty { if ($global:Installed) { [pscustomobject]@{ DisplayName='Remote Desktop'; Publisher='Microsoft Corporation'; DisplayVersion='1.2.6676.0' } } }
        Mock Get-FileHash { [pscustomobject]@{ Hash=$global:ActualHash } }
        Mock Get-AuthenticodeSignature { $global:Signature }
    }
    It 'skips a compliant installation' {
        $global:Installed = $true
        & $fixture -MsiPath $msi
        $LASTEXITCODE | Should -Be 0
        $global:FakeCalls | Should -Be 0
    }
    It 'rejects a missing or mismatched hash before launching' {
        & $fixture -MsiPath $msi
        $LASTEXITCODE | Should -Be 1
        & $fixture -MsiPath $msi -ExpectedSha256 ('B' * 64)
        $LASTEXITCODE | Should -Be 1
        $global:FakeCalls | Should -Be 0
    }
    It 'rejects an invalid signature' { $global:Signature.Status = 'NotSigned'; & $fixture -MsiPath $msi -ExpectedSha256 ('A' * 64); $LASTEXITCODE | Should -Be 1; $global:FakeCalls | Should -Be 0 }
    It 'installs silently and checks the result' { & $fixture -MsiPath $msi -ExpectedSha256 ('A' * 64); $LASTEXITCODE | Should -Be 0; $global:FakeCalls | Should -Be 1; $global:FakeArgs | Should -Contain '/qn'; $global:FakeArgs | Should -Contain '/norestart'; $global:Installed | Should -BeTrue }
    It 'propagates a reboot code' { $global:FakeExit = 3010; & $fixture -MsiPath $msi -ExpectedSha256 ('A' * 64); $LASTEXITCODE | Should -Be 3010; $global:FakeCalls | Should -Be 1 }
    It 'fails if post-install validation fails' { $global:FakeInstalls = $false; & $fixture -MsiPath $msi -ExpectedSha256 ('A' * 64); $LASTEXITCODE | Should -Be 1; $global:FakeCalls | Should -Be 1 }
}