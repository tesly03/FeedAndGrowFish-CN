# Cross-platform automated test suite for v3 installer, uninstaller, and packager.
# Runs under both Windows PowerShell 5.1 and PowerShell 7+.

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$scriptsRoot = Join-Path $repoRoot 'scripts'
. (Join-Path $scriptsRoot 'PatchCommon.ps1')

$script:Passed = 0
$script:Failed = 0

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )
    if (-not $Condition) {
        throw "ASSERTION FAILED: $Message"
    }
}

function Assert-Equal {
    param(
        $Actual,
        $Expected,
        [string]$Message
    )
    if ($Actual -ne $Expected) {
        throw "ASSERTION FAILED: $Message (Expected: '$Expected', Actual: '$Actual')"
    }
}

function Assert-Throws {
    param(
        [scriptblock]$Action,
        [string]$ExpectedPattern,
        [string]$Message
    )
    $threw = $false
    $errMsg = ''
    try {
        & $Action
    } catch {
        $threw = $true
        $errMsg = $_.Exception.Message
    }
    if (-not $threw) {
        throw "ASSERTION FAILED: Expected exception ($Message), but succeeded."
    }
    if ($ExpectedPattern -and ($errMsg -notmatch $ExpectedPattern)) {
        throw "ASSERTION FAILED: $Message - exception '$errMsg' did not match '$ExpectedPattern'."
    }
}

function Invoke-TestCase {
    param(
        [string]$Name,
        [scriptblock]$Body
    )
    try {
        & $Body
        $script:Passed++
        Write-Host "[PASS] $Name" -ForegroundColor Green
    } catch {
        $script:Failed++
        Write-Host "[FAIL] $Name :: $($_.Exception.Message)" -ForegroundColor Red
    }
}

function New-MockGameDir {
    param(
        [string]$Tag = 'v0143'
    )
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_test_' + $Tag + '_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $managed = Join-GameRelPath -BaseDir $dir -RelPath 'Feed and Grow_Data/Managed'
    New-Item -ItemType Directory -Force -Path $managed | Out-Null
    Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $dir -RelPath 'Feed and Grow.exe') -Content "MOCK_EXE_$Tag"
    Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $dir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll') -Content "MOCK_ASM_ORIG_$Tag"
    Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $dir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll') -Content "MOCK_UNITY_ORIG_$Tag"
    return $dir
}

function New-MockXUnityZip {
    param([string]$Payload = 'VALID_XUNITY_ZIP')
    $zipPath = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_mock_xunity_' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.zip')
    Write-Utf8NoBom -Path $zipPath -Content $Payload
    return $zipPath
}

