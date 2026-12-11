$ErrorActionPreference = 'Stop'
$backupRoot = $PSScriptRoot
$gameRoot = [System.IO.Path]::GetFullPath((Join-Path $backupRoot '..'))
$exePath = Join-Path $gameRoot 'Feed and Grow.exe'
$managed = Join-Path $gameRoot 'Feed and Grow_Data\Managed'

$running = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    try { $_.Path -eq $exePath } catch { $false }
}
if ($running) {
    Write-Host 'Please close Feed and Grow: Fish before uninstalling the Chinese patch.'
    exit 2
}

$originalManaged = Join-Path $backupRoot 'pre-reipatcher\Feed and Grow_Data\Managed'
$assemblyBackup = Join-Path $originalManaged 'Assembly-CSharp.dll'
$unityBackup = Join-Path $originalManaged 'UnityEngine.dll'
if (-not (Test-Path -LiteralPath $assemblyBackup) -or -not (Test-Path -LiteralPath $unityBackup)) {
    Write-Host 'Original assembly backups are missing. No files were changed.'
    exit 3
}

Copy-Item -LiteralPath $assemblyBackup -Destination (Join-Path $managed 'Assembly-CSharp.dll') -Force
Copy-Item -LiteralPath $unityBackup -Destination (Join-Path $managed 'UnityEngine.dll') -Force

$removePaths = @(
    (Join-Path $gameRoot 'AutoTranslator'),
    (Join-Path $managed 'FeedGrowChineseRuntime.dll'),
    (Join-Path $managed '0Harmony.dll'),
    (Join-Path $managed 'ExIni.dll'),
    (Join-Path $managed 'MonoMod.RuntimeDetour.dll'),
    (Join-Path $managed 'MonoMod.Utils.dll'),
    (Join-Path $managed 'XUnity.AutoTranslator.Plugin.Core.dll'),
    (Join-Path $managed 'XUnity.AutoTranslator.Plugin.ExtProtocol.dll'),
    (Join-Path $managed 'XUnity.Common.dll'),
    (Join-Path $managed 'XUnity.ResourceRedirector.dll'),
    (Join-Path $managed 'Translators')
)
foreach ($path in $removePaths) {
    if (Test-Path -LiteralPath $path) {
        Remove-Item -LiteralPath $path -Recurse -Force -Confirm:$false
    }
}

Write-Host 'Chinese patch removed. Original game assemblies have been restored.'
Write-Host 'The ChinesePatchBackup folder was kept for recovery.'
