param(
    [Parameter(Mandatory = $true)]
    [string]$GameDir,
    [string]$OutPath = ""
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$srcPath = Join-Path $repoRoot 'src\FeedGrowChineseRuntime.cs'
$managed = Join-Path $GameDir 'Feed and Grow_Data\Managed'

if (-not (Test-Path -LiteralPath $srcPath)) {
    throw "Source file not found: $srcPath"
}
if (-not (Test-Path -LiteralPath $managed)) {
    throw "Game Managed folder not found: $managed"
}

$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) {
    throw "Windows .NET Framework 64-bit csc.exe not found at $csc"
}

if ([string]::IsNullOrWhiteSpace($OutPath)) {
    $distDir = Join-Path $repoRoot 'dist'
    New-Item -ItemType Directory -Force -Path $distDir | Out-Null
    $OutPath = Join-Path $distDir 'FeedGrowChineseRuntime.dll'
} else {
    $parent = Split-Path -Parent $OutPath
    if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
}

Write-Host "Compiling FeedGrowChineseRuntime.dll against game's Mono 3.5 BCL..."
& $csc /nologo /noconfig /nostdlib /target:library /platform:anycpu /optimize+ `
    /out:"$OutPath" `
    /reference:"$managed\mscorlib.dll" `
    /reference:"$managed\System.dll" `
    /reference:"$managed\System.Core.dll" `
    /reference:"$managed\Assembly-CSharp.dll" `
    /reference:"$managed\UnityEngine.dll" `
    /reference:"$managed\UnityEngine.UI.dll" `
    "$srcPath"

if ($LASTEXITCODE -ne 0) {
    throw "Compilation failed with exit code $LASTEXITCODE"
}

$hash = (Get-FileHash -LiteralPath $OutPath -Algorithm SHA256).Hash
Write-Host "Build succeeded: $OutPath"
Write-Host "SHA-256: $hash"
