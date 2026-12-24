BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../modules/ImageFactory.Component/ImageFactory.Component.psd1') -Force -ErrorAction Stop
    function global:Read-S3Object { [CmdletBinding()] param($BucketName, $Key, $Region, $File) throw 'Unexpected unmocked S3 call' }
}
AfterAll { Remove-Item Function:\global:Read-S3Object -ErrorAction SilentlyContinue }
Describe 'S3 artifact' {
    BeforeEach {
        $script:dir = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $script:dir | Out-Null
        $fixture = Join-Path $TestDrive 'fixture.bin'
        [System.IO.File]::WriteAllText($fixture, 'fixture')
        $hash = (Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash
        $script:request = @{ BucketName = 'example-bucket'; Key = 'release/../app.exe'; Region = 'us-east-1'; DestinationDirectory = $script:dir; FileName = 'app.exe'; ExpectedSha256 = $hash }
        Mock Read-S3Object -ModuleName ImageFactory.Component { [System.IO.File]::WriteAllText($File, 'fixture') }
    }
    It 'passes the opaque key and returns only verified bytes' {
        $result = Get-ImageFactoryS3Artifact @request
        $result.LocalPath | Should -Be (Join-Path $dir 'app.exe')
        [System.IO.File]::ReadAllText($result.LocalPath) | Should -Be 'fixture'
        @(Get-ChildItem -LiteralPath $dir -Force).Count | Should -Be 1
        Should -Invoke Read-S3Object -ModuleName ImageFactory.Component -Times 1 -Exactly -ParameterFilter { $BucketName -eq 'example-bucket' -and $Key -eq 'release/../app.exe' -and $Region -eq 'us-east-1' }
    }
    It 'rejects a mismatched hash and removes the temporary file' {
        $request.ExpectedSha256 = '0' * 64
        { Get-ImageFactoryS3Artifact @request } | Should -Throw '*mismatch*'
        @(Get-ChildItem -LiteralPath $dir -Force).Count | Should -Be 0
    }
    It 'cleans a partial download after an error' {
        Mock Read-S3Object -ModuleName ImageFactory.Component { [System.IO.File]::WriteAllText($File, 'partial'); throw 'download failed' }
        { Get-ImageFactoryS3Artifact @request } | Should -Throw '*download failed*'
        @(Get-ChildItem -LiteralPath $dir -Force).Count | Should -Be 0
    }
    It 'does not overwrite an existing destination' {
        $target = Join-Path $dir 'app.exe'
        [System.IO.File]::WriteAllText($target, 'sentinel')
        { Get-ImageFactoryS3Artifact @request } | Should -Throw
        [System.IO.File]::ReadAllText($target) | Should -Be 'sentinel'
        @(Get-ChildItem -LiteralPath $dir -Force).Count | Should -Be 1
    }
    It 'rejects unsafe local names and malformed hashes before retrieval' {
        foreach ($name in @('../escape.exe', 'C:\escape.exe', 'CON.txt', 'tail.')) {
            $request.FileName = $name
            { Get-ImageFactoryS3Artifact @request } | Should -Throw
        }
        $request.FileName = 'app.exe'; $request.ExpectedSha256 = 'bad'
        { Get-ImageFactoryS3Artifact @request } | Should -Throw
        Should -Invoke Read-S3Object -ModuleName ImageFactory.Component -Times 0 -Exactly
        @(Get-ChildItem -LiteralPath $dir -Force).Count | Should -Be 0
    }
}
