function Complete-ImageFactoryComponentCleanup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [object]$Component,

        [Parameter()]
        [switch]$KeepInstallationFiles
    )

    if ($KeepInstallationFiles) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Installation files will be retained because ' +
                'KeepInstallationFiles was specified.'
            )

        return
    }

    if (-not $Component.Behaviour.CleanupPackage) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                'Installation files will be retained because ' +
                'component cleanup is disabled.'
            )

        return
    }

    $workingDirectory = [string](
        $Component.Installation.WorkingDirectory
    )

    if ([string]::IsNullOrWhiteSpace($workingDirectory)) {
        throw (
            'Installation.WorkingDirectory is not defined ' +
            'in the component manifest.'
        )
    }

    if (-not (
        Test-Path `
            -LiteralPath $workingDirectory
    )) {
        Write-ImageFactoryLog `
            -Level INFO `
            -Message (
                "Cleanup is not required because '$workingDirectory' " +
                'does not exist.'
            )

        return
    }

    Write-ImageFactoryLog `
        -Level INFO `
        -Message (
            "Cleaning component working directory '$workingDirectory'."
        )

    Remove-ImageFactoryTemporaryFile `
        -Path $workingDirectory
}