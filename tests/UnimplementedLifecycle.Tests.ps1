Describe 'Unimplemented lifecycle scripts' {
    It 'fails explicitly for each remaining pure TODO stub' {
        $root = Join-Path $PSScriptRoot '..\components\windows'
        $files = @(Get-ChildItem -LiteralPath $root -Recurse -Filter '*.ps1' | Where-Object { Select-String -LiteralPath $_.FullName -SimpleMatch '# TODO: Implement' -Quiet })
        $safePattern = '\A\[CmdletBinding\(\)\]\r?\nparam\(\)\r?\n\r?\nSet-StrictMode -Version Latest\r?\n\$ErrorActionPreference = "Stop"\r?\n\r?\n# TODO: Implement [^\r\n]+\r?\nthrow "Component lifecycle is not implemented: \$PSCommandPath"\r?\n?\z'
        $i = 0
        foreach ($file in $files) {
            $content = Get-Content -LiteralPath $file.FullName -Raw
            if ($content -notmatch $safePattern) { throw "Unexpected TODO stub; refusing to execute: $($file.FullName)" }
            $i += 1
            $copy = Join-Path $TestDrive ("stub-{0}.ps1" -f $i)
            Set-Content -LiteralPath $copy -Value $content -NoNewline -Encoding UTF8
            { & $copy } | Should -Throw -ExpectedMessage '*Component lifecycle is not implemented:*'
        }
    }
}