function New-MockStepOverrides {
    param(
        [string]$ExpectedZipSha,
        [hashtable]$Extra = @{}
    )
    $overrides = @{
        SkipProcessCheck       = $true
        ExpectedXUnityZipSha256 = $ExpectedZipSha
        InvokeSetup            = {
            param($gDir, $zip)
            foreach ($rel in $script:RequiredXUnityRelPaths) {
                $full = Join-GameRelPath -BaseDir $gDir -RelPath $rel
                Write-Utf8NoBom -Path $full -Content "XUNITY_FILE_$rel"
            }
            Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $gDir -RelPath 'Feed and Grow_Data/Managed/ReiPatcher.exe') -Content 'REIPATCHER_MANAGED'
            Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $gDir -RelPath 'Feed and Grow_Data/Managed/Translators/GoogleTranslate.dll') -Content 'GOOGLE_TRANSLATOR'
            Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $gDir -RelPath 'ReiPatcher/Feed and Grow.ini') -Content '[ReiPatcher]'
        }
        TestUnityPatched       = {
            param($uPath, $cPath)
            $content = [System.IO.File]::ReadAllText($uPath, [System.Text.Encoding]::UTF8)
            return ($content -match 'XUNITY_PATCHED_MARKER')
        }
        InvokeReiPatcher       = {
            param($reiExe, $iniPath, $reiDir, $uPath)
            # Verify patch-only ini has empty Executable= so ReiPatcher will never launch the game
            $iniText = [System.IO.File]::ReadAllText($iniPath, [System.Text.Encoding]::UTF8)
            if ($iniText -notmatch '(?m)^Executable=\s*$') {
                throw 'Patch-only ini must leave Launch Executable empty!'
            }
            # Simulate ReiPatcher creating a .bak file in Managed/ and patching UnityEngine.dll
            $bakFile = "$uPath.2026-12-11_12-00-00.bak"
            Copy-Item -LiteralPath $uPath -Destination $bakFile -Force
            $old = [System.IO.File]::ReadAllText($uPath, [System.Text.Encoding]::UTF8)
            Write-Utf8NoBom -Path $uPath -Content ($old + '|XUNITY_PATCHED_MARKER')
        }
        DeployRuntime          = {
            param($gDir, $targetDll)
            Write-Utf8NoBom -Path $targetDll -Content 'MOCK_RUNTIME_V3_0_0_0'
        }
        InjectBootstrap        = {
            param($aPath, $rtPath, $cPath)
            $old = [System.IO.File]::ReadAllText($aPath, [System.Text.Encoding]::UTF8)
            if ($old -notmatch 'BOOTSTRAP_V3') {
                Write-Utf8NoBom -Path $aPath -Content ($old + '|BOOTSTRAP_V3')
                return 'Injected(3.0.0.0)'
            }
            return 'AlreadyInjected'
        }
    }
    foreach ($k in $Extra.Keys) {
        $overrides[$k] = $Extra[$k]
    }
    return $overrides
}

# 1. Syntax & pure-ASCII check for all .ps1 files
Invoke-TestCase 'All PS1 scripts parse cleanly and are pure ASCII (PS 5.1 safe)' {
    $psFiles = @(Get-ChildItem -LiteralPath $scriptsRoot -Filter '*.ps1') + @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1')
    Assert-True ($psFiles.Count -ge 5) 'Expected at least 5 ps1 files'
    foreach ($f in $psFiles) {
        $tokens = $null
        $errors = $null
        [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors) | Out-Null
        Assert-Equal @($errors).Count 0 "Parse errors in $($f.Name)"
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        $nonAscii = @($bytes | Where-Object { $_ -ge 128 }).Count
        Assert-Equal $nonAscii 0 "Non-ASCII bytes found in $($f.Name)"
    }
}

# 2. Strict explicit -GameDir never falls back silently
Invoke-TestCase 'Find-GameDirectory -StrictHint does not fall back on invalid explicit path' {
    $badPath = Join-Path ([System.IO.Path]::GetTempPath()) ('nonexistent_' + [Guid]::NewGuid().ToString('N'))
    $found = Find-GameDirectory -Hint $badPath -PackageRoot $repoRoot -StrictHint
    Assert-True ($null -eq $found) 'Invalid explicit hint must return null'
}

# 3. Same-path copy protection
Invoke-TestCase 'Copy-FileSafe skips self-copy without throwing' {
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_samecopy_' + [Guid]::NewGuid().ToString('N') + '.txt')
    try {
        Write-Utf8NoBom -Path $tmp -Content 'hello'
        $copied = Copy-FileSafe -Source $tmp -Destination $tmp
        Assert-Equal $copied $false 'Self-copy should return false and not throw'
        Assert-Equal ([System.IO.File]::ReadAllText($tmp)) 'hello' 'File content intact'
    } finally {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
}

# 4. SHA-256 verification rejects tampered XUnity zip BEFORE extraction
Invoke-TestCase 'Installer rejects tampered XUnity archive via SHA-256 verification' {
    $gameDir = New-MockGameDir -Tag 'tamper'
    $badZip = New-MockXUnityZip -Payload 'TAMPERED_PAYLOAD'
    try {
        $overrides = New-MockStepOverrides -ExpectedZipSha ('0' * 64)
        Assert-Throws -Action {
            Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $badZip -NonInteractive -Force -StepOverrides $overrides | Out-Null
        } -ExpectedPattern 'SHA-256 verification failed' -Message 'Must reject mismatched XUnity SHA-256'

        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ReiPatcher'))) 'ReiPatcher must not exist after rejected zip'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup/install-manifest.json'))) 'Manifest must not exist after failed install'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $badZip -Force -ErrorAction SilentlyContinue
    }
}

