# Shared helpers for Feed and Grow: Fish zh-CN installer & uninstaller (v3).
# Compatible with both Windows PowerShell 5.1 and PowerShell 7+.

$script:PatchVersion = '3.0.0'
$script:SupportedGameVersion = 'early access - v. 0.14.3/3'
$script:XUnityVersion = '5.3.0'
$script:XUnityZipFileName = 'XUnity.AutoTranslator-ReiPatcher-5.3.0.zip'
$script:XUnityDownloadUrl = 'https://github.com/bbepis/XUnity.AutoTranslator/releases/download/v5.3.0/XUnity.AutoTranslator-ReiPatcher-5.3.0.zip'
$script:ExpectedXUnityZipSha256 = 'E22F6CB9D6B01EFD9AD30C2EBFE7800A798AA248837F26187DBEA8AA00F12597'

$script:ExpectedExeSha256 = '020202CCA85D7C01003B8B062EEF89B9D7DA92C622977EDFD5B6F8FB5F61586A'
$script:ExpectedOrigAsmSha256 = '56C953519BAEA635FED1A33EDA8B1C604B47686BE07398521117ACFFC0F216B6'
$script:ExpectedOrigUnitySha256 = '0E8D2E2DADA6C70FEC66BE31CAC297FF15ADA68B61708D145DBE6A52862EA17E'
$script:LegacyV1PatchedAsmSha256 = '18F3FEBDDCE972F51BB962132EB20F0AF66C0FD6B2BD6958832B38FB3E7A4639'

$script:InstallCmdFileName = ([string]([char]0x5B89) + [char]0x88C5 + [char]0x6C49 + [char]0x5316 + '.cmd')
$script:UninstallCmdFileName = ([string]([char]0x5378) + [char]0x8F7D + [char]0x6C49 + [char]0x5316 + '.cmd')

$script:OfficialDictionaryFileNames = @(
    'Achievements.txt',
    'FishNames.txt',
    'Interface.txt'
)

$script:XUnityRuntimeGeneratedSidecars = @(
    'AutoTranslator/Translation/zh-CN/Text/_Postprocessors.txt',
    'AutoTranslator/Translation/zh-CN/Text/_Preprocessors.txt',
    'AutoTranslator/Translation/zh-CN/Text/_Substitutions.txt'
)

$script:XUnityRuntimeGeneratedEmptyDirs = @(
    'AutoTranslator/Translation/zh-CN/Texture',
    'AutoTranslator/Translation/zh-CN/RedirectedResources'
)

$script:XUnitySetupResourceMap = [ordered]@{
    'ReiPatcher/ExIni.dll' = 'ExIni'
    'ReiPatcher/Mono.Cecil.dll' = 'Mono_Cecil'
    'ReiPatcher/Mono.Cecil.Inject.dll' = 'Mono_Cecil_Inject'
    'ReiPatcher/Mono.Cecil.Mdb.dll' = 'Mono_Cecil_Mdb'
    'ReiPatcher/Mono.Cecil.Pdb.dll' = 'Mono_Cecil_Pdb'
    'ReiPatcher/Mono.Cecil.Rocks.dll' = 'Mono_Cecil_Rocks'
    'ReiPatcher/ReiPatcher.exe' = 'ReiPatcher'
    'ReiPatcher/Patches/XUnity.AutoTranslator.Patcher.dll' = 'XUnity_AutoTranslator_Patcher'
    'Feed and Grow_Data/Managed/0Harmony.dll' = '_0Harmony'
    'Feed and Grow_Data/Managed/ExIni.dll' = 'ExIni'
    'Feed and Grow_Data/Managed/ReiPatcher.exe' = 'ReiPatcher'
    'Feed and Grow_Data/Managed/Mono.Cecil.dll' = 'Mono_Cecil_0_10_4_0'
    'Feed and Grow_Data/Managed/MonoMod.RuntimeDetour.dll' = 'MonoMod_RuntimeDetour'
    'Feed and Grow_Data/Managed/MonoMod.Utils.dll' = 'MonoMod_Utils'
    'Feed and Grow_Data/Managed/XUnity.Common.dll' = 'XUnity_Common'
    'Feed and Grow_Data/Managed/XUnity.ResourceRedirector.dll' = 'XUnity_ResourceRedirector'
    'Feed and Grow_Data/Managed/XUnity.AutoTranslator.Plugin.Core.dll' = 'XUnity_AutoTranslator_Plugin_Core'
    'Feed and Grow_Data/Managed/XUnity.AutoTranslator.Plugin.ExtProtocol.dll' = 'XUnity_AutoTranslator_Plugin_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/BaiduTranslate.dll' = 'BaiduTranslate'
    'Feed and Grow_Data/Managed/Translators/BingTranslate.dll' = 'BingTranslate'
    'Feed and Grow_Data/Managed/Translators/BingLegitimateTranslate.dll' = 'BingTranslateLegitimate'
    'Feed and Grow_Data/Managed/Translators/CustomTranslate.dll' = 'CustomTranslate'
    'Feed and Grow_Data/Managed/Translators/GoogleTranslate.dll' = 'GoogleTranslate'
    'Feed and Grow_Data/Managed/Translators/GoogleTranslateCompat.dll' = 'GoogleTranslateCompat'
    'Feed and Grow_Data/Managed/Translators/DeepLTranslate.dll' = 'DeepLTranslate'
    'Feed and Grow_Data/Managed/Translators/GoogleTranslateLegitimate.dll' = 'GoogleTranslateLegitimate'
    'Feed and Grow_Data/Managed/Translators/LecPowerTranslator15.dll' = 'LecPowerTranslator15'
    'Feed and Grow_Data/Managed/Translators/ezTransXP.dll' = 'ezTransXP'
    'Feed and Grow_Data/Managed/Translators/WatsonTranslate.dll' = 'WatsonTranslate'
    'Feed and Grow_Data/Managed/Translators/YandexTranslate.dll' = 'YandexTranslate'
    'Feed and Grow_Data/Managed/Translators/PapagoTranslate.dll' = 'PapagoTranslate'
    'Feed and Grow_Data/Managed/Translators/LingoCloudTranslate.dll' = 'LingoCloudTranslate'
    'Feed and Grow_Data/Managed/Translators/FullNET/XUnity.AutoTranslator.Plugin.ExtProtocol.dll' = 'XUnity_AutoTranslator_Plugin_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/Lec.ExtProtocol.exe' = 'Lec_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/ezTransXP.ExtProtocol.exe' = 'ezTransXP_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/GoogleTranslateCompat.ExtProtocol.dll' = 'GoogleTranslateCompat_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/DeepLTranslate.ExtProtocol.dll' = 'DeepLTranslate_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/Common.ExtProtocol.dll' = 'Common_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/Http.ExtProtocol.dll' = 'Http_ExtProtocol'
    'Feed and Grow_Data/Managed/Translators/FullNET/Common.ExtProtocol.Executor.exe' = 'Common_ExtProtocol_Executor'
    'Feed and Grow_Data/Managed/Translators/FullNET/Newtonsoft.Json.dll' = 'Newtonsoft_Json'
}

$script:RequiredXUnityRelPaths = @(
    'ReiPatcher/ReiPatcher.exe',
    'ReiPatcher/Patches/XUnity.AutoTranslator.Patcher.dll',
    'Feed and Grow_Data/Managed/0Harmony.dll',
    'Feed and Grow_Data/Managed/ExIni.dll',
    'Feed and Grow_Data/Managed/Mono.Cecil.dll',
    'Feed and Grow_Data/Managed/MonoMod.RuntimeDetour.dll',
    'Feed and Grow_Data/Managed/MonoMod.Utils.dll',
    'Feed and Grow_Data/Managed/XUnity.Common.dll',
    'Feed and Grow_Data/Managed/XUnity.ResourceRedirector.dll',
    'Feed and Grow_Data/Managed/XUnity.AutoTranslator.Plugin.Core.dll',
    'Feed and Grow_Data/Managed/XUnity.AutoTranslator.Plugin.ExtProtocol.dll'
)

$script:KnownManagedPatchFileNames = @(
    'FeedGrowChineseRuntime.dll',
    '0Harmony.dll',
    'ExIni.dll',
    'ReiPatcher.exe',
    'Mono.Cecil.dll',
    'MonoMod.RuntimeDetour.dll',
    'MonoMod.Utils.dll',
    'XUnity.Common.dll',
    'XUnity.ResourceRedirector.dll',
    'XUnity.AutoTranslator.Plugin.Core.dll',
    'XUnity.AutoTranslator.Plugin.ExtProtocol.dll'
)

