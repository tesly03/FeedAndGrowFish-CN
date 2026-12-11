param(
    [Parameter(Mandatory = $true)]
    [string]$GameDir,
    [string]$OutPath = ''
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$srcPath = Join-Path (Join-Path $repoRoot 'src') 'FeedGrowChineseRuntime.cs'
$managed = Join-Path (Join-Path $GameDir 'Feed and Grow_Data') 'Managed'

if (-not (Test-Path -LiteralPath $srcPath)) {
    throw "Source file not found: $srcPath"
}
if (-not (Test-Path -LiteralPath $managed)) {
    throw "Game Managed folder not found: $managed"
}

$sysRoot = if (-not [string]::IsNullOrWhiteSpace($env:SystemRoot)) { $env:SystemRoot } else { 'C:\Windows' }
$cscCandidates = @(
    (Join-Path $sysRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
    (Join-Path $sysRoot 'Microsoft.NET\Framework\v4.0.30319\csc.exe')
)
$csc = $null
foreach ($candidate in $cscCandidates) {
    if (Test-Path -LiteralPath $candidate) {
        $csc = $candidate
        break
    }
}
if (-not $csc) {
    throw ("Windows .NET Framework 4.x csc.exe not found in: " + ($cscCandidates -join ', '))
}

$requiredRefs = @(
    'mscorlib.dll',
    'System.dll',
    'System.Core.dll',
    'Assembly-CSharp.dll',
    'UnityEngine.dll',
    'UnityEngine.UI.dll'
)
foreach ($refDll in $requiredRefs) {
    $refPath = Join-Path $managed $refDll
    if (-not (Test-Path -LiteralPath $refPath)) {
        throw "Required game reference assembly not found: $refPath"
    }
}

if ([string]::IsNullOrWhiteSpace($OutPath)) {
    $distDir = Join-Path $repoRoot 'dist'
    New-Item -ItemType Directory -Force -Path $distDir | Out-Null
    $OutPath = Join-Path $distDir 'FeedGrowChineseRuntime.dll'
} else {
    $parent = Split-Path -Parent $OutPath
    if ($parent) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
}

Write-Host "Compiling FeedGrowChineseRuntime.dll against game's Mono 3.5 BCL using $csc ..."
& $csc /nologo /noconfig /nostdlib /utf8output /codepage:65001 /target:library /platform:anycpu /optimize+ `
    /out:"$OutPath" `
    /reference:"$(Join-Path $managed 'mscorlib.dll')" `
    /reference:"$(Join-Path $managed 'System.dll')" `
    /reference:"$(Join-Path $managed 'System.Core.dll')" `
    /reference:"$(Join-Path $managed 'Assembly-CSharp.dll')" `
    /reference:"$(Join-Path $managed 'UnityEngine.dll')" `
    /reference:"$(Join-Path $managed 'UnityEngine.UI.dll')" `
    "$srcPath"

if ($LASTEXITCODE -ne 0) {
    throw "Compilation failed with exit code $LASTEXITCODE"
}

$hash = (Get-FileHash -LiteralPath $OutPath -Algorithm SHA256).Hash.ToUpperInvariant()
$asmName = [System.Reflection.AssemblyName]::GetAssemblyName($OutPath)
Write-Host "Build succeeded: $OutPath"
Write-Host "Assembly: $($asmName.Name) v$($asmName.Version)"
Write-Host "SHA-256: $hash"
