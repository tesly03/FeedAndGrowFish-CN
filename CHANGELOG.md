# 更新日志（Changelog）

## v2.0.0-rc.1（2026-12-11，候选版 / 待 Windows 实机验收）

本版本重点重写了安装/卸载工程、补齐 ReiPatcher 完整补丁流程与供应链校验、修复词典解析漏洞、优化 C# 运行库稳定性与性能，并引入跨平台（Linux + Windows PowerShell 5.1 + `.NET 4.x csc.exe`）自动化测试与 CI。

> **说明**：本候选版已通过词典回归测试、PowerShell 5.1 / 7 模拟安装与回滚测试，以及 Windows `.NET Framework 4.x csc.exe` 编译与 C# 单元测试；由于构建环境不含游戏本体，尚未在 Steam 实机游戏中运行验收，因此以预发布版（Pre-release）形式发布，待实机验证后可正式晋升为 `v2.0.0`。

### 安装与卸载（P0 核心修复）
- **补齐 ReiPatcher 实际补丁步骤**：在运行 `SetupReiPatcherAndAutoTranslator.exe` 并校验退出码后，新增仅补丁不启动游戏的 `ReiPatcher.exe` 临时配置流程，并通过 `Mono.Cecil` 核验 `UnityEngine.dll` 确实完成 `XUnity.AutoTranslator.Plugin.Core` 注入，自动清理临时 `.ini` 与 `Managed/` 中多余的 `.bak` 文件。
- **第三方依赖强制 SHA-256 校验**：无论是自动下载还是使用本地离线 `XUnity.AutoTranslator-ReiPatcher-5.3.0.zip`，解压与执行前均强制校验固定官方 SHA-256（`E22F6CB9D6B01EFD9AD30C2EBFE7800A798AA248837F26187DBEA8AA00F12597`）。
- **清单化安全安装与卸载（保护其他 MOD 与用户数据）**：
  - 安装前对受管目录建立快照并备份所有可能被覆盖的原文件，安装完成后写入 `ChinesePatchBackup/install-manifest.json`。
  - 卸载仅恢复本次覆盖的原文件、仅删除本次新增的文件（包含 `ReiPatcher/`、`Managed/Mono.Cecil.dll`、`Managed/ReiPatcher.exe` 与 `卸载汉化.cmd`），绝不无差别递归删除 `AutoTranslator/` 或 `Translators/`；其他语言词典、其他 MOD 的 `0Harmony.dll` 与自定义词典均完整保留或原样恢复。
  - 若用户在安装后编辑了官方词典或配置，卸载前会自动备份到 `ChinesePatchBackup/preserved-user-edits/`。
  - 保留对旧版 `v1.0.0` 安装的安全回退卸载支持（仅恢复程序集并移除 `FeedGrowChineseRuntime.dll`，不误删其他 MOD）。
- **事务式自动回滚**：安装中途任一步骤失败时，自动删除本次新增文件、清理空目录并还原已修改文件，不留下半成品目录。
- **按版本隔离备份与游戏更新保护**：
  - 改为按时间戳 + 可执行文件哈希前缀独立存储备份（`ChinesePatchBackup/backups/<id>/`），升级重装时不覆盖旧备份。
  - 卸载前核对 `Feed and Grow.exe`、`Assembly-CSharp.dll` 与 `UnityEngine.dll` 哈希；若检测到 Steam 已更新游戏，默认拒绝用旧版备份覆盖新版程序集（可通过 `-ForceRestore` 手动覆写）。
- **完整三文件版本基线分类与全量依赖检测**：
  - 同时校验 `Feed and Grow.exe`、`Assembly-CSharp.dll` 与 `UnityEngine.dll`，细分为 5 种状态。
  - 检测全部 11 个 XUnity / ReiPatcher 必要组件，而非仅检查 2 个 DLL。