# 5. Clean install + ReiPatcher patch verification + clean uninstall
Invoke-TestCase 'Clean install applies ReiPatcher, writes manifest, and uninstalls cleanly' {
    $gameDir = New-MockGameDir -Tag 'clean'
    $zip = New-MockXUnityZip -Payload 'CLEAN_XUNITY'
    try {
        $origAsmSha = Get-FileSha256Upper -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll')
        $origUnitySha = Get-FileSha256Upper -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll')
        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha

        $manifest = Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides
        Assert-Equal $manifest.manifestVersion 2 'Manifest version must be 2'
        Assert-Equal $manifest.patchVersion '3.0.0' 'Patch version must be 3.0.0'
        Assert-True (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll')) 'Runtime deployed'
        Assert-True (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Text/Interface.txt')) 'Interface.txt deployed'
        Assert-True (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ReiPatcher/ReiPatcher.exe')) 'ReiPatcher deployed'
        # Verify ReiPatcher temp .ini and .bak were cleaned/moved out of Managed/
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ReiPatcher/_fg_cn_patch_only.ini'))) 'Temp patch-only ini removed'
        $strayBaks = @(Get-ChildItem -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed') -Filter 'UnityEngine.dll.*.bak' -ErrorAction SilentlyContinue)
        Assert-Equal $strayBaks.Count 0 'No stray UnityEngine.dll.*.bak left in Managed/'

        # Uninstall
        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        $res = Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck
        Assert-Equal $res.Mode 'ManifestV2' 'ManifestV2 uninstall mode'

        Assert-Equal (Get-FileSha256Upper -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll')) $origAsmSha 'Assembly-CSharp.dll restored byte-for-byte'
        Assert-Equal (Get-FileSha256Upper -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll')) $origUnitySha 'UnityEngine.dll restored byte-for-byte'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ReiPatcher'))) 'ReiPatcher folder cleaned up'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator'))) 'AutoTranslator folder cleaned up'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Mono.Cecil.dll'))) 'Managed Mono.Cecil.dll removed'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/ReiPatcher.exe'))) 'Managed ReiPatcher.exe removed'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll'))) 'Runtime DLL removed'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath $script:UninstallCmdFileName))) 'Uninstall cmd removed'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 6. Multi-MOD and user translation preservation
