param(
    [string]$GameDir = ""
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$packageRoot = Split-Path -Parent $PSScriptRoot
$reipatcherUrl = 'https://github.com/bbepis/XUnity.AutoTranslator/releases/download/v5.3.0/XUnity.AutoTranslator-ReiPatcher-5.3.0.zip'
$expectedExeSha = '020202CCA85D7C01003B8B062EEF89B9D7DA92C622977EDFD5B6F8FB5F61586A'
$expectedOrigAsmSha = '56C953519BAEA635FED1A33EDA8B1C604B47686BE07398521117ACFFC0F216B6'
$expectedPatchedAsmSha = '18F3FEBDDCE972F51BB962132EB20F0AF66C0FD6B2BD6958832B38FB3E7A4639'

function Find-GameDirectory {
    param([string]$Hint)
    if (-not [string]::IsNullOrWhiteSpace($Hint)) {
        $trimmed = $Hint.Trim().Trim('"')
        if (Test-Path -LiteralPath (Join-Path $trimmed 'Feed and Grow.exe')) {
            return [System.IO.Path]::GetFullPath($trimmed)
        }
    }

    if (Test-Path -LiteralPath (Join-Path $packageRoot 'Feed and Grow.exe')) {
        return $packageRoot
    }

    $candidates = New-Object System.Collections.Generic.List[string]
    $candidates.Add('C:\Program Files (x86)\Steam\steamapps\common\Feed and Grow Fish')
    $candidates.Add('C:\Program Files\Steam\steamapps\common\Feed and Grow Fish')
    $candidates.Add('D:\Steam\steamapps\common\Feed and Grow Fish')
    $candidates.Add('D:\SteamLibrary\steamapps\common\Feed and Grow Fish')
    $candidates.Add('E:\SteamLibrary\steamapps\common\Feed and Grow Fish')

    try {
        $steamPath = (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue).SteamPath
        if ($steamPath) {
            $steamPath = $steamPath.Replace('/', '\')
            $candidates.Add((Join-Path $steamPath 'steamapps\common\Feed and Grow Fish'))
            $vdf = Join-Path $steamPath 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                $content = Get-Content -LiteralPath $vdf -Raw -Encoding UTF8
                $matches = [regex]::Matches($content, '"path"\s+"([^"]+)"')
                foreach ($m in $matches) {
                    $libPath = $m.Groups[1].Value.Replace('\\', '\')
                    $candidates.Add((Join-Path $libPath 'steamapps\common\Feed and Grow Fish'))
                }
            }
        }
    } catch { }

    foreach ($dir in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $dir 'Feed and Grow.exe')) {
            return [System.IO.Path]::GetFullPath($dir)
        }
    }
    return $null
}

Write-Host '============================================================'
Write-Host '  Feed and Grow: Fish (early access - v. 0.14.3/3) Chinese Patch'
Write-Host '============================================================'

$resolvedDir = Find-GameDirectory -Hint $GameDir
while (-not $resolvedDir) {
    $inputDir = Read-Host 'Please enter or paste your "Feed and Grow Fish" game folder path'
    $resolvedDir = Find-GameDirectory -Hint $inputDir
    if (-not $resolvedDir) {
        Write-Host 'Could not find "Feed and Grow.exe" in that folder. Please try again.' -ForegroundColor Yellow
    }
}

$exePath = Join-Path $resolvedDir 'Feed and Grow.exe'
$managed = Join-Path $resolvedDir 'Feed and Grow_Data\Managed'
$asmPath = Join-Path $managed 'Assembly-CSharp.dll'
$unityPath = Join-Path $managed 'UnityEngine.dll'
$backupRoot = Join-Path $resolvedDir 'ChinesePatchBackup'

Write-Host "Game directory: $resolvedDir"

# 1. Check running process
$running = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    try { $_.Path -eq $exePath } catch { $false }
}
if ($running) {
    throw 'Feed and Grow: Fish is currently running. Please close the game first and re-run the installer.'
}

# 2. Check version SHA-256
$curExeSha = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash
$curAsmSha = (Get-FileHash -LiteralPath $asmPath -Algorithm SHA256).Hash
if ($curExeSha -ne $expectedExeSha -or ($curAsmSha -ne $expectedOrigAsmSha -and $curAsmSha -ne $expectedPatchedAsmSha)) {
    Write-Host ''
    Write-Host '[WARNING] Game binary SHA-256 does not match tested version (early access - v. 0.14.3/3)!' -ForegroundColor Yellow
    Write-Host "  Observed Feed and Grow.exe : $curExeSha"
    Write-Host "  Expected Feed and Grow.exe : $expectedExeSha"
    Write-Host "  Observed Assembly-CSharp   : $curAsmSha"
    $ans = Read-Host 'Continue anyway? A backup will be created first [y/N]'
    if ($ans -notin @('y', 'Y', 'yes', 'YES')) {
        Write-Host 'Installation cancelled by user.'
        exit 1
    }
} else {
    Write-Host '[OK] Verified supported game version: early access - v. 0.14.3/3' -ForegroundColor Green
}

