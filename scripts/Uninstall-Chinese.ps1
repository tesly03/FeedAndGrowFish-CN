param(
    [switch]$ForceRestore,
    [switch]$DeferredSelfDelete
)

$ErrorActionPreference = 'Stop'

$backupRoot = $PSScriptRoot
$commonPath = Join-Path $backupRoot 'PatchCommon.ps1'
if (-not (Test-Path -LiteralPath $commonPath)) {
    throw "Required helper not found: $commonPath"
}
. $commonPath

Write-Host '============================================================'
Write-Host "  Feed and Grow: Fish Chinese Patch Uninstaller ($($script:PatchVersion))"
Write-Host '============================================================'

try {
    Invoke-ChinesePatchUninstall `
        -BackupRoot $backupRoot `
        -ForceRestore:$ForceRestore `
        -DeferredSelfDelete:$DeferredSelfDelete | Out-Null
    exit 0
} catch {
    Write-Host ''
    Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