Invoke-TestCase 'Install and uninstall preserve other MODs, custom dictionaries, and user files' {
    $gameDir = New-MockGameDir -Tag 'multimod'
    $zip = New-MockXUnityZip -Payload 'MULTIMOD_XUNITY'
    try {
        # Pre-existing other MOD & user files
        $origHarmony = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/0Harmony.dll'
        $origConfig = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Config.ini'
        $jaMod = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/ja/Text/OtherMod.txt'
        $userAutoGen = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Text/_AutoGeneratedTranslations.txt'
        $userCustom = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Text/UserCustom.txt'
        $userShortcut = Join-GameRelPath -BaseDir $gameDir -RelPath 'My Custom Patch and Run.lnk'

        Write-Utf8NoBom -Path $origHarmony -Content 'OTHER_MOD_HARMONY_V1'
        Write-Utf8NoBom -Path $origConfig -Content '[Service]`nEndpoint=CustomUser'
        Write-Utf8NoBom -Path $jaMod -Content 'Hello=Konnichiwa'
        Write-Utf8NoBom -Path $userAutoGen -Content 'SavedLine=UserSavedValue'
        Write-Utf8NoBom -Path $userCustom -Content 'Settings=MyCustomSettings'
        Write-Utf8NoBom -Path $userShortcut -Content 'USER_SHORTCUT'

        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha
        Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides | Out-Null

        # During install, user _AutoGeneratedTranslations.txt, UserCustom.txt, ja mod, and custom shortcut must stay intact
        Assert-Equal ([System.IO.File]::ReadAllText($userAutoGen)) 'SavedLine=UserSavedValue' 'User _AutoGeneratedTranslations.txt not clobbered'
        Assert-Equal ([System.IO.File]::ReadAllText($userCustom)) 'Settings=MyCustomSettings' 'UserCustom.txt not clobbered'
        Assert-Equal ([System.IO.File]::ReadAllText($jaMod)) 'Hello=Konnichiwa' 'Other language mod not clobbered'
        Assert-Equal ([System.IO.File]::ReadAllText($userShortcut)) 'USER_SHORTCUT' 'User shortcut not deleted'

        # User edits an official dictionary after install -> should be preserved on uninstall!
        $ifacePath = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Text/Interface.txt'
        Add-Content -LiteralPath $ifacePath -Value "`nCustomTest=UserEditedValue"

        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        $res = Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck
        Assert-Equal $res.PreservedEdits 1 'Edited Interface.txt must be preserved to backup'

        # Verify restoration of pre-existing MOD files and survival of user files
        Assert-Equal ([System.IO.File]::ReadAllText($origHarmony)) 'OTHER_MOD_HARMONY_V1' 'Other MOD 0Harmony.dll restored verbatim'
        Assert-Equal ([System.IO.File]::ReadAllText($origConfig)) '[Service]`nEndpoint=CustomUser' 'User Config.ini restored verbatim'
        Assert-Equal ([System.IO.File]::ReadAllText($jaMod)) 'Hello=Konnichiwa' 'Other language mod survived uninstall'
        Assert-Equal ([System.IO.File]::ReadAllText($userAutoGen)) 'SavedLine=UserSavedValue' 'User _AutoGeneratedTranslations.txt survived uninstall'
        Assert-Equal ([System.IO.File]::ReadAllText($userCustom)) 'Settings=MyCustomSettings' 'UserCustom.txt survived uninstall'
        Assert-Equal ([System.IO.File]::ReadAllText($userShortcut)) 'USER_SHORTCUT' 'User shortcut survived uninstall'
        Assert-True (-not (Test-Path -LiteralPath $ifacePath)) 'Official Interface.txt removed from game dir'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 7. Transactional rollback on mid-install failure
Invoke-TestCase 'Mid-install failure automatically rolls back all modified and created files' {
    $gameDir = New-MockGameDir -Tag 'rollback'
    $zip = New-MockXUnityZip -Payload 'ROLLBACK_XUNITY'
    try {
        $origUnityPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll'
        $origHarmonyPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/0Harmony.dll'
        Write-Utf8NoBom -Path $origHarmonyPath -Content 'PREEXISTING_HARMONY'
        $origUnitySha = Get-FileSha256Upper -Path $origUnityPath
        $origHarmonySha = Get-FileSha256Upper -Path $origHarmonyPath

        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha -Extra @{ FailBeforeInject = $true }

        Assert-Throws -Action {
            Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides | Out-Null
        } -ExpectedPattern 'Simulated installation failure' -Message 'Should throw simulated failure'

        Assert-Equal (Get-FileSha256Upper -Path $origUnityPath) $origUnitySha 'UnityEngine.dll rolled back'
        Assert-Equal (Get-FileSha256Upper -Path $origHarmonyPath) $origHarmonySha 'Pre-existing 0Harmony.dll rolled back'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ReiPatcher'))) 'Created ReiPatcher removed by rollback'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator'))) 'Created AutoTranslator removed by rollback'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll'))) 'Created runtime DLL removed by rollback'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup/install-manifest.json'))) 'No manifest written on failed install'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 8. Steam game update guard & new versioned backup on re-install
