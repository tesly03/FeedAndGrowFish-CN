using System;
using System.IO;
using System.Reflection;
using System.Text;
using UnityEngine;

internal static class RuntimeTests
{
    private static int passed;

    private static void Assert(bool condition, string message)
    {
        if (!condition)
        {
            throw new Exception("ASSERTION FAILED: " + message);
        }
        passed++;
    }

    private static void AssertEqual(string actual, string expected, string message)
    {
        if (!string.Equals(actual, expected, StringComparison.Ordinal))
        {
            throw new Exception("ASSERTION FAILED: " + message + " | Expected: '" + expected + "' | Actual: '" + actual + "'");
        }
        passed++;
    }

    private static int Main(string[] args)
    {
        if (args.Length < 1)
        {
            Console.Error.WriteLine("Usage: RuntimeTests.exe <path-to-zh-CN-Text-dir>");
            return 2;
        }

        string dictDir = args[0];

        // 1. Verify formal AssemblyVersion == 3.0.0.0
        Assembly rtAsm = typeof(FeedGrowChineseRuntime).Assembly;
        Version ver = rtAsm.GetName().Version;
        Assert(ver != null && ver.Major == 3 && ver.Minor == 0 && ver.Build == 0 && ver.Revision == 0,
            "AssemblyVersion should be 3.0.0.0, got " + ver);

        // 2. Verify ParseTranslationLine (Issue #13)
        string k, v;
        Assert(FeedGrowChineseRuntime.ParseTranslationLine(@"A \= B=甲 \= 乙", out k, out v), "Escaped = should parse");
        AssertEqual(k, "A = B", "Decoded key with =");
        AssertEqual(v, "甲 = 乙", "Decoded value with =");

        Assert(FeedGrowChineseRuntime.ParseTranslationLine(@"X \u003d Y=甲 %3D 乙", out k, out v), "Unicode & %3D escape should parse");
        AssertEqual(k, "X = Y", "Decoded unicode =");
        AssertEqual(v, "甲 = 乙", "Decoded %3D =");

        Assert(!FeedGrowChineseRuntime.ParseTranslationLine("SteamAPI.Init() == FALSE=失败 == FALSE", out k, out v),
            "Multiple unescaped '=' must be rejected");
        Assert(!FeedGrowChineseRuntime.ParseTranslationLine("NoEqualsHere", out k, out v),
            "Missing '=' must be rejected");
        Assert(!FeedGrowChineseRuntime.ParseTranslationLine(@"Bad\u12Z4=val", out k, out v),
            "Invalid unicode escape must be rejected");

        // 3. Load REAL repository dictionaries into FeedGrowChineseRuntime
        FeedGrowChineseRuntime rt = new FeedGrowChineseRuntime();
        rt.LoadTranslationsFromDirectory(dictDir);

        // Verify previously broken '=' entries match exact
        string steamErr = "You need to have the Steam Client running and be logged on. \n\n SteamAPI.Init() == FALSE";
        AssertEqual(rt.TranslateText(steamErr),
            "请确保 Steam 客户端正在运行并已登录。\n\nSteamAPI.Init() == FALSE",
            "SteamAPI.Init() == FALSE exact match");

        string lodTip = "A technique increasing performance by decreasing the workload.\n( low = better performance, but movement may appear more shaky in distnace )\n( high = worse performence, but smoother movement )";
        AssertEqual(rt.TranslateText(lodTip),
            "通过降低远景计算量来提升性能的技术。\n（低 = 性能更好，但远处移动可能略显抖动）\n（高 = 性能消耗更大，但移动更流畅）",
            "LOD tooltip exact match");

        // Verify Respawn single-line & multi-line (Issue #14)
        AssertEqual(rt.TranslateText("Respawn available in 3 seconds..."), "距离可重生还有 3 秒……", "Single-line Respawn seconds");
        AssertEqual(rt.TranslateText("Respawn available in 1 second..."), "距离可重生还有 1 秒……", "Single-line Respawn singular");
        AssertEqual(rt.TranslateText("Respawn available in 3 seconds...\nPress [Esc] to open menu."),
            "距离可重生还有 3 秒……\n按 [Esc] 打开菜单。", "Multi-line Respawn");

        // Verify hover suffix & composite prefixes & v3 newly added entries
        AssertEqual(rt.TranslateText("Settings >"), "设置 >", "Hover suffix translation");
        AssertEqual(rt.TranslateText("Passive: Stealth"), "被动：隐匿", "Composite Passive prefix");
        AssertEqual(rt.TranslateText("Spawned as: Perch"), "出生为：河鲈", "Composite Spawned as prefix");
        AssertEqual(rt.TranslateText("Achievement 'River Queen' unlocked!"), "成就“河流女王”已解锁！", "Composite Achievement unlocked");
        AssertEqual(rt.TranslateText("Error"), "错误", "v3 Error translation");
        AssertEqual(rt.TranslateText("New override"), "新建覆盖项", "v3 New override translation");
        AssertEqual(rt.TranslateText("a preset name..."), "输入预设名称……", "v3 preset placeholder translation");
        AssertEqual(rt.TranslateText("Quest panel"), "任务面板", "v3 Quest panel translation");
        Assert(FeedGrowChineseRuntime.IsAllowedTextInputPlaceholder("Player name"), "Player name allowed placeholder");
        Assert(FeedGrowChineseRuntime.IsAllowedTextInputPlaceholder("a preset name..."), "a preset name... allowed placeholder");
        Assert(!FeedGrowChineseRuntime.IsAllowedTextInputPlaceholder("MyCustomInput"), "Arbitrary input not allowed placeholder");

        // 3B. Verify v3 non-translatable numeric/unit/resolution filter & cache protection
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("4180.0"), "FPS float is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("50%"), "Percent is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("?"), "Symbol is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("18m/s"), "Speed stat is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("360°/s"), "Turn speed stat is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("0.14KG"), "Weight stat is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("-9%/s"), "Drag stat is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("+2.5m/s"), "Accel stat is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("0.8/s"), "Bite speed stat is non-translatable");
        Assert(FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("720 x 400 @ 60Hz"), "Resolution is non-translatable");
        Assert(!FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("Settings"), "Real English word is translatable");
        Assert(!FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("123 players online"), "Sentence with number is translatable");
        Assert(!FeedGrowChineseRuntime.IsNonTranslatableNumericOrSymbol("Level: 1 / 5"), "Level counter is translatable");