# 3. Backup original pristine assemblies (only if backup does not already exist)
$preReiDir = Join-Path $backupRoot 'pre-reipatcher'
$preReiManaged = Join-Path $preReiDir 'Feed and Grow_Data\Managed'
if (-not (Test-Path -LiteralPath (Join-Path $preReiManaged 'Assembly-CSharp.dll'))) {
    Write-Host 'Backing up original game assemblies to ChinesePatchBackup\pre-reipatcher...'
    New-Item -ItemType Directory -Force -Path $preReiManaged | Out-Null
    Copy-Item -LiteralPath $exePath -Destination (Join-Path $preReiDir 'Feed and Grow.exe') -Force
    Copy-Item -LiteralPath $asmPath -Destination (Join-Path $preReiManaged 'Assembly-CSharp.dll') -Force
    Copy-Item -LiteralPath $unityPath -Destination (Join-Path $preReiManaged 'UnityEngine.dll') -Force
}

# 4. Install XUnity.AutoTranslator ReiPatcher 5.3.0 if not yet installed
$xunityCore = Join-Path $managed 'XUnity.AutoTranslator.Plugin.Core.dll'
$cecilDll = Join-Path $managed 'Mono.Cecil.dll'
if (-not (Test-Path -LiteralPath $xunityCore) -or -not (Test-Path -LiteralPath $cecilDll)) {
    Write-Host 'Installing official XUnity.AutoTranslator (ReiPatcher 5.3.0)...'
    $localZip = Join-Path $packageRoot 'XUnity.AutoTranslator-ReiPatcher-5.3.0.zip'
    $tempZip = Join-Path $env:TEMP 'XUnity.AutoTranslator-ReiPatcher-5.3.0.zip'
    $zipToUse = $null
    if (Test-Path -LiteralPath $localZip) {
        Write-Host "Using local package: $localZip"
        $zipToUse = $localZip
    } else {
        Write-Host "Downloading $reipatcherUrl ..."
        Invoke-WebRequest -Uri $reipatcherUrl -OutFile $tempZip -UseBasicParsing
        $zipToUse = $tempZip
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $tmpExtract = Join-Path $env:TEMP ('fg_reipatcher_' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmpExtract | Out-Null
    try {
        [System.IO.Compression.ZipFile]::ExtractToDirectory($zipToUse, $tmpExtract)
        Copy-Item -Path (Join-Path $tmpExtract '*') -Destination $resolvedDir -Recurse -Force
        $setupExe = Join-Path $resolvedDir 'SetupReiPatcherAndAutoTranslator.exe'
        if (-not (Test-Path -LiteralPath $setupExe)) {
            throw 'SetupReiPatcherAndAutoTranslator.exe not found after extraction.'
        }
        Write-Host ''
        Write-Host 'Running SetupReiPatcherAndAutoTranslator.exe (if prompted, press any key after patching completes)...' -ForegroundColor Cyan
        $proc = Start-Process -FilePath $setupExe -WorkingDirectory $resolvedDir -Wait -PassThru
        # Clean up generated shortcut & setup executable
        Remove-Item -LiteralPath $setupExe -Force -ErrorAction SilentlyContinue
        Get-ChildItem -LiteralPath $resolvedDir -Filter '*Patch and Run*.lnk' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    } finally {
        Remove-Item -LiteralPath $tmpExtract -Recurse -Force -ErrorAction SilentlyContinue
    }

    if (-not (Test-Path -LiteralPath $xunityCore) -or -not (Test-Path -LiteralPath $cecilDll)) {
        throw 'ReiPatcher installation did not produce XUnity.AutoTranslator / Mono.Cecil in Managed.'
    }
} else {
    Write-Host '[OK] XUnity.AutoTranslator ReiPatcher components already present.' -ForegroundColor Green
}

# 5. Deploy or build FeedGrowChineseRuntime.dll
$prebuiltDll = Join-Path $packageRoot 'FeedGrowChineseRuntime.dll'
if (-not (Test-Path -LiteralPath $prebuiltDll)) {
    $prebuiltDll = Join-Path $packageRoot 'dist\FeedGrowChineseRuntime.dll'
}
$targetRuntimeDll = Join-Path $managed 'FeedGrowChineseRuntime.dll'

if (Test-Path -LiteralPath $prebuiltDll) {
    Write-Host "Deploying pre-built FeedGrowChineseRuntime.dll..."
    Copy-Item -LiteralPath $prebuiltDll -Destination $targetRuntimeDll -Force
} else {
    $buildScript = Join-Path $PSScriptRoot 'Build-Runtime.ps1'
    Write-Host 'Pre-built DLL not found; compiling FeedGrowChineseRuntime.dll from source...'
    & $buildScript -GameDir $resolvedDir -OutPath $targetRuntimeDll
}

# Save formal runtime & source backup
$finalRuntimeDir = Join-Path $backupRoot 'final-runtime'
$sourceBackupDir = Join-Path $backupRoot 'Source'
New-Item -ItemType Directory -Force -Path $finalRuntimeDir, $sourceBackupDir | Out-Null
Copy-Item -LiteralPath $targetRuntimeDll -Destination (Join-Path $finalRuntimeDir 'FeedGrowChineseRuntime.dll') -Force
$repoSrc = Join-Path $packageRoot 'src\FeedGrowChineseRuntime.cs'
if (Test-Path -LiteralPath $repoSrc) {
    Copy-Item -LiteralPath $repoSrc -Destination (Join-Path $sourceBackupDir 'FeedGrowChineseRuntime.cs') -Force
}

# 6. Deploy AutoTranslator Config.ini & offline dictionaries
Write-Host 'Deploying offline zh-CN Config.ini and dictionaries...'
$targetAutoDir = Join-Path $resolvedDir 'AutoTranslator'
$targetTextDir = Join-Path $targetAutoDir 'Translation\zh-CN\Text'
New-Item -ItemType Directory -Force -Path $targetTextDir | Out-Null
Copy-Item -LiteralPath (Join-Path $packageRoot 'AutoTranslator\Config.ini') -Destination (Join-Path $targetAutoDir 'Config.ini') -Force
Copy-Item -Path (Join-Path $packageRoot 'AutoTranslator\Translation\zh-CN\Text\*.txt') -Destination $targetTextDir -Force

# 7. Idempotently inject FeedGrowChineseRuntime.Bootstrap() into MainMenu.Start using Mono.Cecil
Write-Host 'Checking / injecting FeedGrowChineseRuntime.Bootstrap() into Assembly-CSharp.dll...'
$preCnDir = Join-Path $backupRoot 'pre-chinese-runtime'
if (-not (Test-Path -LiteralPath (Join-Path $preCnDir 'Assembly-CSharp.dll'))) {
    New-Item -ItemType Directory -Force -Path $preCnDir | Out-Null
    Copy-Item -LiteralPath $asmPath -Destination (Join-Path $preCnDir 'Assembly-CSharp.dll') -Force
}

Add-Type -Path $cecilDll
$reader = New-Object Mono.Cecil.ReaderParameters
$reader.InMemory = $true
$asmDef = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($asmPath, $reader)
$tmpAsm = "$asmPath.cn_tmp"
$needsWrite = $false
try {
    $mod = $asmDef.MainModule
    $mainMenuType = $mod.GetType('Assets.Code.GameLogic.UI.MainMenu')
    if ($null -eq $mainMenuType) {
        throw 'Could not find Assets.Code.GameLogic.UI.MainMenu in Assembly-CSharp.dll.'
    }
    $startMethod = $mainMenuType.Methods | Where-Object { $_.Name -eq 'Start' -and $_.HasBody } | Select-Object -First 1
    if ($null -eq $startMethod) {
        throw 'Could not find MainMenu.Start() in Assembly-CSharp.dll.'
    }

    $alreadyInjected = $false
    foreach ($ins in $startMethod.Body.Instructions) {
        if ($null -ne $ins.Operand -and $ins.Operand.ToString() -match 'FeedGrowChineseRuntime::Bootstrap') {
            $alreadyInjected = $true
            break
        }
    }

    if ($alreadyInjected) {
        Write-Host '[OK] MainMenu.Start() already calls FeedGrowChineseRuntime.Bootstrap() (idempotent skip).' -ForegroundColor Green
    } else {
        $scope = New-Object Mono.Cecil.AssemblyNameReference('FeedGrowChineseRuntime', [Version]'1.0.0.0')
        $mod.AssemblyReferences.Add($scope)
        $typeRef = New-Object Mono.Cecil.TypeReference('', 'FeedGrowChineseRuntime', $mod, $scope)
        $methodRef = New-Object Mono.Cecil.MethodReference('Bootstrap', $mod.TypeSystem.Void, $typeRef)
        $callIns = [Mono.Cecil.Cil.Instruction]::Create([Mono.Cecil.Cil.OpCodes]::Call, $methodRef)
        $startMethod.Body.Instructions.Insert(0, $callIns)
        $asmDef.Write($tmpAsm)
        $needsWrite = $true
    }
} finally {
    $asmDef.Dispose()
}

if ($needsWrite) {
    try {
        Move-Item -LiteralPath $tmpAsm -Destination $asmPath -Force
        Write-Host '[OK] Injected FeedGrowChineseRuntime.Bootstrap() cleanly.' -ForegroundColor Green
    } catch {
        Remove-Item -LiteralPath $tmpAsm -Force -ErrorAction SilentlyContinue
        throw
    }
}

# 8. Install uninstaller in game root
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Uninstall-Chinese.ps1') -Destination (Join-Path $backupRoot 'Uninstall-Chinese.ps1') -Force
Copy-Item -LiteralPath (Join-Path $packageRoot '卸载汉化.cmd') -Destination (Join-Path $resolvedDir '卸载汉化.cmd') -Force

Write-Host ''
Write-Host '============================================================' -ForegroundColor Green
Write-Host '  Installation complete! Launch Feed and Grow: Fish normally.' -ForegroundColor Green
Write-Host '  To uninstall anytime, close the game and run 卸载汉化.cmd.' -ForegroundColor Green
Write-Host '============================================================' -ForegroundColor Green