Invoke-TestCase 'Steam game update blocks stale uninstall and creates fresh versioned backup on reinstall' {
    $gameDir = New-MockGameDir -Tag 'v0143'
    $zip = New-MockXUnityZip -Payload 'UPDATE_XUNITY'
    try {
        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha
        $m1 = Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides

        # Simulate Steam updating the game to v0.14.4
        $exePath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow.exe'
        $asmPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll'
        $unityPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll'
        Write-Utf8NoBom -Path $exePath -Content 'MOCK_EXE_v0144_NEW'
        Write-Utf8NoBom -Path $asmPath -Content 'MOCK_ASM_ORIG_v0144_NEW'
        Write-Utf8NoBom -Path $unityPath -Content 'MOCK_UNITY_ORIG_v0144_NEW'
        $newAsmSha = Get-FileSha256Upper -Path $asmPath
        $newUnitySha = Get-FileSha256Upper -Path $unityPath

        # Uninstall MUST refuse to downgrade v0.14.4 binaries back to v0.14.3!
        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        Assert-Throws -Action {
            Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck | Out-Null
        } -ExpectedPattern 'Game update detected' -Message 'Must refuse restoring older game version DLLs'
        Assert-Equal (Get-FileSha256Upper -Path $asmPath) $newAsmSha 'v0.14.4 Assembly-CSharp.dll untouched'

        # Re-install on v0.14.4 -> creates a NEW versioned backup without clobbering v0.14.3 backup!
        $m2 = Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides
        Assert-True ($m2.backupId -ne $m1.backupId) 'New game version must get a distinct backupId'
        $backupDirs = @(Get-ChildItem -LiteralPath (Join-Path $backupRoot 'backups') -Directory)
        Assert-Equal $backupDirs.Count 2 'Both v0.14.3 and v0.14.4 backups preserved'

        # Subsequent uninstall must restore v0.14.4 pristine DLLs (NOT v0.14.3!) AND clean up ReiPatcher!
        Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck | Out-Null
        Assert-Equal (Get-FileSha256Upper -Path $asmPath) $newAsmSha 'Restored v0.14.4 Assembly-CSharp.dll'
        Assert-Equal (Get-FileSha256Upper -Path $unityPath) $newUnitySha 'Restored v0.14.4 UnityEngine.dll'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'ReiPatcher'))) 'Carried-over ReiPatcher cleaned up cleanly'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 9. Idempotent v2 upgrade preserves true original baseline