        rt.ClearDynamicCache();
        AssertEqual(rt.TranslateText("4180.0"), "4180.0", "FPS passes through unchanged");
        AssertEqual(rt.TranslateText("18m/s"), "18m/s", "Unit stat passes through unchanged");
        AssertEqual(rt.TranslateText("720 x 400 @ 60Hz"), "720 x 400 @ 60Hz", "Resolution passes through unchanged");
        Assert(rt.GetDynamicCacheCount() == 0, "Non-translatable numeric/FPS strings must not churn dynamicCache");

        // 3C. Verify v3 ChineseFontScale clamping & Config.ini parsing
        Assert(Math.Abs(FeedGrowChineseRuntime.ClampChineseFontScale(1.25f) - 1.25f) < 0.0001f, "Valid font scale kept");
        Assert(Math.Abs(FeedGrowChineseRuntime.ClampChineseFontScale(0.1f) - 0.5f) < 0.0001f, "Low font scale clamped to 0.5");
        Assert(Math.Abs(FeedGrowChineseRuntime.ClampChineseFontScale(5.0f) - 1.8f) < 0.0001f, "High font scale clamped to 1.8");
        Assert(Math.Abs(FeedGrowChineseRuntime.ClampChineseFontScale(float.NaN) - 1.0f) < 0.0001f, "NaN font scale defaults to 1.0");

