param(
    [string]$GameDir = '',
    [string]$XUnityZipPath = '',
    [switch]$NonInteractive,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$packageRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'PatchCommon.ps1')

Write-Host '============================================================'
Write-Host "  Feed and Grow: Fish Chinese Patch ($($script:PatchVersion))"
Write-Host "  Target game baseline: $($script:SupportedGameVersion)"
Write-Host '============================================================'

try {
    Invoke-ChinesePatchInstall `
        -PackageRoot $packageRoot `
        -ScriptsRoot $PSScriptRoot `
        -GameDir $GameDir `
        -XUnityZipPath $XUnityZipPath `
        -NonInteractive:$NonInteractive `
        -Force:$Force | Out-Null

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Green
    Write-Host '  Installation complete! Launch Feed and Grow: Fish normally.' -ForegroundColor Green
    Write-Host "  To uninstall safely anytime, close the game and run $($script:UninstallCmdFileName)." -ForegroundColor Green
    Write-Host '============================================================' -ForegroundColor Green
    exit 0
} catch {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Red
    Write-Host "  Installation failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host '============================================================' -ForegroundColor Red
    exit 1
}