function Test-IsWindowsPlatform {
    return ([System.IO.Path]::DirectorySeparatorChar -eq '\')
}

function Convert-RelPathToNative {
    param([Parameter(Mandatory = $true)][string]$RelPath)
    $clean = $RelPath.Replace('\', '/').TrimStart('/')
    if (Test-IsWindowsPlatform) {
        return $clean.Replace('/', '\')
    }
    return $clean
}

function Join-GameRelPath {
    param(
        [Parameter(Mandatory = $true)][string]$BaseDir,
        [Parameter(Mandatory = $true)][string]$RelPath
    )
    return [System.IO.Path]::Combine($BaseDir, (Convert-RelPathToNative -RelPath $RelPath))
}

function Get-RelPathNormalized {
    param(
        [Parameter(Mandatory = $true)][string]$BaseDir,
        [Parameter(Mandatory = $true)][string]$FullPath
    )
    $baseFull = [System.IO.Path]::GetFullPath($BaseDir).TrimEnd('\', '/')
    $itemFull = [System.IO.Path]::GetFullPath($FullPath).TrimEnd('\', '/')
    $cmp = if (Test-IsWindowsPlatform) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    if ($itemFull.Equals($baseFull, $cmp)) {
        return ''
    }
    $prefix = $baseFull + [System.IO.Path]::DirectorySeparatorChar
    if (-not $itemFull.StartsWith($prefix, $cmp)) {
        throw "Path '$itemFull' is outside base directory '$baseFull'."
    }
    return $itemFull.Substring($prefix.Length).Replace('\', '/')
}

function Test-SameFilePath {
    param(
        [Parameter(Mandatory = $true)][string]$PathA,
        [Parameter(Mandatory = $true)][string]$PathB
    )
    $a = [System.IO.Path]::GetFullPath($PathA).TrimEnd('\', '/')
    $b = [System.IO.Path]::GetFullPath($PathB).TrimEnd('\', '/')
    $cmp = if (Test-IsWindowsPlatform) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }
    return $a.Equals($b, $cmp)
}

function Get-FileSha256Upper {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

function Assert-FileSha256 {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$ExpectedSha256,
        [string]$Label = 'file'
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Cannot verify SHA-256; $Label not found: $Path"
    }
    $actual = Get-FileSha256Upper -Path $Path
    $expected = $ExpectedSha256.ToUpperInvariant()
    if ($actual -ne $expected) {
        throw "SHA-256 verification failed for $Label ($Path). Expected: $expected, Actual: $actual"
    }
    return $actual
}

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Read-JsonFile {
    param([Parameter(Mandatory = $true)][string]$Path)
    $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    return ($raw | ConvertFrom-Json)
}

function Write-JsonFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]$Object
    )
    $json = $Object | ConvertTo-Json -Depth 10
    Write-Utf8NoBom -Path $Path -Content $json
}

function Copy-FileSafe {
    param(
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Destination
    )
    if (Test-SameFilePath -PathA $Source -PathB $Destination) {
        return $false
    }
    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    Copy-Item -LiteralPath $Source -Destination $Destination -Force
    return $true
}

function Test-GameProcessRunning {
    param([Parameter(Mandatory = $true)][string]$ExePath)
    $running = Get-Process -ErrorAction SilentlyContinue | Where-Object {
        try {
            $p = $_.Path
            if ([string]::IsNullOrEmpty($p)) { return $false }
            return (Test-SameFilePath -PathA $p -PathB $ExePath)
        } catch {
            return $false
        }
    }
    return (@($running).Count -gt 0)
}

function Find-GameDirectory {
    param(
        [string]$Hint = '',
        [string]$PackageRoot = '',
        [switch]$StrictHint
    )

    if (-not [string]::IsNullOrWhiteSpace($Hint)) {
        $trimmed = $Hint.Trim().Trim('"')
        if (Test-Path -LiteralPath (Join-Path $trimmed 'Feed and Grow.exe')) {
            return [System.IO.Path]::GetFullPath($trimmed)
        }
        # Never silently fall back to auto-detecting another directory when caller explicitly supplied a path.
        if ($StrictHint) {
            return $null
        }
        return $null
    }

    if (-not [string]::IsNullOrWhiteSpace($PackageRoot)) {
        if (Test-Path -LiteralPath (Join-Path $PackageRoot 'Feed and Grow.exe')) {
            return [System.IO.Path]::GetFullPath($PackageRoot)
        }
    }

    $candidates = New-Object System.Collections.Generic.List[string]
    if (Test-IsWindowsPlatform) {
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
        } catch {
            # Ignore registry errors
        }
    }

    foreach ($dir in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $dir 'Feed and Grow.exe')) {
            return [System.IO.Path]::GetFullPath($dir)
        }
    }
    return $null
}

function Get-GameBinaryStatus {
    param(
        [Parameter(Mandatory = $true)][string]$GameDir,
        [string]$ManifestPath = ''
    )

    $exePath = Join-GameRelPath -BaseDir $GameDir -RelPath 'Feed and Grow.exe'
    $asmPath = Join-GameRelPath -BaseDir $GameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll'
    $unityPath = Join-GameRelPath -BaseDir $GameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll'

    if (-not (Test-Path -LiteralPath $exePath)) { throw "Missing game executable: $exePath" }
    if (-not (Test-Path -LiteralPath $asmPath)) { throw "Missing Assembly-CSharp.dll: $asmPath" }
    if (-not (Test-Path -LiteralPath $unityPath)) { throw "Missing UnityEngine.dll: $unityPath" }

    $exeSha = Get-FileSha256Upper -Path $exePath
    $asmSha = Get-FileSha256Upper -Path $asmPath
    $unitySha = Get-FileSha256Upper -Path $unityPath

    $exeMatches = ($exeSha -eq $script:ExpectedExeSha256)
    $asmMatchesOrig = ($asmSha -eq $script:ExpectedOrigAsmSha256)
    $unityMatchesOrig = ($unitySha -eq $script:ExpectedOrigUnitySha256)
    $asmMatchesV1 = ($asmSha -eq $script:LegacyV1PatchedAsmSha256)

    $manifest = $null
    if (-not [string]::IsNullOrWhiteSpace($ManifestPath) -and (Test-Path -LiteralPath $ManifestPath)) {
        try {
            $manifest = Read-JsonFile -Path $ManifestPath
        } catch {
            $manifest = $null
        }
    }

    $state = 'UnsupportedVersion'
    $message = 'Game binaries do not match the tested version.'

    if ($exeMatches -and $asmMatchesOrig -and $unityMatchesOrig) {
        $state = 'PristineSupported'
        $message = "Verified pristine game version ($($script:SupportedGameVersion))."
    } elseif ($null -ne $manifest -and $null -ne $manifest.gameBaseline `
        -and $manifest.gameBaseline.exeSha256 -eq $exeSha `
        -and $manifest.gameBaseline.patchedAsmSha256 -eq $asmSha `
        -and $manifest.gameBaseline.patchedUnitySha256 -eq $unitySha) {
        $state = 'AlreadyPatchedV2'
        $message = "Detected existing v2 Chinese patch installation (version $($manifest.patchVersion))."
    } elseif ($exeMatches -and $asmMatchesV1) {
        $state = 'AlreadyPatchedV1'
        $message = 'Detected existing v1.0.0 Chinese patch installation on supported game version.'
    } elseif ($exeMatches) {
        $state = 'ModifiedSupportedExe'
        $message = 'Feed and Grow.exe matches supported version, but Assembly-CSharp.dll or UnityEngine.dll differs from pristine baseline (possibly patched by ReiPatcher or another MOD).'
    } else {
        $state = 'UnsupportedVersion'
        $message = "Feed and Grow.exe SHA-256 does not match tested version ($($script:SupportedGameVersion)). The game may have been updated."
    }

    return [PSCustomObject]@{
        State            = $state
        Message          = $message
        ExeSha256        = $exeSha
        AsmSha256        = $asmSha
        UnitySha256      = $unitySha
        ExeMatches       = $exeMatches
        AsmMatchesOrig   = $asmMatchesOrig
        UnityMatchesOrig = $unityMatchesOrig
        ExistingManifest = $manifest
    }
}

function Get-MissingXUnityFiles {
    param([Parameter(Mandatory = $true)][string]$GameDir)
    $missing = New-Object System.Collections.Generic.List[string]
    foreach ($rel in $script:RequiredXUnityRelPaths) {
        $full = Join-GameRelPath -BaseDir $GameDir -RelPath $rel
        if (-not (Test-Path -LiteralPath $full)) {
            $missing.Add($rel)
        }
    }
    return @($missing)
}

function Get-ManagedScopeSnapshot {
    param([Parameter(Mandatory = $true)][string]$GameDir)

    $files = @{}
    $dirs = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    $rootTrackedFiles = @(
        'Feed and Grow (Patch and Run).lnk',
        $script:UninstallCmdFileName,
        'SetupReiPatcherAndAutoTranslator.exe'
    )
    foreach ($rf in $rootTrackedFiles) {
        $full = Join-GameRelPath -BaseDir $GameDir -RelPath $rf
        if (Test-Path -LiteralPath $full) {
            $files[$rf] = Get-FileSha256Upper -Path $full
        }
    }

    $scopeDirs = @(
        'ReiPatcher',
        'AutoTranslator',
        'Feed and Grow_Data/Managed'
    )
    foreach ($relDir in $scopeDirs) {
        $fullDir = Join-GameRelPath -BaseDir $GameDir -RelPath $relDir
        if (-not (Test-Path -LiteralPath $fullDir)) {
            continue
        }
        [void]$dirs.Add($relDir)
        $subDirs = Get-ChildItem -LiteralPath $fullDir -Directory -Recurse -ErrorAction SilentlyContinue
        foreach ($d in $subDirs) {
            $r = Get-RelPathNormalized -BaseDir $GameDir -FullPath $d.FullName
            if (-not [string]::IsNullOrEmpty($r)) {
                [void]$dirs.Add($r)
            }
        }
        $subFiles = Get-ChildItem -LiteralPath $fullDir -File -Recurse -ErrorAction SilentlyContinue
        foreach ($f in $subFiles) {
            $r = Get-RelPathNormalized -BaseDir $GameDir -FullPath $f.FullName
            if (-not [string]::IsNullOrEmpty($r)) {
                $files[$r] = Get-FileSha256Upper -Path $f.FullName
            }
        }
    }

    return [PSCustomObject]@{
        Files = $files
        Dirs  = $dirs
    }
}

function Backup-PreExistingTargets {
    param(
        [Parameter(Mandatory = $true)][string]$GameDir,
        [Parameter(Mandatory = $true)][string]$BackupFilesRoot
    )

    $backedUp = @{}
    $candidates = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    # Always back up core game binaries
    foreach ($core in @('Feed and Grow.exe', 'Feed and Grow_Data/Managed/Assembly-CSharp.dll', 'Feed and Grow_Data/Managed/UnityEngine.dll')) {
        [void]$candidates.Add($core)
    }

    # Known root & AutoTranslator target paths that may be overwritten
    foreach ($p in @(
        $script:UninstallCmdFileName,
        'Feed and Grow (Patch and Run).lnk',
        'AutoTranslator/Config.ini',
        'AutoTranslator/Translation/zh-CN/Text/_AutoGeneratedTranslations.txt'
    )) {
        [void]$candidates.Add($p)
    }
    foreach ($dictName in $script:OfficialDictionaryFileNames) {
        [void]$candidates.Add("AutoTranslator/Translation/zh-CN/Text/$dictName")
    }

    # Known Managed DLLs that Setup/installer can overwrite
    foreach ($dll in $script:KnownManagedPatchFileNames) {
        [void]$candidates.Add("Feed and Grow_Data/Managed/$dll")
    }

    # Any existing files inside ReiPatcher/ or Managed/Translators/
    foreach ($subScope in @('ReiPatcher', 'Feed and Grow_Data/Managed/Translators')) {
        $subFull = Join-GameRelPath -BaseDir $GameDir -RelPath $subScope
        if (Test-Path -LiteralPath $subFull) {
            $existing = Get-ChildItem -LiteralPath $subFull -File -Recurse -ErrorAction SilentlyContinue
            foreach ($f in $existing) {
                $r = Get-RelPathNormalized -BaseDir $GameDir -FullPath $f.FullName
                if (-not [string]::IsNullOrEmpty($r)) {
                    [void]$candidates.Add($r)
                }
            }
        }
    }

    foreach ($rel in $candidates) {
        $src = Join-GameRelPath -BaseDir $GameDir -RelPath $rel
        if (Test-Path -LiteralPath $src) {
            $dst = Join-GameRelPath -BaseDir $BackupFilesRoot -RelPath $rel
            Copy-FileSafe -Source $src -Destination $dst | Out-Null
            $backedUp[$rel] = [PSCustomObject]@{
                OriginalSha256 = (Get-FileSha256Upper -Path $src)
                BackupFullPath = $dst
            }
        }
    }

    return $backedUp
}

function Ensure-MonoCecilLoaded {
    param([Parameter(Mandatory = $true)][string]$CecilDllPath)
    if (-not ([System.Management.Automation.PSTypeName]'Mono.Cecil.AssemblyDefinition').Type) {
        # Load from byte array so Managed/Mono.Cecil.dll is never locked on disk during rollback or uninstall.
        $bytes = [System.IO.File]::ReadAllBytes($CecilDllPath)
        [System.Reflection.Assembly]::Load($bytes) | Out-Null
    }
}

function Expand-XUnitySetupResources {
    param(
        [Parameter(Mandatory = $true)][string]$SetupExePath,
        [Parameter(Mandatory = $true)][string]$GameDir
    )

    $exeBytes = [System.IO.File]::ReadAllBytes($SetupExePath)
    $setupAsm = [System.Reflection.Assembly]::Load($exeBytes)
    $stream = $setupAsm.GetManifestResourceStream('XUnity.AutoTranslator.Setup.Properties.Resources.resources')
    if ($null -eq $stream) {
        return $false
    }

    $resMap = @{}
    $reader = New-Object System.Resources.ResourceReader($stream)
    try {
        $enumerator = $reader.GetEnumerator()
        while ($enumerator.MoveNext()) {
            $resMap[[string]$enumerator.Key] = $enumerator.Value
        }
    } finally {
        $reader.Close()
        $stream.Dispose()
    }

    foreach ($relPath in $script:XUnitySetupResourceMap.Keys) {
        $resKey = $script:XUnitySetupResourceMap[$relPath]
        if (-not $resMap.ContainsKey($resKey)) {
            return $false
        }
    }

    foreach ($relPath in $script:XUnitySetupResourceMap.Keys) {
        $resKey = $script:XUnitySetupResourceMap[$relPath]
        $payload = $resMap[$resKey]
        if ($null -eq $payload -or -not ($payload -is [byte[]])) {
            return $false
        }
        $dst = Join-GameRelPath -BaseDir $GameDir -RelPath $relPath
        $dir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
        }
        [System.IO.File]::WriteAllBytes($dst, $payload)
    }

    return $true
}

function Test-IsEmptyOrBomOnlyTextFile {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        return $false
    }
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -eq 0) {
        return $true
    }
    if ($bytes.Length -gt 4096) {
        return $false
    }
    $text = [System.Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)
    return [string]::IsNullOrWhiteSpace($text)
}

function Test-UnityEnginePatchedByXUnity {
    param(
        [Parameter(Mandatory = $true)][string]$UnityDllPath,
        [Parameter(Mandatory = $true)][string]$CecilDllPath
    )

    Ensure-MonoCecilLoaded -CecilDllPath $CecilDllPath
    $reader = New-Object Mono.Cecil.ReaderParameters
    $reader.InMemory = $true
    $asmDef = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($UnityDllPath, $reader)
    try {
        foreach ($attr in $asmDef.CustomAttributes) {
            if ($attr.AttributeType.Name -eq 'PatchedAttribute') {
                foreach ($arg in $attr.ConstructorArguments) {
                    if ($null -ne $arg.Value -and $arg.Value.ToString() -match 'XUnity\.AutoTranslator\.Plugin\.Core') {
                        return $true
                    }
                }
            }
        }
        foreach ($t in $asmDef.MainModule.Types) {
            if ($t.Name -eq 'Display' -or $t.Name -eq 'Input') {
                foreach ($m in $t.Methods) {
                    if ($m.IsStatic -and $m.IsConstructor -and $m.HasBody) {
                        foreach ($ins in $m.Body.Instructions) {
                            if ($null -ne $ins.Operand -and $ins.Operand.ToString() -match 'LoadThroughBootstrapper') {
                                return $true
                            }
                        }
                    }
                }
            }
        }
        return $false
    } finally {
        $asmDef.Dispose()
    }
}

function Get-AssemblyIdentityViaCecil {
    param(
        [Parameter(Mandatory = $true)][string]$DllPath,
        [Parameter(Mandatory = $true)][string]$CecilDllPath
    )
    Ensure-MonoCecilLoaded -CecilDllPath $CecilDllPath
    $reader = New-Object Mono.Cecil.ReaderParameters
    $reader.InMemory = $true
    $asmDef = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($DllPath, $reader)
    try {
        return [PSCustomObject]@{
            Name    = $asmDef.Name.Name
            Version = $asmDef.Name.Version
        }
    } finally {
        $asmDef.Dispose()
    }
}

function Invoke-InjectBootstrapViaCecil {
    param(
        [Parameter(Mandatory = $true)][string]$AssemblyCSharpPath,
        [Parameter(Mandatory = $true)][string]$RuntimeDllPath,
        [Parameter(Mandatory = $true)][string]$CecilDllPath
    )

    Ensure-MonoCecilLoaded -CecilDllPath $CecilDllPath
    $rtIdentity = Get-AssemblyIdentityViaCecil -DllPath $RuntimeDllPath -CecilDllPath $CecilDllPath

    $reader = New-Object Mono.Cecil.ReaderParameters
    $reader.InMemory = $true
    $asmDef = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($AssemblyCSharpPath, $reader)
    $tmpAsm = "$AssemblyCSharpPath.cn_tmp"
    $needsWrite = $false
    $status = 'Skipped'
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

        $existingRef = $null
        foreach ($ar in $mod.AssemblyReferences) {
            if ($ar.Name -eq $rtIdentity.Name) {
                $existingRef = $ar
                break
            }
        }

        $alreadyInjected = $false
        foreach ($ins in $startMethod.Body.Instructions) {
            if ($null -ne $ins.Operand -and $ins.Operand.ToString() -match 'FeedGrowChineseRuntime::Bootstrap') {
                $alreadyInjected = $true
                break
            }
        }

        if ($alreadyInjected) {
            if ($null -ne $existingRef -and $existingRef.Version -ne $rtIdentity.Version) {
                $existingRef.Version = $rtIdentity.Version
                $asmDef.Write($tmpAsm)
                $needsWrite = $true
                $status = "UpdatedReferenceVersion($($rtIdentity.Version))"
            } else {
                $status = 'AlreadyInjected'
            }
        } else {
            $scope = $existingRef
            if ($null -eq $scope) {
                $scope = New-Object Mono.Cecil.AssemblyNameReference($rtIdentity.Name, $rtIdentity.Version)
                $mod.AssemblyReferences.Add($scope)
            } elseif ($scope.Version -ne $rtIdentity.Version) {
                $scope.Version = $rtIdentity.Version
            }
            $typeRef = New-Object Mono.Cecil.TypeReference('', 'FeedGrowChineseRuntime', $mod, $scope)
            $methodRef = New-Object Mono.Cecil.MethodReference('Bootstrap', $mod.TypeSystem.Void, $typeRef)
            $callIns = [Mono.Cecil.Cil.Instruction]::Create([Mono.Cecil.Cil.OpCodes]::Call, $methodRef)
            $startMethod.Body.Instructions.Insert(0, $callIns)
            $asmDef.Write($tmpAsm)
            $needsWrite = $true
            $status = "Injected($($rtIdentity.Version))"
        }
    } finally {
        $asmDef.Dispose()
    }

    if ($needsWrite) {
        try {
            Move-Item -LiteralPath $tmpAsm -Destination $AssemblyCSharpPath -Force
        } catch {
            Remove-Item -LiteralPath $tmpAsm -Force -ErrorAction SilentlyContinue
            throw
        }
    }
    return $status
}

function Invoke-RollbackTransaction {
    param(
        [Parameter(Mandatory = $true)][string]$GameDir,
        [Parameter(Mandatory = $true)]$PreSnapshot,
        [Parameter(Mandatory = $true)][hashtable]$BackedUpPreFiles
    )

    Write-Host '[ROLLBACK] Installation failed; reverting all changes made during this run...' -ForegroundColor Yellow
    $postSnap = Get-ManagedScopeSnapshot -GameDir $GameDir

    # 1. Remove every file newly created during this failed run
    foreach ($rel in $postSnap.Files.Keys) {
        if (-not $PreSnapshot.Files.ContainsKey($rel)) {
            $full = Join-GameRelPath -BaseDir $GameDir -RelPath $rel
            if (Test-Path -LiteralPath $full) {
                Remove-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
            }
        }
    }

    # 2. Restore every pre-existing file that was modified or deleted during this failed run
    foreach ($rel in $BackedUpPreFiles.Keys) {
        $entry = $BackedUpPreFiles[$rel]
        $target = Join-GameRelPath -BaseDir $GameDir -RelPath $rel
        $needsRestore = $false
        if (-not (Test-Path -LiteralPath $target)) {
            $needsRestore = $true
        } else {
            $curSha = Get-FileSha256Upper -Path $target
            if ($curSha -ne $entry.OriginalSha256) {
                $needsRestore = $true
            }
        }
        if ($needsRestore -and (Test-Path -LiteralPath $entry.BackupFullPath)) {
            Copy-FileSafe -Source $entry.BackupFullPath -Destination $target | Out-Null
        }
    }

    # 3. Prune any newly created empty directories (deepest first)
    $newDirs = New-Object System.Collections.Generic.List[string]
    foreach ($d in $postSnap.Dirs) {
        if (-not $PreSnapshot.Dirs.Contains($d)) {
            $newDirs.Add($d)
        }
    }
    $sortedDirs = @($newDirs | Sort-Object { $_.Length } -Descending)
    foreach ($d in $sortedDirs) {
        $fullDir = Join-GameRelPath -BaseDir $GameDir -RelPath $d
        if (Test-Path -LiteralPath $fullDir) {
            $children = @(Get-ChildItem -LiteralPath $fullDir -Force -ErrorAction SilentlyContinue)
            if ($children.Count -eq 0) {
                Remove-Item -LiteralPath $fullDir -Force -ErrorAction SilentlyContinue
            }
        }
    }

    Write-Host '[ROLLBACK] Rollback completed. Game directory restored to pre-install state.' -ForegroundColor Yellow
}

function Invoke-ChinesePatchInstall {
    param(
        [Parameter(Mandatory = $true)][string]$PackageRoot,
        [Parameter(Mandatory = $true)][string]$ScriptsRoot,
        [string]$GameDir = '',
        [string]$XUnityZipPath = '',
        [switch]$NonInteractive,
        [switch]$Force,
        [hashtable]$StepOverrides = $null
    )

    if ($null -eq $StepOverrides) {
        $StepOverrides = @{}
    }

    # Resolve game directory (never silently fall back if caller gave an explicit invalid path)
    $resolvedDir = $null
    if (-not [string]::IsNullOrWhiteSpace($GameDir)) {
        $resolvedDir = Find-GameDirectory -Hint $GameDir -StrictHint
        if (-not $resolvedDir) {
            throw "Specified -GameDir does not contain 'Feed and Grow.exe': $GameDir"
        }
    } else {
        $resolvedDir = Find-GameDirectory -PackageRoot $PackageRoot
        while (-not $resolvedDir) {
            if ($NonInteractive) {
                throw 'Could not automatically locate Feed and Grow: Fish. Specify -GameDir explicitly.'
            }
            $inputDir = Read-Host 'Please enter or paste your "Feed and Grow Fish" game folder path'
            if ([string]::IsNullOrWhiteSpace($inputDir)) {
                Write-Host 'Path cannot be empty. Please try again.' -ForegroundColor Yellow
                continue
            }
            $resolvedDir = Find-GameDirectory -Hint $inputDir -StrictHint
            if (-not $resolvedDir) {
                Write-Host "Could not find 'Feed and Grow.exe' in '$inputDir'. Please try again." -ForegroundColor Yellow
            }
        }
    }

    $exePath = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'Feed and Grow.exe'
    $managed = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'Feed and Grow_Data/Managed'
    $asmPath = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll'
    $unityPath = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll'
    $backupRoot = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'ChinesePatchBackup'
    $manifestPath = Join-Path $backupRoot 'install-manifest.json'

    Write-Host "Game directory: $resolvedDir"

    # 1. Check running process
    if (-not $StepOverrides.ContainsKey('SkipProcessCheck')) {
        if (Test-GameProcessRunning -ExePath $exePath) {
            throw 'Feed and Grow: Fish is currently running. Please close the game first and re-run the installer.'
        }
    }

    # 2. Verify all three game baseline files (exe, Assembly-CSharp.dll, UnityEngine.dll)
    $binStatus = Get-GameBinaryStatus -GameDir $resolvedDir -ManifestPath $manifestPath
    Write-Host "Version check status: [$($binStatus.State)] $($binStatus.Message)"
    $isUpgradingSameV2 = ($binStatus.State -eq 'AlreadyPatchedV2')

    if ($binStatus.State -in @('UnsupportedVersion', 'ModifiedSupportedExe')) {
        Write-Host ''
        Write-Host "[WARNING] $($binStatus.Message)" -ForegroundColor Yellow
        Write-Host "  Feed and Grow.exe  : $($binStatus.ExeSha256) (expected $($script:ExpectedExeSha256))"
        Write-Host "  Assembly-CSharp.dll: $($binStatus.AsmSha256) (expected pristine $($script:ExpectedOrigAsmSha256))"
        Write-Host "  UnityEngine.dll    : $($binStatus.UnitySha256) (expected pristine $($script:ExpectedOrigUnitySha256))"
        if (-not $Force) {
            if ($NonInteractive) {
                throw "Aborted due to game binary status [$($binStatus.State)]. Re-run with -Force after backing up if you want to proceed."
            }
            $ans = Read-Host 'Continue anyway? A fresh versioned backup will be created first [y/N]'
            if ($ans -notin @('y', 'Y', 'yes', 'YES')) {
                throw 'Installation cancelled by user.'
            }
        }
    } else {
        Write-Host "[OK] $($binStatus.Message)" -ForegroundColor Green
    }

    # 3. Prepare versioned backup & pre-install snapshot BEFORE any mutation
    $exeShort = $binStatus.ExeSha256.Substring(0, 8)
    $backupId = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss') + '_' + $exeShort + '_' + ([Guid]::NewGuid().ToString('N').Substring(0, 6))
    $backupDir = Join-Path (Join-Path $backupRoot 'backups') $backupId
    $backupFilesRoot = Join-Path $backupDir 'files'
    New-Item -ItemType Directory -Force -Path $backupFilesRoot | Out-Null

    $preSnapshot = Get-ManagedScopeSnapshot -GameDir $resolvedDir
    $backedUpPreFiles = Backup-PreExistingTargets -GameDir $resolvedDir -BackupFilesRoot $backupFilesRoot

    $backupMeta = [PSCustomObject]@{
        backupId          = $backupId
        createdAtUtc      = (Get-Date).ToUniversalTime().ToString('o')
        patchVersion      = $script:PatchVersion
        gameStatus        = $binStatus.State
        exeSha256         = $binStatus.ExeSha256
        asmSha256         = $binStatus.AsmSha256
        unitySha256       = $binStatus.UnitySha256
    }
    Write-JsonFile -Path (Join-Path $backupDir 'metadata.json') -Object $backupMeta
    Write-Host "[OK] Created versioned backup: ChinesePatchBackup/backups/$backupId" -ForegroundColor Green

    # Save previous v2 manifest baseline if upgrading an active v2 installation on the same game version
    $previousV2Manifest = if ($isUpgradingSameV2) { $binStatus.ExistingManifest } else { $null }

    # 4..8 Transactional mutation block with automatic rollback on ANY failure
    $tempDownloadedZip = $null
    $tempExtractDir = $null
    $tempPatchIni = $null
    try {
        # Step 4A: Verify XUnity/ReiPatcher component completeness; run Setup if anything is missing
        $missingXUnity = Get-MissingXUnityFiles -GameDir $resolvedDir
        $shortcutRel = 'Feed and Grow (Patch and Run).lnk'
        $shortcutFull = Join-GameRelPath -BaseDir $resolvedDir -RelPath $shortcutRel
        $shortcutExistedBefore = $preSnapshot.Files.ContainsKey($shortcutRel)

        if ($missingXUnity.Count -gt 0) {
            Write-Host "Installing official XUnity.AutoTranslator (ReiPatcher $($script:XUnityVersion))... Missing $($missingXUnity.Count) component(s)."
            $zipToUse = $null
            if (-not [string]::IsNullOrWhiteSpace($XUnityZipPath)) {
                if (-not (Test-Path -LiteralPath $XUnityZipPath)) {
                    throw "Specified XUnity zip not found: $XUnityZipPath"
                }
                $zipToUse = $XUnityZipPath
            } else {
                $localZip = Join-Path $PackageRoot $script:XUnityZipFileName
                if (Test-Path -LiteralPath $localZip) {
                    Write-Host "Using local XUnity package: $localZip"
                    $zipToUse = $localZip
                } else {
                    if ($StepOverrides.ContainsKey('DownloadXUnityZip')) {
                        $tempDownloadedZip = & $StepOverrides['DownloadXUnityZip'] $script:XUnityDownloadUrl
                        $zipToUse = $tempDownloadedZip
                    } else {
                        $tempDownloadedZip = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_xunity_' + [Guid]::NewGuid().ToString('N') + '.zip')
                        Write-Host "Downloading $($script:XUnityDownloadUrl) ..."
                        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                        Invoke-WebRequest -Uri $script:XUnityDownloadUrl -OutFile $tempDownloadedZip -UseBasicParsing
                        $zipToUse = $tempDownloadedZip
                    }
                }
            }

            # Mandatory SHA-256 verification BEFORE extraction or execution
            $expectedZipSha = if ($StepOverrides.ContainsKey('ExpectedXUnityZipSha256')) { $StepOverrides['ExpectedXUnityZipSha256'] } else { $script:ExpectedXUnityZipSha256 }
            Assert-FileSha256 -Path $zipToUse -ExpectedSha256 $expectedZipSha -Label $script:XUnityZipFileName | Out-Null
            Write-Host "[OK] Verified $($script:XUnityZipFileName) SHA-256." -ForegroundColor Green

            if ($StepOverrides.ContainsKey('InvokeSetup')) {
                & $StepOverrides['InvokeSetup'] $resolvedDir $zipToUse
            } else {
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $tempExtractDir = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_reipatcher_' + [Guid]::NewGuid().ToString('N'))
                New-Item -ItemType Directory -Force -Path $tempExtractDir | Out-Null
                [System.IO.Compression.ZipFile]::ExtractToDirectory($zipToUse, $tempExtractDir)

                $tempSetupExe = Join-Path $tempExtractDir 'SetupReiPatcherAndAutoTranslator.exe'
                if (-not (Test-Path -LiteralPath $tempSetupExe)) {
                    throw 'SetupReiPatcherAndAutoTranslator.exe not found after extraction.'
                }

                Write-Host 'Extracting official XUnity.AutoTranslator / ReiPatcher components (non-interactive)...' -ForegroundColor Cyan
                $expandedSilently = $false
                try {
                    $expandedSilently = Expand-XUnitySetupResources -SetupExePath $tempSetupExe -GameDir $resolvedDir
                } catch {
                    $expandedSilently = $false
                }

                if (-not $expandedSilently) {
                    if ($NonInteractive) {
                        throw 'Failed to extract embedded resources from SetupReiPatcherAndAutoTranslator.exe in -NonInteractive mode.'
                    }
                    Copy-Item -Path (Join-Path $tempExtractDir '*') -Destination $resolvedDir -Recurse -Force
                    $setupExe = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'SetupReiPatcherAndAutoTranslator.exe'
                    Write-Host ''
                    Write-Host 'Running SetupReiPatcherAndAutoTranslator.exe (when it says "Setup completed", press any key to continue)...' -ForegroundColor Cyan
                    $proc = Start-Process -FilePath $setupExe -WorkingDirectory $resolvedDir -Wait -PassThru
                    if ($proc.ExitCode -ne 0) {
                        throw "SetupReiPatcherAndAutoTranslator.exe exited with non-zero exit code $($proc.ExitCode)."
                    }
                    Remove-Item -LiteralPath $setupExe -Force -ErrorAction SilentlyContinue
                    # Remove ONLY the exact shortcut created by Setup if it did not already exist
                    if (-not $shortcutExistedBefore -and (Test-Path -LiteralPath $shortcutFull)) {
                        Remove-Item -LiteralPath $shortcutFull -Force -ErrorAction SilentlyContinue
                    }
                }
            }

            $stillMissing = Get-MissingXUnityFiles -GameDir $resolvedDir
            if ($stillMissing.Count -gt 0) {
                throw ("ReiPatcher Setup did not produce all required files. Still missing: " + ($stillMissing -join ', '))
            }
        } else {
            Write-Host '[OK] All XUnity.AutoTranslator / ReiPatcher files are present.' -ForegroundColor Green
        }

        # Step 4B: Verify UnityEngine.dll is actually patched by ReiPatcher; run patch-only ReiPatcher pass if not!
        $cecilDll = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'Feed and Grow_Data/Managed/Mono.Cecil.dll'
        $isUnityPatched = $false
        if ($StepOverrides.ContainsKey('TestUnityPatched')) {
            $isUnityPatched = & $StepOverrides['TestUnityPatched'] $unityPath $cecilDll
        } else {
            $isUnityPatched = Test-UnityEnginePatchedByXUnity -UnityDllPath $unityPath -CecilDllPath $cecilDll
        }

        if (-not $isUnityPatched) {
            Write-Host 'Applying ReiPatcher patch to UnityEngine.dll (patch-only mode, will not launch game)...'
            $reiDir = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'ReiPatcher'
            $reiExe = Join-Path $reiDir 'ReiPatcher.exe'
            if (-not (Test-Path -LiteralPath $reiExe)) {
                throw "ReiPatcher.exe not found at $reiExe"
            }

            $managedBakBefore = @(Get-ChildItem -LiteralPath $managed -Filter 'UnityEngine.dll.*.bak' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })

            $tempPatchIni = Join-Path $reiDir '_fg_cn_patch_only.ini'
            $iniLines = @(
                '; Temporary patch-only configuration generated by FeedAndGrowFish-CN v3 installer',
                '[ReiPatcher]',
                'PatchesDir=Patches',
                'AssembliesDir=..\Feed and Grow_Data\Managed',
                '',
                '[Launch]',
                'Executable=',
                'Arguments=',
                'Directory='
            ) -join "`r`n"
            Write-Utf8NoBom -Path $tempPatchIni -Content $iniLines

            if ($StepOverrides.ContainsKey('InvokeReiPatcher')) {
                & $StepOverrides['InvokeReiPatcher'] $reiExe $tempPatchIni $reiDir $unityPath
            } else {
                # Use -WindowStyle Hidden (not -NoNewWindow) so ReiPatcher gets a valid Win32 console handle in headless/redirected runs.
                $rpProc = Start-Process -FilePath $reiExe -ArgumentList @('-c', '_fg_cn_patch_only.ini') -WorkingDirectory $reiDir -Wait -PassThru -WindowStyle Hidden
                if ($rpProc.ExitCode -ne 0) {
                    throw "ReiPatcher.exe failed with exit code $($rpProc.ExitCode)."
                }
            }

            if (Test-Path -LiteralPath $tempPatchIni) {
                Remove-Item -LiteralPath $tempPatchIni -Force -ErrorAction SilentlyContinue
            }

            # Move any newly created UnityEngine.dll.*.bak out of Managed/ into our backup dir so Managed/ stays clean
            $managedBakAfter = @(Get-ChildItem -LiteralPath $managed -Filter 'UnityEngine.dll.*.bak' -ErrorAction SilentlyContinue)
            foreach ($bak in $managedBakAfter) {
                if ($managedBakBefore -notcontains $bak.FullName) {
                    $destBak = Join-Path $backupDir $bak.Name
                    Move-Item -LiteralPath $bak.FullName -Destination $destBak -Force -ErrorAction SilentlyContinue
                }
            }

            if ($StepOverrides.ContainsKey('TestUnityPatched')) {
                $isUnityPatched = & $StepOverrides['TestUnityPatched'] $unityPath $cecilDll
            } else {
                $isUnityPatched = Test-UnityEnginePatchedByXUnity -UnityDllPath $unityPath -CecilDllPath $cecilDll
            }
            if (-not $isUnityPatched) {
                throw 'ReiPatcher completed, but UnityEngine.dll still does not contain the XUnity.AutoTranslator patch.'
            }
            Write-Host '[OK] Verified UnityEngine.dll patched by ReiPatcher.' -ForegroundColor Green
        } else {
            Write-Host '[OK] UnityEngine.dll already patched by XUnity.AutoTranslator.' -ForegroundColor Green
        }

        # Step 5: Deploy or compile FeedGrowChineseRuntime.dll
        $targetRuntimeDll = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll'
        $prebuiltDll = Join-Path $PackageRoot 'FeedGrowChineseRuntime.dll'
        if (-not (Test-Path -LiteralPath $prebuiltDll)) {
            $prebuiltDll = Join-Path (Join-Path $PackageRoot 'dist') 'FeedGrowChineseRuntime.dll'
        }

        if ($StepOverrides.ContainsKey('DeployRuntime')) {
            & $StepOverrides['DeployRuntime'] $resolvedDir $targetRuntimeDll
        } elseif (Test-Path -LiteralPath $prebuiltDll) {
            Write-Host 'Deploying pre-built FeedGrowChineseRuntime.dll...'
            Copy-FileSafe -Source $prebuiltDll -Destination $targetRuntimeDll | Out-Null
        } else {
            $buildScript = Join-Path $ScriptsRoot 'Build-Runtime.ps1'
            Write-Host 'Compiling FeedGrowChineseRuntime.dll from source against local game assemblies...'
            & $buildScript -GameDir $resolvedDir -OutPath $targetRuntimeDll
        }

        if (-not (Test-Path -LiteralPath $targetRuntimeDll)) {
            throw "FeedGrowChineseRuntime.dll was not created at $targetRuntimeDll"
        }

        # Archive runtime & source in backup folder
        $finalRuntimeDir = Join-Path $backupRoot 'final-runtime'
        $sourceBackupDir = Join-Path $backupRoot 'Source'
        New-Item -ItemType Directory -Force -Path $finalRuntimeDir, $sourceBackupDir | Out-Null
        Copy-FileSafe -Source $targetRuntimeDll -Destination (Join-Path $finalRuntimeDir 'FeedGrowChineseRuntime.dll') | Out-Null
        $repoSrc = Join-GameRelPath -BaseDir $PackageRoot -RelPath 'src/FeedGrowChineseRuntime.cs'
        if (Test-Path -LiteralPath $repoSrc) {
            Copy-FileSafe -Source $repoSrc -Destination (Join-Path $sourceBackupDir 'FeedGrowChineseRuntime.cs') | Out-Null
        }

        # Step 6: Deploy Config.ini and official dictionaries WITHOUT clobbering user custom dictionaries or _AutoGeneratedTranslations.txt
        Write-Host 'Deploying offline zh-CN Config.ini and official dictionaries...'
        $targetAutoDir = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'AutoTranslator'
        $targetTextDir = Join-GameRelPath -BaseDir $resolvedDir -RelPath 'AutoTranslator/Translation/zh-CN/Text'
        New-Item -ItemType Directory -Force -Path $targetTextDir | Out-Null

        $srcConfig = Join-GameRelPath -BaseDir $PackageRoot -RelPath 'AutoTranslator/Config.ini'
        $dstConfig = Join-Path $targetAutoDir 'Config.ini'
        Copy-FileSafe -Source $srcConfig -Destination $dstConfig | Out-Null

        foreach ($dictFile in $script:OfficialDictionaryFileNames) {
            $srcDict = Join-GameRelPath -BaseDir $PackageRoot -RelPath "AutoTranslator/Translation/zh-CN/Text/$dictFile"
            $dstDict = Join-Path $targetTextDir $dictFile
            Copy-FileSafe -Source $srcDict -Destination $dstDict | Out-Null
        }

        # Only create _AutoGeneratedTranslations.txt placeholder if it does NOT already exist (preserve user records!)
        $srcAutoGen = Join-GameRelPath -BaseDir $PackageRoot -RelPath 'AutoTranslator/Translation/zh-CN/Text/_AutoGeneratedTranslations.txt'
        $dstAutoGen = Join-Path $targetTextDir '_AutoGeneratedTranslations.txt'
        if (-not (Test-Path -LiteralPath $dstAutoGen) -and (Test-Path -LiteralPath $srcAutoGen)) {
            Copy-FileSafe -Source $srcAutoGen -Destination $dstAutoGen | Out-Null
        }

        # Optional simulated failure point for transactional rollback tests
        if ($StepOverrides.ContainsKey('FailBeforeInject')) {
            throw 'Simulated installation failure before Mono.Cecil injection.'
        }

        # Step 7: Idempotently inject FeedGrowChineseRuntime.Bootstrap() into Assembly-CSharp.dll using exact DLL version
        Write-Host 'Injecting / verifying FeedGrowChineseRuntime.Bootstrap() in Assembly-CSharp.dll...'
        if ($StepOverrides.ContainsKey('InjectBootstrap')) {
            $injectResult = & $StepOverrides['InjectBootstrap'] $asmPath $targetRuntimeDll $cecilDll
        } else {
            $injectResult = Invoke-InjectBootstrapViaCecil -AssemblyCSharpPath $asmPath -RuntimeDllPath $targetRuntimeDll -CecilDllPath $cecilDll
        }
        Write-Host "[OK] Assembly-CSharp.dll bootstrap status: $injectResult" -ForegroundColor Green

        # Step 8: Deploy self-contained uninstaller (PatchCommon.ps1 + Uninstall-Chinese.ps1 + uninstall .cmd)
        Copy-FileSafe -Source (Join-Path $ScriptsRoot 'PatchCommon.ps1') -Destination (Join-Path $backupRoot 'PatchCommon.ps1') | Out-Null
        Copy-FileSafe -Source (Join-Path $ScriptsRoot 'Uninstall-Chinese.ps1') -Destination (Join-Path $backupRoot 'Uninstall-Chinese.ps1') | Out-Null
        $srcUninstallCmd = Join-Path $PackageRoot $script:UninstallCmdFileName
        $dstUninstallCmd = Join-Path $resolvedDir $script:UninstallCmdFileName
        if (Test-Path -LiteralPath $srcUninstallCmd) {
            Copy-FileSafe -Source $srcUninstallCmd -Destination $dstUninstallCmd | Out-Null
        }

        # Step 9: Compute exact manifest diff against preSnapshot (merging original baseline if upgrading existing v2)
        $postSnapshot = Get-ManagedScopeSnapshot -GameDir $resolvedDir

        $createdMap = @{}
        $overwrittenMap = @{}
        $createdDirsSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

        if ($null -ne $previousV2Manifest) {
            foreach ($cf in @($previousV2Manifest.createdFiles)) {
                if ($null -ne $cf -and -not [string]::IsNullOrEmpty($cf.path)) {
                    $createdMap[$cf.path] = $cf
                }
            }
            foreach ($of in @($previousV2Manifest.overwrittenFiles)) {
                if ($null -ne $of -and -not [string]::IsNullOrEmpty($of.path)) {
                    $overwrittenMap[$of.path] = $of
                }
            }
            foreach ($cd in @($previousV2Manifest.createdDirs)) {
                if (-not [string]::IsNullOrEmpty($cd)) {
                    [void]$createdDirsSet.Add($cd)
                }
            }
        } elseif ($null -ne $binStatus.ExistingManifest) {
            # Game version changed since previous v2 install: NEVER reuse old assembly backups,
            # but preserve ownership of patch-created auxiliary files/dirs that are still present.
            foreach ($cf in @($binStatus.ExistingManifest.createdFiles)) {
                if ($null -ne $cf -and -not [string]::IsNullOrEmpty($cf.path) -and $postSnapshot.Files.ContainsKey($cf.path)) {
                    $createdMap[$cf.path] = [PSCustomObject]@{
                        path            = $cf.path
                        installedSha256 = $postSnapshot.Files[$cf.path]
                    }
                }
            }
            foreach ($cd in @($binStatus.ExistingManifest.createdDirs)) {
                if (-not [string]::IsNullOrEmpty($cd) -and $postSnapshot.Dirs.Contains($cd)) {
                    [void]$createdDirsSet.Add($cd)
                }
            }
        }

        foreach ($rel in $postSnapshot.Files.Keys) {
            $postSha = $postSnapshot.Files[$rel]
            if (-not $preSnapshot.Files.ContainsKey($rel)) {
                if ($overwrittenMap.ContainsKey($rel)) {
                    # Originally pre-existing before first install, keep original backup metadata and update installed hash
                    $overwrittenMap[$rel] = [PSCustomObject]@{
                        path            = $rel
                        backupRelPath   = $overwrittenMap[$rel].backupRelPath
                        originalSha256  = $overwrittenMap[$rel].originalSha256
                        installedSha256 = $postSha
                    }
                } else {
                    $createdMap[$rel] = [PSCustomObject]@{
                        path            = $rel
                        installedSha256 = $postSha
                    }
                }
            } else {
                $preSha = $preSnapshot.Files[$rel]
                if ($preSha -ne $postSha) {
                    if ($createdMap.ContainsKey($rel)) {
                        $createdMap[$rel] = [PSCustomObject]@{
                            path            = $rel
                            installedSha256 = $postSha
                        }
                    } elseif ($overwrittenMap.ContainsKey($rel)) {
                        $overwrittenMap[$rel] = [PSCustomObject]@{
                            path            = $rel
                            backupRelPath   = $overwrittenMap[$rel].backupRelPath
                            originalSha256  = $overwrittenMap[$rel].originalSha256
                            installedSha256 = $postSha
                        }
                    } else {
                        $bakRel = "backups/$backupId/files/$rel"
                        if (-not $backedUpPreFiles.ContainsKey($rel)) {
                            # Safety guard: should always have been backed up before mutation
                            throw "Internal error: modified pre-existing file '$rel' was not backed up before modification."
                        }
                        $overwrittenMap[$rel] = [PSCustomObject]@{
                            path            = $rel
                            backupRelPath   = $bakRel
                            originalSha256  = $preSha
                            installedSha256 = $postSha
                        }
                    }
                }
            }
        }

        foreach ($d in $postSnapshot.Dirs) {
            if (-not $preSnapshot.Dirs.Contains($d)) {
                [void]$createdDirsSet.Add($d)
            }
        }

        $createdList = @($createdMap.Values | Sort-Object path)
        $overwrittenList = @($overwrittenMap.Values | Sort-Object path)
        $createdDirsList = @($createdDirsSet | Sort-Object { $_.Length } -Descending)

        $origAsmSha = if ($null -ne $previousV2Manifest) { $previousV2Manifest.gameBaseline.originalAsmSha256 } else { $binStatus.AsmSha256 }
        $origUnitySha = if ($null -ne $previousV2Manifest) { $previousV2Manifest.gameBaseline.originalUnitySha256 } else { $binStatus.UnitySha256 }
        $baselineBackupId = if ($null -ne $previousV2Manifest) { $previousV2Manifest.backupId } else { $backupId }

        $manifest = [PSCustomObject]@{
            manifestVersion  = 2
            patchVersion     = $script:PatchVersion
            installedAtUtc   = (Get-Date).ToUniversalTime().ToString('o')
            backupId         = $baselineBackupId
            latestBackupId   = $backupId
            gameBaseline     = [PSCustomObject]@{
                exeSha256          = $binStatus.ExeSha256
                originalAsmSha256  = $origAsmSha
                originalUnitySha256 = $origUnitySha
                patchedAsmSha256   = (Get-FileSha256Upper -Path $asmPath)
                patchedUnitySha256 = (Get-FileSha256Upper -Path $unityPath)
            }
            createdFiles     = @($createdList)
            overwrittenFiles = @($overwrittenList)
            createdDirs      = @($createdDirsList)
        }

        Write-JsonFile -Path $manifestPath -Object $manifest
        Write-Host "[OK] Wrote install manifest: ChinesePatchBackup/install-manifest.json ($($createdList.Count) created, $($overwrittenList.Count) overwritten)." -ForegroundColor Green

        return $manifest
    } catch {
        $origErr = $_
        try {
            Invoke-RollbackTransaction -GameDir $resolvedDir -PreSnapshot $preSnapshot -BackedUpPreFiles $backedUpPreFiles
        } catch {
            Write-Host "[ROLLBACK ERROR] Rollback encountered an error: $_" -ForegroundColor Red
        }
        throw $origErr
    } finally {
        if ($tempPatchIni -and (Test-Path -LiteralPath $tempPatchIni)) {
            Remove-Item -LiteralPath $tempPatchIni -Force -ErrorAction SilentlyContinue
        }
        if ($tempExtractDir -and (Test-Path -LiteralPath $tempExtractDir)) {
            Remove-Item -LiteralPath $tempExtractDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ($tempDownloadedZip -and (Test-Path -LiteralPath $tempDownloadedZip)) {
            Remove-Item -LiteralPath $tempDownloadedZip -Force -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-ChinesePatchUninstall {
    param(
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        [switch]$ForceRestore,
        [switch]$DeferredSelfDelete,
        [switch]$SkipProcessCheck
    )

    $gameRoot = [System.IO.Path]::GetFullPath((Join-Path $BackupRoot '..'))
    $exePath = Join-GameRelPath -BaseDir $gameRoot -RelPath 'Feed and Grow.exe'
    $asmPath = Join-GameRelPath -BaseDir $gameRoot -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll'
    $unityPath = Join-GameRelPath -BaseDir $gameRoot -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll'
    $manifestPath = Join-Path $BackupRoot 'install-manifest.json'

    if (-not $SkipProcessCheck) {
        if ((Test-Path -LiteralPath $exePath) -and (Test-GameProcessRunning -ExePath $exePath)) {
            throw 'Feed and Grow: Fish is currently running. Please close the game before uninstalling.'
        }
    }

    if (-not (Test-Path -LiteralPath $manifestPath)) {
        # Safe legacy v1.0.0 fallback mode (never recursively deletes whole AutoTranslator / Translators folders)
        $legacyManaged = Join-GameRelPath -BaseDir $BackupRoot -RelPath 'pre-reipatcher/Feed and Grow_Data/Managed'
        $legacyAsm = Join-Path $legacyManaged 'Assembly-CSharp.dll'
        $legacyUnity = Join-Path $legacyManaged 'UnityEngine.dll'
        $legacyExe = Join-GameRelPath -BaseDir $BackupRoot -RelPath 'pre-reipatcher/Feed and Grow.exe'
        if (-not (Test-Path -LiteralPath $legacyAsm) -or -not (Test-Path -LiteralPath $legacyUnity)) {
            throw 'Neither install-manifest.json nor legacy pre-reipatcher backups were found. No files were modified.'
        }
        if ((Test-Path -LiteralPath $legacyExe) -and (Test-Path -LiteralPath $exePath) -and -not $ForceRestore) {
            $curExeSha = Get-FileSha256Upper -Path $exePath
            $bakExeSha = Get-FileSha256Upper -Path $legacyExe
            if ($curExeSha -ne $bakExeSha) {
                throw "Game executable SHA-256 changed since legacy backup ($bakExeSha -> $curExeSha). Refusing to overwrite newer game binaries. Use Steam 'Verify integrity of game files' or re-run with -ForceRestore."
            }
        }
        Copy-FileSafe -Source $legacyAsm -Destination $asmPath | Out-Null
        Copy-FileSafe -Source $legacyUnity -Destination $unityPath | Out-Null
        $rtPath = Join-GameRelPath -BaseDir $gameRoot -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll'
        if (Test-Path -LiteralPath $rtPath) {
            Remove-Item -LiteralPath $rtPath -Force
        }
        Write-Host '[OK] Legacy v1 assemblies restored and FeedGrowChineseRuntime.dll removed (other AutoTranslator/MOD files preserved safely).' -ForegroundColor Green
        return [PSCustomObject]@{ Mode = 'LegacyV1'; Restored = 2; Removed = 1; PreservedEdits = 0 }
    }

    $manifest = Read-JsonFile -Path $manifestPath

    # Guard against restoring stale old-version binaries after a Steam game update!
    if (-not $ForceRestore) {
        if (-not (Test-Path -LiteralPath $exePath)) {
            throw "Game executable not found: $exePath"
        }
        $curExeSha = Get-FileSha256Upper -Path $exePath
        if ($curExeSha -ne $manifest.gameBaseline.exeSha256) {
            throw "Game update detected! Feed and Grow.exe SHA-256 changed since patch installation (installed: $($manifest.gameBaseline.exeSha256), current: $curExeSha). Refusing to overwrite newer binaries with older backups. Please use Steam 'Verify integrity of game files' (or pass -ForceRestore to override)."
        }

        if (Test-Path -LiteralPath $asmPath) {
            $curAsmSha = Get-FileSha256Upper -Path $asmPath
            if ($curAsmSha -ne $manifest.gameBaseline.patchedAsmSha256 -and $curAsmSha -ne $manifest.gameBaseline.originalAsmSha256) {
                throw "Assembly-CSharp.dll was modified externally since patch installation (expected: $($manifest.gameBaseline.patchedAsmSha256), current: $curAsmSha). Refusing to overwrite automatically. Use Steam 'Verify integrity of game files' or pass -ForceRestore."
            }
        }
        if (Test-Path -LiteralPath $unityPath) {
            $curUnitySha = Get-FileSha256Upper -Path $unityPath
            if ($curUnitySha -ne $manifest.gameBaseline.patchedUnitySha256 -and $curUnitySha -ne $manifest.gameBaseline.originalUnitySha256) {
                throw "UnityEngine.dll was modified externally since patch installation (expected: $($manifest.gameBaseline.patchedUnitySha256), current: $curUnitySha). Refusing to overwrite automatically. Use Steam 'Verify integrity of game files' or pass -ForceRestore."
            }
        }
    }

    # Verify all required backup files exist & match original SHA-256 BEFORE modifying anything!
    $overwrittenList = @($manifest.overwrittenFiles)
    foreach ($entry in $overwrittenList) {
        if ($null -eq $entry -or [string]::IsNullOrEmpty($entry.path)) { continue }
        $bakFull = Join-GameRelPath -BaseDir $BackupRoot -RelPath $entry.backupRelPath
        if (-not (Test-Path -LiteralPath $bakFull)) {
            throw "Backup file missing for '$($entry.path)': $bakFull. Uninstall aborted without modifying game files."
        }
        $bakSha = Get-FileSha256Upper -Path $bakFull
        if ($bakSha -ne $entry.originalSha256) {
            throw "Backup integrity check failed for '$($entry.path)'. Expected SHA-256 $($entry.originalSha256), got $bakSha. Uninstall aborted."
        }
    }

    # 1. Restore all overwritten files from verified backups
    $restoredCount = 0
    foreach ($entry in $overwrittenList) {
        if ($null -eq $entry -or [string]::IsNullOrEmpty($entry.path)) { continue }
        $bakFull = Join-GameRelPath -BaseDir $BackupRoot -RelPath $entry.backupRelPath
        $dstFull = Join-GameRelPath -BaseDir $gameRoot -RelPath $entry.path
        Copy-FileSafe -Source $bakFull -Destination $dstFull | Out-Null
        $restoredCount++
    }

    # 2. Remove ONLY files created by our installer; preserve user-modified files in backup before removal
    $removedCount = 0
    $preservedCount = 0
    $preserveRoot = Join-Path (Join-Path $BackupRoot 'preserved-user-edits') ((Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmss'))
    $deferUninstallCmd = $false

    foreach ($entry in @($manifest.createdFiles)) {
        if ($null -eq $entry -or [string]::IsNullOrEmpty($entry.path)) { continue }
        $targetFull = Join-GameRelPath -BaseDir $gameRoot -RelPath $entry.path
        if (-not (Test-Path -LiteralPath $targetFull)) {
            continue
        }

        if ($DeferredSelfDelete -and $entry.path -eq $script:UninstallCmdFileName) {
            $deferUninstallCmd = $true
            continue
        }

        $curSha = Get-FileSha256Upper -Path $targetFull
        if ($curSha -ne $entry.installedSha256) {
            # Preserve user's manual edits (e.g. customized Config.ini, edited dictionaries, or auto-generated entries)
            $preserveDst = Join-GameRelPath -BaseDir $preserveRoot -RelPath $entry.path
            Copy-FileSafe -Source $targetFull -Destination $preserveDst | Out-Null
            $preservedCount++
            Write-Host "[PRESERVED] User-modified file saved to ChinesePatchBackup/preserved-user-edits/: $($entry.path)" -ForegroundColor Cyan
        }

        Remove-Item -LiteralPath $targetFull -Force
        $removedCount++
    }

    # 2B. Clean up empty/BOM-only sidecar files auto-created by XUnity.AutoTranslator at first game launch
    # (only if our installer created the zh-CN Text directory; non-empty user files are always preserved).
    $createdDirsNormalized = @($manifest.createdDirs | Where-Object { -not [string]::IsNullOrEmpty($_) })
    if ($createdDirsNormalized -contains 'AutoTranslator/Translation/zh-CN/Text') {
        foreach ($sidecarRel in $script:XUnityRuntimeGeneratedSidecars) {
            $sidecarFull = Join-GameRelPath -BaseDir $gameRoot -RelPath $sidecarRel
            if ((Test-Path -LiteralPath $sidecarFull) -and (Test-IsEmptyOrBomOnlyTextFile -Path $sidecarFull)) {
                Remove-Item -LiteralPath $sidecarFull -Force
                $removedCount++
            }
        }
    }

    # 3. Remove empty directories created by our installer (deepest first; non-empty dirs with user/other-MOD files stay intact!)
    $dirCandidates = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($d in $createdDirsNormalized) {
        [void]$dirCandidates.Add($d)
    }
    if ($createdDirsNormalized -contains 'AutoTranslator/Translation/zh-CN') {
        foreach ($rtDir in $script:XUnityRuntimeGeneratedEmptyDirs) {
            [void]$dirCandidates.Add($rtDir)
        }
    }
    $sortedDirs = @($dirCandidates | Sort-Object { $_.Length } -Descending)
    foreach ($relDir in $sortedDirs) {
        $dirFull = Join-GameRelPath -BaseDir $gameRoot -RelPath $relDir
        if (Test-Path -LiteralPath $dirFull) {
            $remaining = @(Get-ChildItem -LiteralPath $dirFull -Force -ErrorAction SilentlyContinue)
            if ($remaining.Count -eq 0) {
                Remove-Item -LiteralPath $dirFull -Force -ErrorAction SilentlyContinue
            }
        }
    }

    # 4. Archive manifest & mark deferred self-delete if invoked via uninstall cmd
    $archiveManifestDir = Join-Path (Join-Path $BackupRoot 'backups') $manifest.latestBackupId
    if (Test-Path -LiteralPath $archiveManifestDir) {
        Copy-FileSafe -Source $manifestPath -Destination (Join-Path $archiveManifestDir 'uninstalled-manifest.json') | Out-Null
    }
    Remove-Item -LiteralPath $manifestPath -Force

    if ($deferUninstallCmd) {
        Write-Utf8NoBom -Path (Join-Path $BackupRoot '.delete_uninstall_cmd') -Content '1'
    }

    Write-Host "[OK] Uninstall complete: restored $restoredCount file(s), removed $removedCount patch file(s), preserved $preservedCount user-edited file(s)." -ForegroundColor Green
    Write-Host 'The ChinesePatchBackup folder was kept for recovery.'
    return [PSCustomObject]@{
        Mode           = 'ManifestV2'
        Restored       = $restoredCount
        Removed        = $removedCount
        PreservedEdits = $preservedCount
        DeferCmdDelete = $deferUninstallCmd
    }
}