        string tmpCfg = Path.Combine(Path.GetTempPath(), "fg_rt_cfg_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".ini");
        try
        {
            File.WriteAllText(tmpCfg, "[Behaviour]\nOverrideFont=SimHei\nChineseFontScale=1.15\nLogMissingTk2dTranslations=True\n", Encoding.UTF8);
            rt.LoadRuntimeConfig(tmpCfg);
            Assert(Math.Abs(rt.ChineseFontScale - 1.15f) < 0.0001f, "Loaded ChineseFontScale=1.15 from Config.ini");
            File.WriteAllText(tmpCfg, "[Behaviour]\nChineseFontScale=9.99\n", Encoding.UTF8);
            rt.LoadRuntimeConfig(tmpCfg);
            Assert(Math.Abs(rt.ChineseFontScale - 1.8f) < 0.0001f, "Out-of-range Config.ini ChineseFontScale clamped to 1.8");
        }
        finally
        {
            if (File.Exists(tmpCfg)) File.Delete(tmpCfg);
        }

        // 4. Verify two-tier FIFO dynamic cache (Issue #17)
        rt.ClearDynamicCache();
        AssertEqual(rt.TranslateText("Singleplayer"), "单人游戏", "Static exact lookup");
        Assert(rt.GetDynamicCacheCount() == 0, "Static exact hit must not consume dynamic cache slots");

        for (int i = 0; i < 2500; i++)
        {
            string res = rt.TranslateText("Coins gathered: " + i);
            AssertEqual(res, "已收集金币：" + i, "Dynamic regex #" + i);
        }
        Assert(rt.GetDynamicCacheCount() <= 1024, "Dynamic cache must stay bounded at <= 1024, got " + rt.GetDynamicCacheCount());

        // 5. Verify custom user dictionary override priority
        string tmpDictDir = Path.Combine(Path.GetTempPath(), "fg_rt_dict_" + Guid.NewGuid().ToString("N").Substring(0, 8));
        Directory.CreateDirectory(tmpDictDir);
        try
        {
            File.WriteAllText(Path.Combine(tmpDictDir, "Interface.txt"), "Settings=设置\n", Encoding.UTF8);
            File.WriteAllText(Path.Combine(tmpDictDir, "UserCustom.txt"), "Settings=自定义设置\n", Encoding.UTF8);
            rt.LoadTranslationsFromDirectory(tmpDictDir);
            AssertEqual(rt.TranslateText("Settings"), "自定义设置", "UserCustom.txt must override official Interface.txt");
        }
        finally
        {
            Directory.Delete(tmpDictDir, true);
        }

        // 6. Verify BoundsFittingPrefix narrow interception scope & null-MeshFilter guard (v3 fix)
        Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite normalSprite = new Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite();
        GameObject normalContainer = new GameObject("NormalTooltip");
        GameObject normalChild = new GameObject("EnglishLabel");
        normalChild.AddComponent<MeshRenderer>();
        MeshFilter mf = normalChild.AddComponent<MeshFilter>();
        mf.sharedMesh = new Mesh();
        normalContainer.AddChild(normalChild);
        normalSprite.TargetContainer = normalContainer;

        bool runOriginalForNormal = FeedGrowChineseRuntime.BoundsFittingPrefix(normalSprite);
        Assert(runOriginalForNormal, "Non-Chinese container with valid mesh should return true (let original run)");

        // Renderer with MeshFilter whose sharedMesh is null is safe in original method (original checks mf.sharedMesh != null)
        mf.sharedMesh = null;
        bool runOriginalForNullSharedMesh = FeedGrowChineseRuntime.BoundsFittingPrefix(normalSprite);
        Assert(runOriginalForNullSharedMesh, "Container with MeshFilter present (sharedMesh==null) should let original run");
        mf.sharedMesh = new Mesh();

        // Enabled Renderer with NO MeshFilter at all would throw NullReferenceException in original -> MUST be guarded!
        Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite missingMfSprite = new Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite();
        GameObject missingMfContainer = new GameObject("MissingMeshFilterContainer");
        GameObject noMfChild = new GameObject("CustomRendererWithoutMeshFilter");
        noMfChild.AddComponent<MeshRenderer>();
        missingMfContainer.AddChild(noMfChild);
        missingMfSprite.TargetContainer = missingMfContainer;
        bool runOriginalForMissingMf = FeedGrowChineseRuntime.BoundsFittingPrefix(missingMfSprite);
        Assert(!runOriginalForMissingMf, "Enabled Renderer missing MeshFilter must be guarded by prefix (return false)");

        GameObject cnChild = new GameObject("__CN_Text");
        cnChild.AddComponent<MeshRenderer>();
        TextMesh cnTm = cnChild.AddComponent<TextMesh>();
        cnTm.text = "中文技能说明";
        normalContainer.AddChild(cnChild);

        bool runOriginalForChinese = FeedGrowChineseRuntime.BoundsFittingPrefix(normalSprite);
        Assert(!runOriginalForChinese, "Container with __CN_Text should be handled by prefix (return false)");

        // 7. Verify CJK line wrap avoids leading orphan punctuation
        string wrapped = rt.WrapText("这是一段用于测试中文标点避头尾换行逻辑的长句子，确保句号不会掉到行首。", 64f * 6.5f);
        string[] wrappedLines = wrapped.Split('\n');
        Assert(wrappedLines.Length >= 2, "Wrapped text should span multiple lines");
        for (int i = 0; i < wrappedLines.Length; i++)
        {
            Assert(wrappedLines[i].Length > 0 && "，。！？；：".IndexOf(wrappedLines[i][0]) < 0,
                "Line must not start with closing punctuation: " + wrappedLines[i]);
        }

        Console.WriteLine("All C# runtime tests passed! Assertions verified: " + passed);
        return 0;
    }
}
