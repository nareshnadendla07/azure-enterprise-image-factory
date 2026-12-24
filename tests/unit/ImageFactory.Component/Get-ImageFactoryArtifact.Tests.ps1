BeforeAll {
    $modulePath = Join-Path `
        $PSScriptRoot `
        '..\..\..\modules\ImageFactory.Component\ImageFactory.Component.psd1'

    Import-Module $modulePath -Force

    # Create a correctly typed Azure Storage context for mocked blob commands.
    $script:mockStorageContext = New-AzStorageContext `
        -Local `
        -ErrorAction Stop
}

Describe 'Get-ImageFactoryArtifact' {

    BeforeEach {
        $script:destinationDirectory = Join-Path `
            $TestDrive `
            'downloads'

        Mock `
            -CommandName New-AzStorageContext `
            -ModuleName ImageFactory.Component `
            -MockWith {
                return $script:mockStorageContext
            }

        Mock `
            -CommandName Get-AzStorageBlobContent `
            -ModuleName ImageFactory.Component `
            -MockWith {
                Set-Content `
                    -LiteralPath $Destination `
                    -Value 'approved test package' `
                    -Encoding UTF8

                [PSCustomObject]@{
                    Name = $Blob
                }
            }

        Mock `
            -CommandName Assert-ImageFactoryFileHash `
            -ModuleName ImageFactory.Component `
            -MockWith {
                return $true
            }

        Mock `
            -CommandName Assert-ImageFactorySignature `
            -ModuleName ImageFactory.Component `
            -MockWith {
                return $true
            }
    }

    It 'creates the destination directory when it does not exist' {

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        $destinationDirectory |
            Should -Exist
    }

    It 'creates an Azure Storage context using the connected account' {

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        Should -Invoke `
            -CommandName New-AzStorageContext `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $StorageAccountName -eq 'teststorage' -and
                $UseConnectedAccount -eq $true
            }
    }

    It 'downloads the requested blob' {

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        Should -Invoke `
            -CommandName Get-AzStorageBlobContent `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $Container -eq 'installers' -and
                $Blob -eq 'test.exe'
            }
    }

    It 'returns the downloaded local path' {

        $result = Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        $result.LocalPath |
            Should -Be (
                Join-Path `
                    $destinationDirectory `
                    'test.exe'
            )
    }

    It 'returns the blob and container names' {

        $result = Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        $result.BlobName |
            Should -Be 'test.exe'

        $result.ContainerName |
            Should -Be 'installers'
    }

    It 'returns a non-zero file size' {

        $result = Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        $result.SizeBytes |
            Should -BeGreaterThan 0
    }

    It 'runs SHA-256 validation when ExpectedSha256 is supplied' {

        $hash = 'A' * 64

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -ExpectedSha256 $hash `
            -Force

        Should -Invoke `
            -CommandName Assert-ImageFactoryFileHash `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $ExpectedSha256 -eq $hash
            }
    }

    It 'does not run SHA-256 validation when ExpectedSha256 is omitted' {

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        Should -Invoke `
            -CommandName Assert-ImageFactoryFileHash `
            -ModuleName ImageFactory.Component `
            -Times 0 `
            -Exactly
    }

    It 'runs Authenticode validation when ExpectedPublisher is supplied' {

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -ExpectedPublisher 'Microsoft Corporation' `
            -Force

        Should -Invoke `
            -CommandName Assert-ImageFactorySignature `
            -ModuleName ImageFactory.Component `
            -Times 1 `
            -Exactly `
            -ParameterFilter {
                $ExpectedPublisher -eq 'Microsoft Corporation'
            }
    }

    It 'does not run Authenticode validation when ExpectedPublisher is omitted' {

        Get-ImageFactoryArtifact `
            -StorageAccountName 'teststorage' `
            -ContainerName 'installers' `
            -BlobName 'test.exe' `
            -DestinationDirectory $destinationDirectory `
            -Force

        Should -Invoke `
            -CommandName Assert-ImageFactorySignature `
            -ModuleName ImageFactory.Component `
            -Times 0 `
            -Exactly
    }

    It 'throws when Azure Storage context creation fails' {

        Mock `
            -CommandName New-AzStorageContext `
            -ModuleName ImageFactory.Component `
            -MockWith {
                throw 'Storage context failure.'
            }

        {
            Get-ImageFactoryArtifact `
                -StorageAccountName 'teststorage' `
                -ContainerName 'installers' `
                -BlobName 'test.exe' `
                -DestinationDirectory $destinationDirectory `
                -Force
        } |
            Should -Throw
    }

    It 'throws when blob download fails' {

        Mock `
            -CommandName Get-AzStorageBlobContent `
            -ModuleName ImageFactory.Component `
            -MockWith {
                throw 'Blob download failure.'
            }

        {
            Get-ImageFactoryArtifact `
                -StorageAccountName 'teststorage' `
                -ContainerName 'installers' `
                -BlobName 'test.exe' `
                -DestinationDirectory $destinationDirectory `
                -Force
        } |
            Should -Throw
    }

    It 'throws when the downloaded file is empty' {

        Mock `
            -CommandName Get-AzStorageBlobContent `
            -ModuleName ImageFactory.Component `
            -MockWith {
                param(
                    $Destination
                )

                New-Item `
                    -Path $Destination `
                    -ItemType File `
                    -Force |
                Out-Null
            }

        {
            Get-ImageFactoryArtifact `
                -StorageAccountName 'teststorage' `
                -ContainerName 'installers' `
                -BlobName 'test.exe' `
                -DestinationDirectory $destinationDirectory `
                -Force
        } |
            Should -Throw
    }
}