- **安装路径与脚本细节修复**：
  - 手动传入错误 `-GameDir` 时不再静默回退探测其他游戏目录。
  - 支持直接解压到游戏根目录安装（自动跳过同路径自复制）。
  - 精确清理本次生成的 `Feed and Grow (Patch and Run).lnk`，不再使用宽泛通配符误删用户快捷方式。
  - 动态读取 `FeedGrowChineseRuntime.dll` 实际程序集版本号注入 `Assembly-CSharp.dll`，并在升级时同步更新引用版本。
  - 所有 `.ps1` 脚本采用纯 ASCII 编码并在 `Build-Runtime.ps1` 中显式传递 `/codepage:65001`，彻底规避非中文/中文 Windows PowerShell 5.1 与 `csc.exe` 编码乱码问题。

### C# 运行库（`FeedGrowChineseRuntime.cs` v2.0.0.0）
- **正式程序集版本**：添加 `AssemblyVersion("2.0.0.0")` 与 `AssemblyFileVersion("2.0.0.0")`。
- **兼容 XUnity 转义的词典解析器**：支持 `\=`、`\\`、`\n`、`\r`、`\uXXXX`、`%3D` 与行内 `//` 注释，严格拒绝多于一个未转义 `=` 的异常行。
- **Harmony 加载延迟重试与精准拦截**：
  - 将固定等待 20 帧改为基于非缩放时间的有限次退避重试（最长约 13 秒，不受帧率影响）。
  - 缩小 `BoundsFittingSlicedSprite.RecalculateBounds` 前置补丁接管范围：仅在容器包含 `__CN_Text` 中文覆盖层或空网格保护场景时接管，其余 UI 容器原样交由游戏原方法执行；空容器时重置边界避免沿用旧尺寸。
- **帧率无关扫描与隐藏文字修复**：
  - 将每 6 帧全场景扫描改为按非缩放时间每 `0.15s` 扫描一次（场景切换时立即扫描并清理动态缓存）。
  - 跳过原 `MeshRenderer.enabled == false` 或组件禁用的文本对象，并记录原始渲染器启用状态，在恢复原文或销毁时准确还原。
- **两级有界 FIFO 翻译缓存**：静态精确词条直接走 O(1) 词典查找不再占用动态缓存；动态/正则结果使用上限 1024 的 FIFO 淘汰缓存，避免满额锁死。
- **中文字体可用性校验与自定义**：读取 `Config.ini` 中的 `OverrideFont`，扩充 Windows/Linux/Proton 常见中文字体列表，并通过实际字形检测确认中文字体可用。
- **支持自定义词典与热更新**：支持在词典目录新增自定义 `.txt`（如 `UserCustom.txt`）覆盖官方词条；响应 `Config.ini` 的 `ReloadTranslationsOnFileChange=True` 实现运行库词典热更新；新增可选关闭默认的缺失词条诊断日志项 `LogMissingTk2dTranslations=True`。

### 词典、校验与发布工程
- 修复 `Interface.txt` 第 178 行（`SteamAPI.Init() == FALSE`）与第 189 行（远景性能 `low = ...` 说明）因未转义 `=` 导致无法匹配的问题（统一使用 XUnity 原生 `\=` 转义）。
- 优化 `Achievements.txt` 重生倒计时正则，拆分单行/多行及单复数秒数规则并使用互斥前瞻，避免在正序或逆序正则匹配下出现中英混杂。
- 升级 `scripts/validate_dictionaries.py`，与 XUnity / 运行库解析规则完全一致，新增多等号报错、正则捕获组越界检查。
- 新增 `scripts/Package-Release.ps1`，支持一键打包发布压缩包并生成 `BUILD_INFO.txt` 与 `SHA256SUMS.txt`。
- 新增完整自动化测试（`tests/test_dictionaries.py`、`tests/test_installer.ps1`、`tests/RuntimeTests.cs`）与跨平台 GitHub Actions CI（`.github/workflows/ci.yml`）。

---

## v1.0.0（2026-12-11）
- 首个公开版本：实现基于 `XUnity.AutoTranslator (ReiPatcher 5.3.0)` + `FeedGrowChineseRuntime` 的离线简体中文汉化与 751 条离线词典。
