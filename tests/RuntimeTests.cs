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

        // 1. Verify formal AssemblyVersion == 2.0.0.0 (Issue #12)
        Assembly rtAsm = typeof(FeedGrowChineseRuntime).Assembly;
        Version ver = rtAsm.GetName().Version;
        Assert(ver != null && ver.Major == 2 && ver.Minor == 0 && ver.Build == 0 && ver.Revision == 0,
            "AssemblyVersion should be 2.0.0.0, got " + ver);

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

        // Verify hover suffix & composite prefixes
        AssertEqual(rt.TranslateText("Settings >"), "设置 >", "Hover suffix translation");
        AssertEqual(rt.TranslateText("Passive: Stealth"), "被动：隐匿", "Composite Passive prefix");
        AssertEqual(rt.TranslateText("Spawned as: Perch"), "出生为：河鲈", "Composite Spawned as prefix");
        AssertEqual(rt.TranslateText("Achievement 'River Queen' unlocked!"), "成就“河流女王”已解锁！", "Composite Achievement unlocked");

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

        // 6. Verify BoundsFittingPrefix narrow interception scope (Issue #11)
        MethodInfo prefix = typeof(FeedGrowChineseRuntime).GetMethod("BoundsFittingPrefix", BindingFlags.Static | BindingFlags.NonPublic);
        Assert(!object.ReferenceEquals(prefix, null), "BoundsFittingPrefix method exists");

        Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite normalSprite = new Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite();
        GameObject normalContainer = new GameObject("NormalTooltip");
        GameObject normalChild = new GameObject("EnglishLabel");
        normalChild.AddComponent<MeshRenderer>();
        MeshFilter mf = normalChild.AddComponent<MeshFilter>();
        mf.sharedMesh = new Mesh();
        normalContainer.AddChild(normalChild);
        normalSprite.TargetContainer = normalContainer;

        bool runOriginalForNormal = (bool)prefix.Invoke(null, new object[] { normalSprite });
        Assert(runOriginalForNormal, "Non-Chinese container with valid mesh should return true (let original run)");

        GameObject cnChild = new GameObject("__CN_Text");
        cnChild.AddComponent<MeshRenderer>();
        TextMesh cnTm = cnChild.AddComponent<TextMesh>();
        cnTm.text = "中文技能说明";
        normalContainer.AddChild(cnChild);

        bool runOriginalForChinese = (bool)prefix.Invoke(null, new object[] { normalSprite });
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
