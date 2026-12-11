# 《Feed and Grow: Fish》（海底大猎杀）开源简体中文汉化

[![Game Version](https://img.shields.io/badge/Game%20Version-early%20access%20v.%200.14.3%2F3-blue)](https://store.steampowered.com/app/429050/Feed_and_Grow_Fish/)
[![Unity](https://img.shields.io/badge/Unity-5.4.6f3%20(64--bit%20Mono)-lightgrey)](#适配版本与校验基线)
[![Translations](https://img.shields.io/badge/Translations-751%20entries-brightgreen)](#汉化覆盖范围)
[![License](https://img.shields.io/badge/License-MIT-green)](LICENSE)

面向 **Steam 版《Feed and Grow: Fish》** 的离线开源简体中文汉化项目，采用 **`XUnity.AutoTranslator (ReiPatcher 5.3.0 独立加载)` + 专用中文运行库 `FeedGrowChineseRuntime` + 离线人工校对词典** 方案。

> **为什么不用常见的 BepInEx + 仅 UGUI 钩子？**
> 1. 本游戏基于旧版 Unity `5.4.6f3`（64 位 Mono），实测 BepInEx 5.4.22 在插件初始化阶段会反复崩溃，改用 XUnity 官方 ReiPatcher 独立补丁后稳定运行。
> 2. 游戏主菜单与绝大部分 UI 使用 2D Toolkit 的 **`tk2dTextMesh`** 位图字体而非标准 UGUI `Text`；专用运行库在不修改原英文逻辑文本的前提下，通过局部锚点对齐的动态中文字体覆盖层实现清晰粗体显示、自动换行、颜色高亮实时同步及 Tooltip 自适应黑框修复。

---

## 适配版本与校验基线

> [!IMPORTANT]
> **当前实机完整验证的游戏版本为 Steam 抢先体验版：`early access - v. 0.14.3/3`**（以游戏主菜单右下角显示为准，Unity `5.4.6f3` 64 位 Mono）。
>
> 若游戏未来经 Steam 更新导致程序集变动，安装脚本会自动检测哈希并提示风险，且不会覆盖你原有的游戏备份；请优先备份或等待本项目同步更新。

| 原版游戏文件 | 已验证原版 SHA-256 |
| --- | --- |
| `Feed and Grow.exe` | `020202CCA85D7C01003B8B062EEF89B9D7DA92C622977EDFD5B6F8FB5F61586A` |
| `Feed and Grow_Data\Managed\Assembly-CSharp.dll` | `56C953519BAEA635FED1A33EDA8B1C604B47686BE07398521117ACFFC0F216B6` |
| `Feed and Grow_Data\Managed\UnityEngine.dll` | `0E8D2E2DADA6C70FEC66BE31CAC297FF15ADA68B61708D145DBE6A52862EA17E` |

---

## 实机效果预览

| 主菜单 | 图像设置 |
| :---: | :---: |
| ![主菜单](docs/images/mainmenu.png) | ![图像设置](docs/images/graphics.png) |

| 地图选择 | 生存模式鱼类介绍与等级框 |
| :---: | :---: |
| ![地图选择](docs/images/singleplayer_maps.png) | ![生存模式鱼类介绍](docs/images/survival_perch.png) |

| 死亡竞赛 3D 选鱼与属性 | 技能说明弹窗自适应黑框 |
| :---: | :---: |
| ![死亡竞赛选鱼](docs/images/dm_fishselect.png) | ![技能弹窗](docs/images/dm_tooltip_passive.png) |

---

## 汉化覆盖范围（751 条唯一词条，0 重复键）

- **界面与设置**（[Interface.txt](AutoTranslator/Translation/zh-CN/Text/Interface.txt)）：主菜单、操作/图像/显示/声音设置、键盘键位、地图/模式/难度、多人游戏与服务器设置、所有问号 Tooltip 提示、护甲/攻击加成机制说明、对局 HUD、暂停菜单、摄影/观战模式 UI。
- **生物、介绍与技能**（[FishNames.txt](AutoTranslator/Translation/zh-CN/Text/FishNames.txt)）：100+ 鱼类/幼鱼/螃蟹/首领与活动生物名称、全部 9 种生存鱼类卡片介绍、全部 38+ 被动/主动/终极技能与状态名称及详细说明。
- **成就、任务与动态提示**（[Achievements.txt](AutoTranslator/Translation/zh-CN/Text/Achievements.txt)）：全部成就标题与解锁条件、全部生存模式任务与成长阶段、孵化/死亡/重生倒计时与联机动态提示。
- **运行库特性**（[FeedGrowChineseRuntime.cs](src/FeedGrowChineseRuntime.cs)）：
  - 基于 `tk2dFontData` 真实字符高度计算统一字号（微软雅黑 Bold 64pt），告别按钮忽大忽小与文字重叠。
  - 原生局部 `TextAnchor` 对齐与中文标点避头尾自动换行。
  - 每帧零分配同步悬停高亮/淡入淡出颜色、层级与文本变化，场景切换自动清理失效对象。
  - 通过 `Harmony` 修复 `BoundsFittingSlicedSprite.RecalculateBounds` 空引用异常，Tooltip 背景框自动贴合中文尺寸。
  - 纯离线运行，不联网调用任何翻译 API，不包含任何测试/作弊钩子。

---

## 安装与卸载（玩家指南）

### 方式一：一键安装（推荐）

1. 前往本仓库右侧 [**Releases**](../../releases) 下载最新压缩包（例如 `FeedAndGrowFish-CN-v1.0.0-game-v0.14.3-3.zip`）并解压到任意目录。
2. **确认已关闭游戏**，双击运行 **`安装汉化.cmd`**。
3. 脚本会自动探测 Steam 游戏目录（也可手动粘贴你的游戏根目录，如 `C:\Program Files (x86)\Steam\steamapps\common\Feed and Grow Fish`）：
   - 自动校验游戏版本并备份原始 `Assembly-CSharp.dll` 与 `UnityEngine.dll` 到游戏目录的 `ChinesePatchBackup\pre-reipatcher\`；
   - 自动下载官方 MIT 开源组件 [XUnity.AutoTranslator-ReiPatcher-5.3.0.zip](https://github.com/bbepis/XUnity.AutoTranslator/releases/download/v5.3.0/XUnity.AutoTranslator-ReiPatcher-5.3.0.zip) 并完成独立加载补丁（如国内网络访问 GitHub 较慢，可提前下载该 zip 放在 `安装汉化.cmd` 同级目录，脚本会自动识别本地离线包）；
   - 自动部署 `FeedGrowChineseRuntime.dll`、词典文件，并以幂等方式注入启动入口。
4. 安装完成后正常从 Steam 启动游戏即可。

### 卸载与恢复原版

- **关闭游戏**后，双击游戏根目录中的 **`卸载汉化.cmd`** 即可自动恢复原始 `Assembly-CSharp.dll` 与 `UnityEngine.dll` 并清理所有新增汉化组件（`ChinesePatchBackup` 会保留以防万一）。
- 也可随时在 Steam 中执行“验证游戏文件的完整性”恢复原版文件。

---

## 参与协作汉化与润色（译者 / 开发者指南）

欢迎所有人提交 Issue 或 Pull Request 一起完善翻译、润色生物名称与技能描述，或适配新版本！

1. 直接编辑 `AutoTranslator/Translation/zh-CN/Text/` 下的三份 UTF-8 词典文件：
   - `Interface.txt`：界面、设置、属性、机制、联机、摄影
   - `FishNames.txt`：鱼类/生物名称、生存卡片介绍、技能与状态说明
   - `Achievements.txt`：成就、生存任务、动态提示
2. 提交前请运行词典校验脚本确保 **0 重复键、0 正则语法错误**：
   ```bash
   python scripts/validate_dictionaries.py
   ```
3. 如修改了 C# 运行库源码 `src/FeedGrowChineseRuntime.cs`，可用自带编译脚本重编（依赖 Windows .NET Framework `csc.exe` 与游戏自身 Mono 基类库）：
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\Build-Runtime.ps1 -GameDir "你的游戏根目录"
   ```
4. 详细协作规范见 [CONTRIBUTING.md](CONTRIBUTING.md)。

---

## 已知局限

- 主菜单右侧宣传图中的 `Update 0.14.1`、`New`、`Styxosaurus` 为图片像素，非文本组件，暂保持原样。
- 选鱼属性面板中的国际通用单位（如 `0.21KG`、`13m/s`、`300°/s`）保持原样。
- 本仓库**不包含任何游戏版权二进制文件**，所有补丁均在玩家本地基于正版游戏程序集动态应用，并完整保留卸载恢复路径。

---

## 致谢与许可

- 本项目源码与词典采用 [MIT License](LICENSE) 开源。
- 底层独立补丁机制基于 [bbepis/XUnity.AutoTranslator](https://github.com/bbepis/XUnity.AutoTranslator)（MIT License）。
