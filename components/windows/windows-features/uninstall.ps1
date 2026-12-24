<#
.SYNOPSIS
Windows feature removal guard.

.DESCRIPTION
Windows features managed by the enterprise image baseline are shared
platform dependencies and are not automatically removed.

.EXITCODES
1  Removal is intentionally blocked.
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module ImageFactory.Component `
    -ErrorAction Stop

Write-ImageFactoryLog `
    -Level WARN `
    -Message (
        'Windows feature removal is intentionally disabled. ' +
        'Shared Windows platform features must not be removed through ' +
        'an individual component uninstall workflow.'
    )

exit 1