Invoke-TestCase 'Re-installing v2 over active v2 preserves original pristine baseline for uninstall' {
    $gameDir = New-MockGameDir -Tag 'upgrade'
    $zip = New-MockXUnityZip -Payload 'UPGRADE_XUNITY'
    try {
        $asmPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll'
        $unityPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll'
        $origAsmSha = Get-FileSha256Upper -Path $asmPath
        $origUnitySha = Get-FileSha256Upper -Path $unityPath

        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha
        $m1 = Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides

        # Second install (simulating upgrade with updated runtime DLL)
        $overrides2 = New-MockStepOverrides -ExpectedZipSha $zipSha -Extra @{
            DeployRuntime = { param($gDir, $targetDll) Write-Utf8NoBom -Path $targetDll -Content 'MOCK_RUNTIME_V2_0_1' }
        }
        $m2 = Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -StepOverrides $overrides2
        Assert-Equal $m2.backupId $m1.backupId 'Upgrade preserves original baseline backupId'

        # Uninstall must still restore the ORIGINAL pristine assemblies
        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck | Out-Null
        Assert-Equal (Get-FileSha256Upper -Path $asmPath) $origAsmSha 'Restored true original Assembly-CSharp.dll after upgrade'
        Assert-Equal (Get-FileSha256Upper -Path $unityPath) $origUnitySha 'Restored true original UnityEngine.dll after upgrade'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 10. Legacy v1.0.0 safe fallback uninstall
Invoke-TestCase 'Legacy v1 uninstall restores DLLs safely without nuking other AutoTranslator mods' {
    $gameDir = New-MockGameDir -Tag 'legacyv1'
    try {
        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        $preRei = Join-GameRelPath -BaseDir $backupRoot -RelPath 'pre-reipatcher/Feed and Grow_Data/Managed'
        New-Item -ItemType Directory -Force -Path $preRei | Out-Null
        Copy-Item -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow.exe') -Destination (Join-GameRelPath -BaseDir $backupRoot -RelPath 'pre-reipatcher/Feed and Grow.exe') -Force
        Copy-Item -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll') -Destination (Join-Path $preRei 'Assembly-CSharp.dll') -Force
        Copy-Item -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/UnityEngine.dll') -Destination (Join-Path $preRei 'UnityEngine.dll') -Force

        # Simulate v1 patched state + another mod in AutoTranslator/Translation/ja/
        Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll') -Content 'PATCHED_V1_ASM'
        Write-Utf8NoBom -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll') -Content 'V1_RUNTIME'
        $jaFile = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/ja/Text/KeepMe.txt'
        Write-Utf8NoBom -Path $jaFile -Content 'Keep=Me'

        $res = Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck
        Assert-Equal $res.Mode 'LegacyV1' 'LegacyV1 mode triggered'
        Assert-Equal ([System.IO.File]::ReadAllText((Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/Assembly-CSharp.dll'))) 'MOCK_ASM_ORIG_legacyv1' 'Legacy ASM restored'
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'Feed and Grow_Data/Managed/FeedGrowChineseRuntime.dll'))) 'V1 runtime removed'
        Assert-Equal ([System.IO.File]::ReadAllText($jaFile)) 'Keep=Me' 'Other mod preserved in legacy fallback'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# 11. Deferred self-delete marker test for uninstall cmd
Invoke-TestCase 'Uninstall -DeferredSelfDelete writes marker and defers deleting uninstall cmd' {
    $gameDir = New-MockGameDir -Tag 'defercmd'
    $zip = New-MockXUnityZip -Payload 'DEFER_XUNITY'
    try {
        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha
        Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides | Out-Null

        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        $res = Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -DeferredSelfDelete -SkipProcessCheck
        Assert-Equal $res.DeferCmdDelete $true 'DeferCmdDelete should be true'
        Assert-True (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath $script:UninstallCmdFileName)) 'Uninstall cmd still present until cmd self-deletes'
        Assert-True (Test-Path -LiteralPath (Join-Path $backupRoot '.delete_uninstall_cmd')) 'Self-delete marker created'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 12. Version classification covers UnityEngine.dll changes
Invoke-TestCase 'Get-GameBinaryStatus detects UnityEngine.dll mismatch' {
    $gameDir = New-MockGameDir -Tag 'status'
    try {
        $st = Get-GameBinaryStatus -GameDir $gameDir
        Assert-Equal $st.State 'UnsupportedVersion' 'Mock exe must classify as UnsupportedVersion'
        Assert-Equal $st.UnityMatchesOrig $false 'Mock UnityEngine.dll must report UnityMatchesOrig=false'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# 13. Package-Release.ps1 end-to-end packaging test (only if CHANGELOG.md exists)
if (Test-Path -LiteralPath (Join-Path $repoRoot 'CHANGELOG.md')) {
    Invoke-TestCase 'Package-Release.ps1 creates release zip with verified SHA256SUMS.txt' {
        $outDir = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_pkg_out_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        try {
            & (Join-Path $scriptsRoot 'Package-Release.ps1') -Version '3.0.0' -GameTag 'v0.14.3-3' -OutDir $outDir -SourceCommit 'testcommitsha' | Out-Null
            $zipPath = Join-Path $outDir 'FeedAndGrowFish-CN-v3.0.0-game-v0.14.3-3.zip'
            $sumsPath = Join-Path $outDir 'SHA256SUMS.txt'
            Assert-True (Test-Path -LiteralPath $zipPath) 'Release zip created'
            Assert-True (Test-Path -LiteralPath $sumsPath) 'SHA256SUMS.txt created'
            $actualSha = Get-FileSha256Upper -Path $zipPath
            $sumsText = [System.IO.File]::ReadAllText($sumsPath, [System.Text.Encoding]::UTF8).Trim()
            Assert-True ($sumsText.StartsWith($actualSha)) 'SHA256SUMS.txt matches archive SHA-256'
        } finally {
            Remove-Item -LiteralPath $outDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

# 14. v3 XUnity runtime-generated empty BOM sidecar cleanup on uninstall
Invoke-TestCase 'Uninstall removes XUnity runtime-generated empty BOM sidecars and preserves non-empty user rules' {
    $gameDir = New-MockGameDir -Tag 'sidecars'
    $zip = New-MockXUnityZip -Payload 'SIDECAR_XUNITY'
    try {
        $zipSha = Get-FileSha256Upper -Path $zip
        $overrides = New-MockStepOverrides -ExpectedZipSha $zipSha
        Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides | Out-Null

        # Simulate XUnity creating 3-byte UTF-8 BOM empty files and empty Texture dir at first game launch
        $bomBytes = [byte[]](0xEF, 0xBB, 0xBF)
        foreach ($rel in $script:XUnityRuntimeGeneratedSidecars) {
            $full = Join-GameRelPath -BaseDir $gameDir -RelPath $rel
            [System.IO.File]::WriteAllBytes($full, $bomBytes)
        }
        New-Item -ItemType Directory -Force -Path (Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Texture') | Out-Null

        $backupRoot = Join-GameRelPath -BaseDir $gameDir -RelPath 'ChinesePatchBackup'
        Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck | Out-Null
        Assert-True (-not (Test-Path -LiteralPath (Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator'))) 'Empty BOM sidecars removed so AutoTranslator dir collapses cleanly'

        # Now test again when user actually wrote a custom rule in _Substitutions.txt
        Invoke-ChinesePatchInstall -PackageRoot $repoRoot -ScriptsRoot $scriptsRoot -GameDir $gameDir -XUnityZipPath $zip -NonInteractive -Force -StepOverrides $overrides | Out-Null
        $subPath = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Text/_Substitutions.txt'
        $prePath = Join-GameRelPath -BaseDir $gameDir -RelPath 'AutoTranslator/Translation/zh-CN/Text/_Preprocessors.txt'
        [System.IO.File]::WriteAllBytes($prePath, $bomBytes)
        Write-Utf8NoBom -Path $subPath -Content 'Foo=Bar'

        Invoke-ChinesePatchUninstall -BackupRoot $backupRoot -SkipProcessCheck | Out-Null
        Assert-True (-not (Test-Path -LiteralPath $prePath)) 'Empty _Preprocessors.txt removed'
        Assert-True (Test-Path -LiteralPath $subPath) 'Non-empty user _Substitutions.txt preserved'
        Assert-Equal ([System.IO.File]::ReadAllText($subPath)) 'Foo=Bar' 'User _Substitutions.txt content intact'
    } finally {
        Remove-Item -LiteralPath $gameDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    }
}

# 15. v3 Test-IsEmptyOrBomOnlyTextFile edge cases
Invoke-TestCase 'Test-IsEmptyOrBomOnlyTextFile distinguishes BOM/empty vs real content' {
    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ('fg_bom_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
    try {
        $fEmpty = Join-Path $tmpDir 'empty.txt'
        $fBom = Join-Path $tmpDir 'bom.txt'
        $fSpace = Join-Path $tmpDir 'space.txt'
        $fReal = Join-Path $tmpDir 'real.txt'
        [System.IO.File]::WriteAllBytes($fEmpty, [byte[]]@())
        [System.IO.File]::WriteAllBytes($fBom, [byte[]](0xEF, 0xBB, 0xBF))
        [System.IO.File]::WriteAllBytes($fSpace, [byte[]](0xEF, 0xBB, 0xBF, 0x0D, 0x0A, 0x20))
        Write-Utf8NoBom -Path $fReal -Content 'A=B'

        Assert-True (Test-IsEmptyOrBomOnlyTextFile -Path $fEmpty) '0-byte file is empty'
        Assert-True (Test-IsEmptyOrBomOnlyTextFile -Path $fBom) '3-byte UTF-8 BOM is empty'
        Assert-True (Test-IsEmptyOrBomOnlyTextFile -Path $fSpace) 'BOM+whitespace is empty'
        Assert-True (-not (Test-IsEmptyOrBomOnlyTextFile -Path $fReal)) 'Real text is not empty'
    } finally {
        Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ''
Write-Host "PowerShell test summary: $($script:Passed) passed, $($script:Failed) failed."
if ($script:Failed -gt 0) {
    exit 1
}
exit 0
