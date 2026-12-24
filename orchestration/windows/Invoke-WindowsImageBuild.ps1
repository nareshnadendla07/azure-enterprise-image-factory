function Invoke-WindowsComponent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ComponentId,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ComponentsRoot,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$StorageAccountName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ResourceGroupName
    )

    $componentFolder = Join-Path `
        -Path $ComponentsRoot `
        -ChildPath $ComponentId

    if (-not (Test-Path -LiteralPath $componentFolder -PathType Container)) {
        throw "Component folder was not found: '$componentFolder'"
    }

    $componentPath = Join-Path `
        -Path $componentFolder `
        -ChildPath 'component.psd1'

    if (-not (Test-Path -LiteralPath $componentPath -PathType Leaf)) {
        throw "Component definition was not found: '$componentPath'"
    }

    $component = Import-PowerShellDataFile `
        -LiteralPath $componentPath

    if ($component.Component.Id -ne $ComponentId) {
        throw (
            "Component ID mismatch. Folder name is '$ComponentId', " +
            "but component.psd1 contains '$($component.Component.Id)'."
        )
    }

    $installScriptName = $component.Scripts.Install

    if ([string]::IsNullOrWhiteSpace($installScriptName)) {
        throw "Install script is not defined for component '$ComponentId'."
    }

    $installScript = Join-Path `
        -Path $componentFolder `
        -ChildPath $installScriptName

    if (-not (Test-Path -LiteralPath $installScript -PathType Leaf)) {
        throw "Install script was not found: '$installScript'"
    }

    Write-Host "Installing component: $ComponentId"

    & $installScript `
        -StorageAccountName $StorageAccountName `
        -ResourceGroupName $ResourceGroupName `
        -ContainerName $component.Package.Container `
        -BlobName $component.Package.BlobName `
        -ExpectedSha256 $component.Package.Sha256 `
        -ExpectedPublisher $component.Package.ExpectedPublisher `
        -MinimumVersion $component.Release.MinimumVersion `
        -WorkingDirectory $component.Installation.WorkingDirectory

    $exitCode = $LASTEXITCODE

    switch ($exitCode) {
        0 {
            Write-Host "Component '$ComponentId' installed successfully."
        }

        3010 {
            Write-Warning (
                "Component '$ComponentId' installed successfully, " +
                'but a reboot is required.'
            )
        }

        default {
            throw (
                "Component '$ComponentId' installation failed " +
                "with exit code $exitCode."
            )
        }
    }

    return $exitCode
}