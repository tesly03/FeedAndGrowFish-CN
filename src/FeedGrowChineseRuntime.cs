using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text;
using System.Text.RegularExpressions;
using UnityEngine;
using UnityEngine.SceneManagement;

[assembly: AssemblyTitle("FeedGrowChineseRuntime")]
[assembly: AssemblyDescription("Offline Simplified Chinese runtime overlay for Feed and Grow: Fish")]
[assembly: AssemblyVersion("3.0.0.0")]
[assembly: AssemblyFileVersion("3.0.0.0")]
[assembly: InternalsVisibleTo("RuntimeTests")]

public sealed class FeedGrowChineseRuntime : MonoBehaviour
{
    private static FeedGrowChineseRuntime instance;
    private static bool harmonyPatched;
    private static MethodInfo boundsSetMethod;

    private const int FontPixelSize = 64;
    private const float FontCharacterSize = 0.1f;
    private const FontStyle ChineseFontStyle = FontStyle.Bold;
    // In Unity TextMesh: 1 font pixel = (characterSize * 0.1) local units => 64px * 0.01 = 0.64 local units per em.
    private const float PixelToLocalUnit = FontCharacterSize * 0.1f;
    private const float ChineseEmLocalHeight = FontPixelSize * PixelToLocalUnit;
    // Visual ratio: CJK full-square glyphs look optically balanced at ~0.88x of tk2d capital letter height.
    private const float OpticalCapRatio = 0.88f;

    private const float ScanIntervalSeconds = 0.15f;
    private const float HotReloadCheckIntervalSeconds = 2.0f;
    private const int MaxDynamicCacheEntries = 1024;
    private const float MinChineseFontScale = 0.5f;
    private const float MaxChineseFontScale = 1.8f;
    private const string OverlayChildName = "__CN_Text";

    private static readonly float[] HarmonyRetryDelays =
    {
        0.25f, 0.5f, 0.5f, 1.0f, 1.0f, 1.0f, 2.0f, 2.0f, 2.0f, 3.0f
    };

    private static readonly string[] OfficialDictionaryFiles =
    {
        "Achievements.txt",
        "FishNames.txt",
        "Interface.txt"
    };

    private static readonly string[] PreferredCjkFonts =
    {
        "Microsoft YaHei",
        "Microsoft YaHei UI",
        "SimHei",
        "DengXian",
        "Source Han Sans SC",
        "Noto Sans CJK SC",
        "Noto Sans SC",
        "WenQuanYi Micro Hei",
        "WenQuanYi Zen Hei",
        "PingFang SC",
        "SimSun",
        "NSimSun",
        "Arial Unicode MS"
    };

    public static void Bootstrap()
    {
        if (instance != null)
        {
            return;
        }
        GameObject host = new GameObject("FeedGrowChineseRuntime");
        instance = host.AddComponent<FeedGrowChineseRuntime>();
        UnityEngine.Object.DontDestroyOnLoad(host);
    }

    private static string GameRoot
    {
        get { return Directory.GetParent(Application.dataPath).FullName; }
    }

    private sealed class RegexTranslation
    {
        public Regex Pattern;
        public string Replacement;
    }

    private sealed class OverlayInfo
    {
        public int InstanceId;
        public tk2dTextMesh Source;
        public MeshRenderer OriginalRenderer;
        public bool OriginalRendererWasEnabled;
        public GameObject Child;
        public TextMesh Mesh;
        public MeshRenderer Renderer;
        public string SourceText;
        public TextAnchor LastAnchor;
        public Vector3 LastScale;
        public int LastWrapWidth;
        public bool LastFormatting;
        public bool IsTextInput;
    }

    private readonly Dictionary<string, string> translations = new Dictionary<string, string>(StringComparer.Ordinal);
    private readonly Dictionary<string, string> collapsedTranslations = new Dictionary<string, string>(StringComparer.Ordinal);
    private readonly List<RegexTranslation> regexTranslations = new List<RegexTranslation>();
    private readonly Dictionary<string, string> dynamicCache = new Dictionary<string, string>(StringComparer.Ordinal);
    private readonly Queue<string> dynamicCacheOrder = new Queue<string>();
    private readonly Dictionary<int, OverlayInfo> overlays = new Dictionary<int, OverlayInfo>();
    private readonly List<OverlayInfo> overlayList = new List<OverlayInfo>();
    private readonly Dictionary<tk2dFontData, float> fontCapHeightCache = new Dictionary<tk2dFontData, float>();
    private readonly HashSet<string> loggedMissingTexts = new HashSet<string>(StringComparer.Ordinal);

    private Font chineseFont;
    private bool initialized;
    private int lastSceneIndex = -1;
    private string configuredFontName;
    private bool reloadOnFileChange = true;
    private bool logMissingTranslations;
    private float chineseFontScale = 1.0f;
    private long lastDictionaryStamp;
    private int lastDictionaryFileCount;
    private float nextHotReloadCheckTime;

    private static readonly Regex StripColorRegex = new Regex(@"\^[cC][0-9a-fA-F]{4,8}", RegexOptions.Compiled);
    private static readonly Regex StripSizeRegex = new Regex(@"\^[sS][0-9]+", RegexOptions.Compiled);
    private static readonly Regex WhitespaceRunRegex = new Regex(@"\s+", RegexOptions.Compiled);
    private static readonly Regex AchievementUnlockedRegex = new Regex(@"^Achievement '(.+)' unlocked!$", RegexOptions.Compiled);
    private static readonly Regex RequiresAchievementRegex = new Regex(@"^Requires achievement:\n([^:\n]+): (.+)$", RegexOptions.Compiled | RegexOptions.Singleline);
    private static readonly Regex NumericOrUnitStatRegex = new Regex(@"^[+\-]?\d+(?:[.,]\d+)?(?:\s*(?:%|°/s|m/s|%/s|/s|kg|g|m|s|x|hz|fps))?$", RegexOptions.Compiled | RegexOptions.IgnoreCase);
    private static readonly Regex ResolutionTokenRegex = new Regex(@"^\d{3,5}\s*[xX×]\s*\d{3,5}(?:\s*@\s*\d{2,4}\s*Hz)?$", RegexOptions.Compiled | RegexOptions.IgnoreCase);

    private static readonly string NoStartPunctuation = "，。！？；：、）》」】”’,.!?;:)]}%>";
    private static readonly string NoEndPunctuation = "（《「【“‘([{";

    private void Awake()
    {
        instance = this;
        StartCoroutine(Initialize());
    }

    private void OnDestroy()
    {
        for (int i = overlayList.Count - 1; i >= 0; i--)
        {
            OverlayInfo info = overlayList[i];
            if (info != null)
            {
                RestoreOriginal(info);
            }
        }
        overlayList.Clear();
        overlays.Clear();
        if (instance == this)
        {
            instance = null;
        }
    }

    private IEnumerator Initialize()
    {
        // Brief FPS-independent startup pause so initial scene objects finish Awake/Start.
        float readyTime = Time.unscaledTime + 0.2f;
        while (Time.unscaledTime < readyTime)
        {
            yield return null;
        }
        try
        {
            LoadRuntimeConfig(Path.Combine(GameRoot, @"AutoTranslator\Config.ini"));
            chineseFont = CreateChineseFont();
            string dictDir = Path.Combine(GameRoot, @"AutoTranslator\Translation\zh-CN\Text");
            LoadTranslationsFromDirectory(dictDir);
            UpdateDictionaryStamp(dictDir, out lastDictionaryFileCount, out lastDictionaryStamp);
            nextHotReloadCheckTime = Time.unscaledTime + HotReloadCheckIntervalSeconds;
            initialized = true;
            lastSceneIndex = SceneManager.GetActiveScene().buildIndex;
            string scaleSuffix = Mathf.Abs(chineseFontScale - 1.0f) > 0.001f
                ? (" Scale: " + chineseFontScale.ToString("0.00", CultureInfo.InvariantCulture))
                : string.Empty;
            Debug.Log("Chinese patch v3 initialized with " + translations.Count + " exact translations and " + regexTranslations.Count + " regex translations. Font: " + (chineseFont == null ? "missing" : chineseFont.name) + scaleSuffix);
            StartCoroutine(HarmonyPatchLoop());
            StartCoroutine(ScanLoop());
        }
        catch (Exception exception)
        {
            Debug.LogError("Chinese patch initialization failed: " + exception);
        }
    }

    internal float ChineseFontScale
    {
        get { return chineseFontScale; }
    }

    internal static float ClampChineseFontScale(float value)
    {
        if (float.IsNaN(value) || float.IsInfinity(value))
        {
            return 1.0f;
        }
        if (value < MinChineseFontScale)
        {
            return MinChineseFontScale;
        }
        if (value > MaxChineseFontScale)
        {
            return MaxChineseFontScale;
        }
        return value;
    }

    internal void LoadRuntimeConfig(string configPath)
    {
        configuredFontName = null;
        reloadOnFileChange = true;
        logMissingTranslations = false;
        chineseFontScale = 1.0f;

        if (string.IsNullOrEmpty(configPath) || !File.Exists(configPath))
        {
            return;
        }

        try
        {
            string currentSection = string.Empty;
            using (StreamReader reader = new StreamReader(configPath, Encoding.UTF8, true))
            {
                while (!reader.EndOfStream)
                {
                    string raw = reader.ReadLine();
                    if (string.IsNullOrEmpty(raw))
                    {
                        continue;
                    }
                    string line = raw.Trim();
                    if (line.Length == 0 || line[0] == ';' || line[0] == '#')
                    {
                        continue;
                    }
                    if (line[0] == '[' && line[line.Length - 1] == ']')
                    {
                        currentSection = line.Substring(1, line.Length - 2).Trim();
                        continue;
                    }
                    if (currentSection.Length > 0 && !string.Equals(currentSection, "Behaviour", StringComparison.OrdinalIgnoreCase))
                    {
                        continue;
                    }
                    int eq = line.IndexOf('=');
                    if (eq <= 0)
                    {
                        continue;
                    }
                    string key = line.Substring(0, eq).Trim();
                    string val = line.Substring(eq + 1).Trim();
                    if (string.Equals(key, "OverrideFont", StringComparison.OrdinalIgnoreCase))
                    {
                        if (!string.IsNullOrEmpty(val))
                        {
                            configuredFontName = val;
                        }
                    }
                    else if (string.Equals(key, "ReloadTranslationsOnFileChange", StringComparison.OrdinalIgnoreCase))
                    {
                        bool parsed;
                        if (bool.TryParse(val, out parsed))
                        {
                            reloadOnFileChange = parsed;
                        }
                    }
                    else if (string.Equals(key, "LogMissingTk2dTranslations", StringComparison.OrdinalIgnoreCase))
                    {
                        bool parsed;
                        if (bool.TryParse(val, out parsed))
                        {
                            logMissingTranslations = parsed;
                        }
                    }
                    else if (string.Equals(key, "ChineseFontScale", StringComparison.OrdinalIgnoreCase))
                    {
                        float parsedScale;
                        if (float.TryParse(val, NumberStyles.Float, CultureInfo.InvariantCulture, out parsedScale))
                        {
                            chineseFontScale = ClampChineseFontScale(parsedScale);
                        }
                    }
                }
            }
        }
        catch (Exception exception)
        {
            Debug.LogWarning("Chinese patch: could not read Config.ini overrides: " + exception.Message);
        }
    }

    private Font CreateChineseFont()
    {
        List<string> candidates = new List<string>();
        if (!string.IsNullOrEmpty(configuredFontName))
        {
            candidates.Add(configuredFontName);
        }
        for (int i = 0; i < PreferredCjkFonts.Length; i++)
        {
            candidates.Add(PreferredCjkFonts[i]);
        }

        List<string> matchedInstalled = new List<string>();
        try
        {
            string[] installed = Font.GetOSInstalledFontNames();
            if (installed != null)
            {
                for (int i = 0; i < candidates.Count; i++)
                {
                    string want = candidates[i];
                    for (int j = 0; j < installed.Length; j++)
                    {
                        if (string.Equals(want, installed[j], StringComparison.OrdinalIgnoreCase))
                        {
                            if (!ContainsIgnoreCase(matchedInstalled, installed[j]))
                            {
                                matchedInstalled.Add(installed[j]);
                            }
                            break;
                        }
                    }
                }
            }
        }
        catch (Exception exception)
        {
            Debug.LogWarning("Could not enumerate system fonts: " + exception.Message);
        }

        for (int i = 0; i < matchedInstalled.Count; i++)
        {
            string primary = matchedInstalled[i];
            Font candidateFont = CreateDynamicFontWithFallback(primary);
            if (candidateFont != null && FontSupportsChinese(candidateFont))
            {
                return candidateFont;
            }
            if (candidateFont != null)
            {
                UnityEngine.Object.Destroy(candidateFont);
            }
        }

        Font fallback = CreateDynamicFontWithFallback("Arial");
        if (fallback != null && !FontSupportsChinese(fallback))
        {
            Debug.LogWarning("Chinese patch: no installed OS font with Simplified Chinese glyphs was found. CJK characters may render as missing glyphs. Install Microsoft YaHei / Noto Sans CJK SC or set OverrideFont in AutoTranslator\\Config.ini.");
        }
        return fallback;
    }

    private static bool ContainsIgnoreCase(List<string> list, string value)
    {
        for (int i = 0; i < list.Count; i++)
        {
            if (string.Equals(list[i], value, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return false;
    }

    private static Font CreateDynamicFontWithFallback(string primaryFont)
    {
        if (!string.Equals(primaryFont, "Arial", StringComparison.OrdinalIgnoreCase))
        {
            try
            {
                return Font.CreateDynamicFontFromOSFont(new string[] { primaryFont, "Arial" }, FontPixelSize);
            }
            catch
            {
                // Fall back to single-font overload on older runtimes
            }
        }
        return Font.CreateDynamicFontFromOSFont(primaryFont, FontPixelSize);
    }

    private static bool FontSupportsChinese(Font font)
    {
        if (font == null)
        {
            return false;
        }
        try
        {
            font.RequestCharactersInTexture("中文测试", FontPixelSize, ChineseFontStyle);
            CharacterInfo ci;
            return font.GetCharacterInfo('中', out ci, FontPixelSize, ChineseFontStyle);
        }
        catch
        {
            return true;
        }
    }

    internal static bool ParseTranslationLine(string line, out string key, out string value)
    {
        key = null;
        value = null;
        if (string.IsNullOrEmpty(line))
        {
            return false;
        }

        string firstPart = null;
        bool hasSeparator = false;
        bool escapeNext = false;
        int len = line.Length;
        StringBuilder sb = new StringBuilder(len);

        for (int i = 0; i < len; i++)
        {
            char c = line[i];
            if (escapeNext)
            {
                switch (c)
                {
                    case '=':
                    case '\\':
                        sb.Append(c);
                        break;
                    case 'n':
                        sb.Append('\n');
                        break;
                    case 'r':
                        sb.Append('\r');
                        break;
                    case 'u':
                        if (i + 4 >= len)
                        {
                            return false;
                        }
                        string hex = line.Substring(i + 1, 4);
                        int code;
                        if (!int.TryParse(hex, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out code))
                        {
                            return false;
                        }
                        sb.Append((char)code);
                        i += 4;
                        break;
                    default:
                        sb.Append('\\');
                        sb.Append(c);
                        break;
                }
                escapeNext = false;
            }
            else if (c == '\\')
            {
                escapeNext = true;
            }
            else if (c == '=')
            {
                if (hasSeparator)
                {
                    // Multiple unescaped '=' characters are invalid (matches XUnity.AutoTranslator TextHelper).
                    return false;
                }
                firstPart = sb.ToString();
                sb.Length = 0;
                hasSeparator = true;
            }
            else if (c == '%' && i + 2 < len && line[i + 1] == '3' && line[i + 2] == 'D')
            {
                sb.Append('=');
                i += 2;
            }
            else if (c == '/' && i + 1 < len && line[i + 1] == '/')
            {
                break;
            }
            else
            {
                sb.Append(c);
            }
        }

        if (escapeNext || !hasSeparator)
        {
            return false;
        }

        string decodedKey = NormalizeNewlines(firstPart);
        string decodedVal = NormalizeNewlines(sb.ToString());
        if (string.IsNullOrEmpty(decodedKey) || string.IsNullOrEmpty(decodedVal))
        {
            return false;
        }

        key = decodedKey;
        value = decodedVal;
        return true;
    }

    internal void LoadTranslationsFromDirectory(string directory)
    {
        translations.Clear();
        collapsedTranslations.Clear();
        regexTranslations.Clear();
        ClearDynamicCache();

        if (string.IsNullOrEmpty(directory) || !Directory.Exists(directory))
        {
            Debug.LogWarning("Translation directory not found: " + directory);
            return;
        }

        string[] allFiles = Directory.GetFiles(directory, "*.txt");
        Array.Sort(allFiles, StringComparer.OrdinalIgnoreCase);

        // Load official dictionaries first, then any custom user dictionaries so user overrides win cleanly.
        List<string> officialList = new List<string>();
        List<string> customList = new List<string>();
        for (int i = 0; i < allFiles.Length; i++)
        {
            string file = allFiles[i];
            string name = Path.GetFileName(file);
            if (string.IsNullOrEmpty(name) || name.StartsWith("_", StringComparison.Ordinal))
            {
                continue;
            }
            if (IsOfficialDictionaryFile(name))
            {
                officialList.Add(file);
            }
            else
            {
                customList.Add(file);
            }
        }

        int duplicateCount = 0;
        int malformedCount = 0;
        int customOverrideCount = 0;

        for (int i = 0; i < officialList.Count; i++)
        {
            LoadSingleDictionaryFile(officialList[i], false, ref duplicateCount, ref malformedCount, ref customOverrideCount);
        }
        for (int i = 0; i < customList.Count; i++)
        {
            LoadSingleDictionaryFile(customList[i], true, ref duplicateCount, ref malformedCount, ref customOverrideCount);
        }

        if (duplicateCount > 0)
        {
            Debug.LogWarning("Chinese patch loaded with " + duplicateCount + " duplicate key(s) in official dictionaries.");
        }
        if (malformedCount > 0)
        {
            Debug.LogWarning("Chinese patch skipped " + malformedCount + " malformed dictionary line(s).");
        }
        if (customOverrideCount > 0)
        {
            Debug.Log("Chinese patch applied " + customOverrideCount + " custom dictionary override(s).");
        }
    }

    private static bool IsOfficialDictionaryFile(string fileName)
    {
        for (int i = 0; i < OfficialDictionaryFiles.Length; i++)
        {
            if (string.Equals(fileName, OfficialDictionaryFiles[i], StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }
        }
        return false;
    }

    private void LoadSingleDictionaryFile(
        string file,
        bool isCustomFile,
        ref int duplicateCount,
        ref int malformedCount,
        ref int customOverrideCount)
    {
        string name = Path.GetFileName(file);
        using (StreamReader reader = new StreamReader(file, Encoding.UTF8, true))
        {
            int lineNo = 0;
            while (!reader.EndOfStream)
            {
                lineNo++;
                string line = reader.ReadLine();
                if (string.IsNullOrEmpty(line)
                    || line.StartsWith("#", StringComparison.Ordinal)
                    || line.StartsWith(";", StringComparison.Ordinal)
                    || line.StartsWith("//", StringComparison.Ordinal))
                {
                    continue;
                }

                string key;
                string value;
                if (!ParseTranslationLine(line, out key, out value))
                {
                    malformedCount++;
                    Debug.LogWarning("Malformed translation entry in " + name + ":" + lineNo + " (check unescaped '=' or invalid escape).");
                    continue;
                }

                if (key.StartsWith("r:", StringComparison.Ordinal))
                {
                    try
                    {
                        RegexTranslation rx = new RegexTranslation
                        {
                            Pattern = new Regex(key.Substring(2), RegexOptions.Compiled),
                            Replacement = value
                        };
                        if (isCustomFile)
                        {
                            // Custom regexes take precedence before official ones.
                            regexTranslations.Insert(0, rx);
                        }
                        else
                        {
                            regexTranslations.Add(rx);
                        }
                    }
                    catch (Exception exception)
                    {
                        Debug.LogWarning("Invalid regex in " + name + ":" + lineNo + ": " + exception.Message);
                    }
                }
                else
                {
                    if (translations.ContainsKey(key))
                    {
                        if (isCustomFile)
                        {
                            customOverrideCount++;
                        }
                        else
                        {
                            duplicateCount++;
                            Debug.LogWarning("Duplicate translation key in " + name + ":" + lineNo + ": " + key);
                        }
                    }
                    translations[key] = value;
                    if (key.Length >= 20 || key.IndexOf('\n') >= 0)
                    {
                        string collapsed = CollapseWhitespace(key);
                        if (!string.IsNullOrEmpty(collapsed))
                        {
                            if (isCustomFile || !collapsedTranslations.ContainsKey(collapsed))
                            {
                                collapsedTranslations[collapsed] = value;
                            }
                        }
                    }
                }
            }
        }
    }

    private static void UpdateDictionaryStamp(string directory, out int fileCount, out long stampTicks)
    {
        fileCount = 0;
        stampTicks = 0;
        if (string.IsNullOrEmpty(directory) || !Directory.Exists(directory))
        {
            return;
        }
        try
        {
            string[] files = Directory.GetFiles(directory, "*.txt");
            for (int i = 0; i < files.Length; i++)
            {
                string name = Path.GetFileName(files[i]);
                if (string.IsNullOrEmpty(name) || name.StartsWith("_", StringComparison.Ordinal))
                {
                    continue;
                }
                fileCount++;
                long ticks = File.GetLastWriteTimeUtc(files[i]).Ticks;
                stampTicks ^= ticks + (fileCount * 397L);
            }
        }
        catch
        {
            // Ignore transient filesystem errors during hot-reload check
        }
    }

    private void CheckHotReload()
    {
        if (!reloadOnFileChange || Time.unscaledTime < nextHotReloadCheckTime)
        {
            return;
        }
        nextHotReloadCheckTime = Time.unscaledTime + HotReloadCheckIntervalSeconds;

        string dictDir = Path.Combine(GameRoot, @"AutoTranslator\Translation\zh-CN\Text");
        int count;
        long stamp;
        UpdateDictionaryStamp(dictDir, out count, out stamp);
        if (count == lastDictionaryFileCount && stamp == lastDictionaryStamp)
        {
            return;
        }

        lastDictionaryFileCount = count;
        lastDictionaryStamp = stamp;
        LoadTranslationsFromDirectory(dictDir);
        RefreshAllActiveOverlays();
        Debug.Log("Chinese patch hot-reloaded " + translations.Count + " exact and " + regexTranslations.Count + " regex translations.");
    }

    private void RefreshAllActiveOverlays()
    {
        for (int i = overlayList.Count - 1; i >= 0; i--)
        {
            OverlayInfo info = overlayList[i];
            if (info == null || info.Source == null || info.Child == null || info.Mesh == null)
            {
                continue;
            }
            string current = info.Source.text ?? string.Empty;
            string translated = TranslateForSource(info.Source, current);
            if (string.IsNullOrEmpty(current) || string.IsNullOrEmpty(translated) || string.Equals(translated, current, StringComparison.Ordinal))
            {
                RestoreOriginal(info);
                overlays.Remove(info.InstanceId);
                RemoveOverlayAt(i);
            }
            else
            {
                UpdateOverlay(info, current, translated);
            }
        }
    }

    private IEnumerator HarmonyPatchLoop()
    {
        if (TryPatchBoundsFittingSlicedSprite())
        {
            yield break;
        }

        for (int attempt = 0; attempt < HarmonyRetryDelays.Length; attempt++)
        {
            float deadline = Time.unscaledTime + HarmonyRetryDelays[attempt];
            while (Time.unscaledTime < deadline)
            {
                yield return null;
            }
            if (TryPatchBoundsFittingSlicedSprite())
            {
                yield break;
            }
        }

        Debug.LogWarning("Chinese patch: Harmony was not detected after retries; BoundsFittingSlicedSprite guard skipped. Verify ReiPatcher patched UnityEngine.dll.");
    }

    private IEnumerator ScanLoop()
    {
        while (true)
        {
            try
            {
                CheckHotReload();
                ScanTexts();
            }
            catch (Exception exception)
            {
                Debug.LogError("Chinese text scan failed: " + exception);
            }

            float nextScanTime = Time.unscaledTime + ScanIntervalSeconds;
            while (Time.unscaledTime < nextScanTime)
            {
                yield return null;
                int curScene = SceneManager.GetActiveScene().buildIndex;
                if (curScene != lastSceneIndex)
                {
                    lastSceneIndex = curScene;
                    ClearDynamicCache();
                    break;
                }
            }
        }
    }

    private void LateUpdate()
    {
        if (!initialized || overlayList.Count == 0)
        {
            return;
        }

        for (int i = overlayList.Count - 1; i >= 0; i--)
        {
            OverlayInfo info = overlayList[i];
            if (info == null || info.Source == null || info.Child == null || info.Mesh == null)
            {
                if (info != null)
                {
                    if (info.Child != null)
                    {
                        UnityEngine.Object.Destroy(info.Child);
                    }
                    overlays.Remove(info.InstanceId);
                }
                RemoveOverlayAt(i);
                continue;
            }

            if (!info.Source.gameObject.activeInHierarchy)
            {
                continue;
            }

            Behaviour srcBehaviour = info.Source as Behaviour;
            bool sourceComponentEnabled = srcBehaviour == null || srcBehaviour.enabled;

            if (info.OriginalRenderer != null)
            {
                if (info.OriginalRenderer.enabled)
                {
                    info.OriginalRenderer.enabled = false;
                }
                if (info.Renderer != null)
                {
                    if (info.Renderer.enabled != sourceComponentEnabled)
                    {
                        info.Renderer.enabled = sourceComponentEnabled;
                    }
                    if (info.Renderer.sortingLayerID != info.OriginalRenderer.sortingLayerID)
                    {
                        info.Renderer.sortingLayerID = info.OriginalRenderer.sortingLayerID;
                    }
                    if (info.Renderer.sortingOrder != info.OriginalRenderer.sortingOrder)
                    {
                        info.Renderer.sortingOrder = info.OriginalRenderer.sortingOrder;
                    }
                }
            }

            Color srcColor = info.Source.color;
            if (info.Mesh.color != srcColor)
            {
                info.Mesh.color = srcColor;
            }

            string current = info.Source.text ?? string.Empty;
            bool textChanged = !object.ReferenceEquals(info.SourceText, current)
                && !string.Equals(info.SourceText, current, StringComparison.Ordinal);
            bool layoutChanged = info.LastAnchor != info.Source.anchor
                || info.LastScale != info.Source.scale
                || info.LastWrapWidth != info.Source.wordWrapWidth
                || info.LastFormatting != info.Source.formatting;

            if (textChanged || layoutChanged)
            {
                if (info.IsTextInput && !IsAllowedTextInputPlaceholder(current))
                {
                    RestoreOriginal(info);
                    overlays.Remove(info.InstanceId);
                    RemoveOverlayAt(i);
                    continue;
                }

                string translated = TranslateForSource(info.Source, current);
                if (string.IsNullOrEmpty(current) || string.IsNullOrEmpty(translated) || string.Equals(translated, current, StringComparison.Ordinal))
                {
                    RestoreOriginal(info);
                    overlays.Remove(info.InstanceId);
                    RemoveOverlayAt(i);
                }
                else
                {
                    UpdateOverlay(info, current, translated);
                }
            }
        }
    }

    private void RemoveOverlayAt(int index)
    {
        int last = overlayList.Count - 1;
        if (index != last)
        {
            overlayList[index] = overlayList[last];
        }
        overlayList.RemoveAt(last);
    }

    private void ScanTexts()
    {
        tk2dTextMesh[] texts = UnityEngine.Object.FindObjectsOfType<tk2dTextMesh>();
        for (int i = 0; i < texts.Length; i++)
        {
            tk2dTextMesh source = texts[i];
            if (source == null || !source.gameObject.activeInHierarchy)
            {
                continue;
            }

            int id = source.GetInstanceID();
            OverlayInfo info;
            if (overlays.TryGetValue(id, out info) && info != null && info.Child != null && info.Mesh != null)
            {
                // Tracked overlays are synced immediately in LateUpdate.
                continue;
            }

            Behaviour srcBehaviour = source as Behaviour;
            if (srcBehaviour != null && !srcBehaviour.enabled)
            {
                continue;
            }

            // Never create a visible Chinese overlay for a label whose original MeshRenderer is intentionally disabled.
            MeshRenderer origRenderer = source.GetComponent<MeshRenderer>();
            if (origRenderer == null || !origRenderer.enabled)
            {
                continue;
            }

            bool isTextInput = source.GetComponentInParent<tk2dUITextInput>() != null;
            string current = source.text ?? string.Empty;
            if (isTextInput && !IsAllowedTextInputPlaceholder(current))
            {
                continue;
            }

            string translated = TranslateForSource(source, current);
            if (string.IsNullOrEmpty(current) || string.IsNullOrEmpty(translated) || string.Equals(translated, current, StringComparison.Ordinal))
            {
                if (logMissingTranslations && !string.IsNullOrEmpty(current) && loggedMissingTexts.Count < 512)
                {
                    string norm = NormalizeNewlines(current).Trim();
                    if (norm.Length > 0 && !IsNonTranslatableNumericOrSymbol(norm) && !loggedMissingTexts.Contains(norm))
                    {
                        loggedMissingTexts.Add(norm);
                        Debug.Log("[ChinesePatch Missing] " + norm.Replace("\n", "\\n"));
                    }
                }
                continue;
            }

            info = CreateOverlay(source, origRenderer, current, translated, isTextInput);
            if (info != null)
            {
                overlays[id] = info;
                overlayList.Add(info);
            }
        }
    }

    internal static bool IsAllowedTextInputPlaceholder(string text)
    {
        string trimmed = (text ?? string.Empty).Trim();
        return string.Equals(trimmed, "Player name", StringComparison.Ordinal)
            || string.Equals(trimmed, "a preset name...", StringComparison.Ordinal);
    }

    internal static bool IsNonTranslatableNumericOrSymbol(string text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return true;
        }
        string trimmed = text.Trim();
        if (trimmed.Length == 0)
        {
            return true;
        }
        bool hasLetter = false;
        for (int i = 0; i < trimmed.Length; i++)
        {
            char c = trimmed[i];
            if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z'))
            {
                hasLetter = true;
                break;
            }
        }
        if (!hasLetter)
        {
            return true;
        }
        if (NumericOrUnitStatRegex.IsMatch(trimmed) || ResolutionTokenRegex.IsMatch(trimmed))
        {
            return true;
        }
        return false;
    }

    private string TranslateForSource(tk2dTextMesh source, string text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return text;
        }

        string trimmed = text.Trim();
        if (string.Equals(trimmed, "Close", StringComparison.Ordinal))
        {
            string goName = source != null ? source.name : string.Empty;
            if (goName.IndexOf("roam", StringComparison.OrdinalIgnoreCase) >= 0)
            {
                return "近";
            }
        }

        return TranslateText(text);
    }

    internal string TranslateText(string rawText)
    {
        if (string.IsNullOrEmpty(rawText))
        {
            return rawText;
        }

        // Fast path: static exact translations are already O(1); do not duplicate them into dynamicCache.
        string direct;
        if (translations.TryGetValue(rawText, out direct))
        {
            return direct;
        }

        string cached;
        if (dynamicCache.TryGetValue(rawText, out cached))
        {
            return cached;
        }

        // Fast path: skip regex evaluation and cache churn for dynamic FPS / numeric / unit-stat values.
        if (IsNonTranslatableNumericOrSymbol(rawText))
        {
            return rawText;
        }

        string result = TranslateCore(rawText);
        CacheDynamicTranslation(rawText, result);
        return result;
    }

    private void CacheDynamicTranslation(string key, string value)
    {
        if (dynamicCache.ContainsKey(key))
        {
            dynamicCache[key] = value;
            return;
        }

        while (dynamicCache.Count >= MaxDynamicCacheEntries && dynamicCacheOrder.Count > 0)
        {
            string oldest = dynamicCacheOrder.Dequeue();
            dynamicCache.Remove(oldest);
        }

        dynamicCache[key] = value;
        dynamicCacheOrder.Enqueue(key);
    }

    internal int GetDynamicCacheCount()
    {
        return dynamicCache.Count;
    }

    internal void ClearDynamicCache()
    {
        dynamicCache.Clear();
        dynamicCacheOrder.Clear();
    }

    private string TranslateCore(string rawText)
    {
        string text = NormalizeNewlines(rawText);

        string value;
        if (translations.TryGetValue(text, out value))
        {
            return value;
        }

        string trimmed = text.Trim();
        if (trimmed.Length > 0 && translations.TryGetValue(trimmed, out value))
        {
            return value;
        }

        if (trimmed.Length >= 20)
        {
            string collapsed = CollapseWhitespace(trimmed);
            if (collapsedTranslations.TryGetValue(collapsed, out value))
            {
                return value;
            }
        }

        // Dynamic button hover/open suffix: "<Label> >"
        if (trimmed.EndsWith(" >", StringComparison.Ordinal) && trimmed.Length > 2)
        {
            string baseText = trimmed.Substring(0, trimmed.Length - 2);
            string baseTranslated = TranslateCore(baseText);
            if (!string.Equals(baseTranslated, baseText, StringComparison.Ordinal))
            {
                return baseTranslated + " >";
            }
        }

        // Composite prefix patterns with inner entity/ability/achievement translation
        if (trimmed.StartsWith("Passive: ", StringComparison.Ordinal))
        {
            string inner = trimmed.Substring(9);
            return "被动：" + TranslateInner(inner);
        }
        if (trimmed.StartsWith("Active: ", StringComparison.Ordinal))
        {
            string inner = trimmed.Substring(8);
            return "主动：" + TranslateInner(inner);
        }
        if (trimmed.StartsWith("Ultimate: ", StringComparison.Ordinal))
        {
            string inner = trimmed.Substring(10);
            return "终极技能：" + TranslateInner(inner);
        }
        if (trimmed.StartsWith("Spawned as: ", StringComparison.Ordinal))
        {
            string inner = trimmed.Substring(12);
            return "出生为：" + TranslateInner(inner);
        }

        Match reqAchMatch = RequiresAchievementRegex.Match(trimmed);
        if (reqAchMatch.Success)
        {
            string achName = TranslateInner(reqAchMatch.Groups[1].Value.Trim());
            string achDesc = TranslateInner(reqAchMatch.Groups[2].Value.Trim());
            return "需要成就：\n" + achName + "：" + achDesc;
        }

        Match achUnlockedMatch = AchievementUnlockedRegex.Match(trimmed);
        if (achUnlockedMatch.Success)
        {
            string achName = TranslateInner(achUnlockedMatch.Groups[1].Value.Trim());
            return "成就“" + achName + "”已解锁！";
        }

        for (int i = 0; i < regexTranslations.Count; i++)
        {
            RegexTranslation item = regexTranslations[i];
            if (item.Pattern.IsMatch(text))
            {
                return item.Pattern.Replace(text, item.Replacement);
            }
            if (trimmed.Length > 0 && trimmed != text && item.Pattern.IsMatch(trimmed))
            {
                return item.Pattern.Replace(trimmed, item.Replacement);
            }
        }

        return rawText;
    }

    private string TranslateInner(string inner)
    {
        if (string.IsNullOrEmpty(inner))
        {
            return inner;
        }
        string clean = inner.Trim();
        string val;
        if (translations.TryGetValue(clean, out val))
        {
            return val;
        }
        // Try stripping trailing (Clone) or similar if ever passed
        if (clean.EndsWith("(Clone)", StringComparison.Ordinal))
        {
            string noClone = clean.Substring(0, clean.Length - 7).Trim();
            if (translations.TryGetValue(noClone, out val))
            {
                return val;
            }
        }
        return clean;
    }

    internal static string CollapseWhitespace(string text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return text;
        }
        return WhitespaceRunRegex.Replace(text.Trim(), " ");
    }

    internal static string NormalizeNewlines(string text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return text;
        }
        if (text.IndexOf('\r') >= 0)
        {
            text = text.Replace("\r\n", "\n").Replace('\r', '\n');
        }
        return text;
    }

    private OverlayInfo CreateOverlay(tk2dTextMesh source, MeshRenderer originalRenderer, string original, string translated, bool isTextInput)
    {
        if (originalRenderer == null || chineseFont == null)
        {
            return null;
        }

        bool originalWasEnabled = originalRenderer.enabled;

        // Remove any stale __CN_Text children if somehow present
        Transform existing = source.transform.Find(OverlayChildName);
        if (existing != null)
        {
            UnityEngine.Object.Destroy(existing.gameObject);
        }

        GameObject child = null;
        try
        {
            child = new GameObject(OverlayChildName);
            child.layer = source.gameObject.layer;
            child.transform.SetParent(source.transform, false);
            child.transform.localPosition = Vector3.zero;
            child.transform.localRotation = Quaternion.identity;

            TextMesh mesh = child.AddComponent<TextMesh>();
            mesh.font = chineseFont;
            mesh.fontSize = FontPixelSize;
            mesh.characterSize = FontCharacterSize;
            mesh.fontStyle = ChineseFontStyle;
            mesh.lineSpacing = 1.05f;
            mesh.richText = false;
            mesh.anchor = source.anchor;
            mesh.alignment = GetAlignment(source.anchor);
            mesh.color = source.color;

            MeshRenderer renderer = child.GetComponent<MeshRenderer>();
            renderer.sharedMaterial = chineseFont.material;
            renderer.sortingLayerID = originalRenderer.sortingLayerID;
            renderer.sortingOrder = originalRenderer.sortingOrder;

            OverlayInfo info = new OverlayInfo
            {
                InstanceId = source.GetInstanceID(),
                Source = source,
                OriginalRenderer = originalRenderer,
                OriginalRendererWasEnabled = originalWasEnabled,
                Child = child,
                Mesh = mesh,
                Renderer = renderer,
                SourceText = original,
                IsTextInput = isTextInput
            };

            ApplyTextAndLayout(info, original, translated);
            originalRenderer.enabled = false;
            return info;
        }
        catch
        {
            originalRenderer.enabled = originalWasEnabled;
            if (child != null)
            {
                UnityEngine.Object.Destroy(child);
            }
            throw;
        }
    }

    private void UpdateOverlay(OverlayInfo info, string original, string translated)
    {
        info.SourceText = original;
        info.Mesh.color = info.Source.color;
        info.Mesh.anchor = info.Source.anchor;
        info.Mesh.alignment = GetAlignment(info.Source.anchor);
        ApplyTextAndLayout(info, original, translated);
        if (info.OriginalRenderer != null)
        {
            info.OriginalRenderer.enabled = false;
        }
    }

    private void ApplyTextAndLayout(OverlayInfo info, string original, string translated)
    {
        tk2dTextMesh source = info.Source;
        info.LastAnchor = source.anchor;
        info.LastScale = source.scale;
        info.LastWrapWidth = source.wordWrapWidth;
        info.LastFormatting = source.formatting;

        string cleanText = StripFormatting(translated, source.formatting || source.inlineStyling);
        cleanText = NormalizeNewlines(cleanText);

        // 1. Deterministic canonical scale derived from tk2d font cap-height & source.scale.y.
        // Completely independent of animation tween scale or English character descenders!
        float tkCapHeight = GetTk2dCapHeight(source.font);
        float srcScaleY = Mathf.Abs(source.scale.y);
        float srcScaleX = Mathf.Abs(source.scale.x);
        if (srcScaleY <= 0.0001f) srcScaleY = 0.3f;
        if (srcScaleX <= 0.0001f) srcScaleX = srcScaleY;

        float targetEmHeight = tkCapHeight * srcScaleY * OpticalCapRatio * chineseFontScale;
        float uniformScale = targetEmHeight / ChineseEmLocalHeight;
        if (uniformScale <= 0.0001f || float.IsNaN(uniformScale) || float.IsInfinity(uniformScale))
        {
            uniformScale = srcScaleY;
        }

        // 2. Determine allowed local wrap width using tk2d's actual rendered English width as ground truth.
        float wrapWidth = 0f;
        if (source.wordWrapWidth > 0 && source.font != null && source.font.texelSize.x > 0f)
        {
            wrapWidth = source.wordWrapWidth * source.font.texelSize.x * srcScaleX;
        }

        float origLocalWidth = 0f;
        try
        {
            Bounds est = source.GetEstimatedMeshBoundsForString(original);
            if (est.size.x > 0.01f)
            {
                origLocalWidth = est.size.x;
            }
        }
        catch
        {
            // Ignore if font not ready
        }

        bool isMultiLineOriginal = original.IndexOf('\n') >= 0 || original.IndexOf('\r') >= 0;
        bool isMultiLineTranslated = cleanText.IndexOf('\n') >= 0;
        bool isLongParagraph = isMultiLineOriginal || isMultiLineTranslated || cleanText.Length >= 16;

        float maxLocalWidth = 0f;
        if (source.formatting && wrapWidth > 0.01f)
        {
            maxLocalWidth = origLocalWidth > 0.01f ? Mathf.Max(wrapWidth, origLocalWidth) : wrapWidth;
        }
        else if (isLongParagraph)
        {
            maxLocalWidth = origLocalWidth > 0.01f ? origLocalWidth * 1.04f : wrapWidth;
        }
        else if (wrapWidth > 0.01f)
        {
            maxLocalWidth = origLocalWidth > 0.01f ? Mathf.Max(wrapWidth, origLocalWidth * 1.05f) : wrapWidth;
        }

        // Request glyphs in dynamic texture before measuring widths.
        chineseFont.RequestCharactersInTexture(cleanText, FontPixelSize, ChineseFontStyle);

        string finalText = cleanText;
        float finalScale = uniformScale;

        if (maxLocalWidth > 0.01f)
        {
            float maxPxWidthAtCanonical = maxLocalWidth / (PixelToLocalUnit * uniformScale);

            if (isLongParagraph)
            {
                // Wrap paragraphs cleanly to fit maxLocalWidth while preserving uniform readable font size.
                finalText = WrapText(cleanText, maxPxWidthAtCanonical);
                // Re-measure widest wrapped line; only shrink slightly if a single unbreakable token still exceeds.
                float widestPx = MeasureMaxLineWidthPx(finalText);
                float widestLocal = widestPx * PixelToLocalUnit * uniformScale;
                if (widestLocal > maxLocalWidth * 1.05f)
                {
                    finalScale = uniformScale * (maxLocalWidth / widestLocal);
                }
            }
            else
            {
                // Short single-line button / label / card title: keep on 1 line; gently shrink only if wider than box.
                float linePx = MeasureMaxLineWidthPx(cleanText);
                float lineLocal = linePx * PixelToLocalUnit * uniformScale;
                if (lineLocal > maxLocalWidth)
                {
                    float fitRatio = maxLocalWidth / lineLocal;
                    if (fitRatio >= 0.58f || !source.formatting)
                    {
                        finalScale = uniformScale * fitRatio;
                    }
                    else
                    {
                        finalText = WrapText(cleanText, maxPxWidthAtCanonical);
                    }
                }
            }
        }

        float signX = source.scale.x < 0f ? -1f : 1f;
        float signY = source.scale.y < 0f ? -1f : 1f;
        info.Mesh.text = finalText;
        info.Child.transform.localScale = new Vector3(finalScale * signX, finalScale * signY, 1f);

        // Local-space anchor alignment: tk2dTextMesh and TextMesh share the exact same TextAnchor origin (0,0,0).
        // Add subtle padding for Lower* headers so Chinese glyphs sit cleanly above sliders and divider lines.
        float yOffset = 0f;
        if (source.anchor == TextAnchor.LowerLeft || source.anchor == TextAnchor.LowerCenter || source.anchor == TextAnchor.LowerRight)
        {
            yOffset = targetEmHeight * 0.24f;
        }
        else if (source.anchor == TextAnchor.UpperLeft || source.anchor == TextAnchor.UpperCenter || source.anchor == TextAnchor.UpperRight)
        {
            yOffset = -targetEmHeight * 0.05f;
        }
        info.Child.transform.localPosition = new Vector3(0f, yOffset, 0f);
    }

    private float GetTk2dCapHeight(tk2dFontData font)
    {
        if (font == null)
        {
            return 2.4f;
        }

        float cached;
        if (fontCapHeightCache.TryGetValue(font, out cached))
        {
            return cached;
        }

        float cap = 0f;
        try
        {
            tk2dFontChar ch = null;
            if (font.useDictionary && font.charDict != null)
            {
                if (!font.charDict.TryGetValue('H', out ch))
                {
                    font.charDict.TryGetValue('A', out ch);
                }
            }
            else if (font.chars != null)
            {
                if ('H' < font.chars.Length) ch = font.chars['H'];
                if ((ch == null || Mathf.Abs(ch.p1.y - ch.p0.y) <= 0.0001f) && 'A' < font.chars.Length) ch = font.chars['A'];
            }
            if (ch != null)
            {
                cap = Mathf.Abs(ch.p1.y - ch.p0.y);
            }
        }
        catch
        {
            cap = 0f;
        }

        if (cap <= 0.01f)
        {
            cap = font.lineHeight > 0.01f ? font.lineHeight * 0.62f : 2.4f;
        }

        fontCapHeightCache[font] = cap;
        return cap;
    }

    private float GetCharAdvancePx(char c)
    {
        if (chineseFont != null)
        {
            CharacterInfo ci;
            if (chineseFont.GetCharacterInfo(c, out ci, FontPixelSize, ChineseFontStyle))
            {
                if (ci.advance > 0)
                {
                    return ci.advance;
                }
            }
        }
        return c > 127 ? FontPixelSize : (FontPixelSize * 0.52f);
    }

    internal float MeasureMaxLineWidthPx(string text)
    {
        float maxW = 0f;
        float curW = 0f;
        for (int i = 0; i < text.Length; i++)
        {
            char c = text[i];
            if (c == '\n')
            {
                if (curW > maxW) maxW = curW;
                curW = 0f;
            }
            else
            {
                curW += GetCharAdvancePx(c);
            }
        }
        if (curW > maxW) maxW = curW;
        return maxW;
    }

    internal string WrapText(string text, float maxWidthPx)
    {
        if (maxWidthPx <= FontPixelSize * 1.5f)
        {
            return text;
        }

        StringBuilder sb = new StringBuilder(text.Length + 16);
        string[] paragraphs = text.Split('\n');
        for (int p = 0; p < paragraphs.Length; p++)
        {
            if (p > 0)
            {
                sb.Append('\n');
            }
            string para = paragraphs[p];
            if (para.Length == 0)
            {
                continue;
            }

            float lineW = 0f;
            int lineStart = sb.Length;
            int lastBreakIndex = -1;
            int i = 0;

            while (i < para.Length)
            {
                char c = para[i];
                float cw = GetCharAdvancePx(c);

                if (lineW + cw > maxWidthPx && sb.Length > lineStart)
                {
                    // Avoid orphan closing punctuation at start of next line
                    if (NoStartPunctuation.IndexOf(c) >= 0)
                    {
                        sb.Append(c);
                        i++;
                        if (i < para.Length)
                        {
                            sb.Append('\n');
                            lineW = 0f;
                            lineStart = sb.Length;
                            lastBreakIndex = -1;
                            // Skip leading space on wrapped line
                            while (i < para.Length && para[i] == ' ') i++;
                        }
                        continue;
                    }

                    // If breaking inside an ASCII word, try breaking at last space/CJK boundary
                    if (IsAsciiWordChar(c) && lastBreakIndex > lineStart)
                    {
                        int tailLen = sb.Length - lastBreakIndex;
                        if (tailLen > 0 && tailLen <= 16)
                        {
                            string tail = sb.ToString(lastBreakIndex, tailLen).TrimStart(' ');
                            sb.Length = lastBreakIndex;
                            // Trim trailing spaces before newline
                            while (sb.Length > lineStart && sb[sb.Length - 1] == ' ') sb.Length--;
                            sb.Append('\n');
                            lineStart = sb.Length;
                            sb.Append(tail);
                            lineW = MeasureMaxLineWidthPx(tail);
                            lastBreakIndex = -1;
                            continue;
                        }
                    }

                    // Avoid leaving opening punctuation at end of previous line
                    if (sb.Length > lineStart + 1 && NoEndPunctuation.IndexOf(sb[sb.Length - 1]) >= 0)
                    {
                        char moved = sb[sb.Length - 1];
                        sb.Length -= 1;
                        sb.Append('\n');
                        lineStart = sb.Length;
                        sb.Append(moved);
                        lineW = GetCharAdvancePx(moved);
                        lastBreakIndex = -1;
                        continue;
                    }

                    while (sb.Length > lineStart && sb[sb.Length - 1] == ' ') sb.Length--;
                    sb.Append('\n');
                    lineW = 0f;
                    lineStart = sb.Length;
                    lastBreakIndex = -1;
                    while (i < para.Length && para[i] == ' ') i++;
                    continue;
                }

                sb.Append(c);
                lineW += cw;
                if (c == ' ' || c > 127)
                {
                    lastBreakIndex = sb.Length;
                }
                i++;
            }
        }
        return sb.ToString();
    }

    internal static bool IsAsciiWordChar(char c)
    {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '%' || c == '-' || c == '+';
    }

    private static TextAlignment GetAlignment(TextAnchor anchor)
    {
        switch (anchor)
        {
            case TextAnchor.LowerLeft:
            case TextAnchor.MiddleLeft:
            case TextAnchor.UpperLeft:
                return TextAlignment.Left;
            case TextAnchor.LowerRight:
            case TextAnchor.MiddleRight:
            case TextAnchor.UpperRight:
                return TextAlignment.Right;
            default:
                return TextAlignment.Center;
        }
    }

    internal static string StripFormatting(string text, bool formatting)
    {
        if (!formatting || string.IsNullOrEmpty(text))
        {
            return text;
        }
        text = StripColorRegex.Replace(text, string.Empty);
        text = StripSizeRegex.Replace(text, string.Empty);
        return text;
    }

    private static void RestoreOriginal(OverlayInfo info)
    {
        if (info.Source != null)
        {
            MeshRenderer renderer = info.OriginalRenderer != null ? info.OriginalRenderer : info.Source.GetComponent<MeshRenderer>();
            if (renderer != null)
            {
                renderer.enabled = info.OriginalRendererWasEnabled;
            }
        }
        if (info.Child != null)
        {
            UnityEngine.Object.Destroy(info.Child);
        }
    }

    private static bool TryPatchBoundsFittingSlicedSprite()
    {
        if (harmonyPatched)
        {
            return true;
        }
        try
        {
            Type targetType = typeof(Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite);
            MethodInfo targetMethod = targetType.GetMethod("RecalculateBounds", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            PropertyInfo boundsProp = targetType.GetProperty("Bounds", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            boundsSetMethod = !object.ReferenceEquals(boundsProp, null) ? boundsProp.GetSetMethod(true) : null;
            if (object.ReferenceEquals(targetMethod, null) || object.ReferenceEquals(boundsSetMethod, null))
            {
                Debug.LogWarning("Chinese patch: BoundsFittingSlicedSprite.RecalculateBounds or Bounds setter not found; skipping Harmony guard.");
                return true;
            }

            Type harmonyType = null;
            Type harmonyMethodType = null;
            Assembly[] assemblies = AppDomain.CurrentDomain.GetAssemblies();
            for (int i = 0; i < assemblies.Length; i++)
            {
                if (object.ReferenceEquals(harmonyType, null))
                {
                    harmonyType = assemblies[i].GetType("Harmony.HarmonyInstance", false);
                }
                if (object.ReferenceEquals(harmonyMethodType, null))
                {
                    harmonyMethodType = assemblies[i].GetType("Harmony.HarmonyMethod", false);
                }
            }

            if (object.ReferenceEquals(harmonyType, null) || object.ReferenceEquals(harmonyMethodType, null))
            {
                return false;
            }

            MethodInfo createMethod = harmonyType.GetMethod("Create", BindingFlags.Public | BindingFlags.Static, null, new Type[] { typeof(string) }, null);
            object harmony = createMethod.Invoke(null, new object[] { "FeedGrowChineseRuntime" });

            MethodInfo prefixInfo = typeof(FeedGrowChineseRuntime).GetMethod("BoundsFittingPrefix", BindingFlags.Static | BindingFlags.NonPublic);
            object prefixHarmonyMethod = Activator.CreateInstance(harmonyMethodType, new object[] { prefixInfo });

            MethodInfo patchMethod = harmonyType.GetMethod("Patch", new Type[] { typeof(MethodBase), harmonyMethodType, harmonyMethodType, harmonyMethodType });
            patchMethod.Invoke(harmony, new object[] { targetMethod, prefixHarmonyMethod, null, null });
            harmonyPatched = true;
            Debug.Log("Chinese patch: BoundsFittingSlicedSprite.RecalculateBounds guarded successfully.");
            return true;
        }
        catch (Exception ex)
        {
            Debug.LogWarning("Chinese patch: Could not patch BoundsFittingSlicedSprite: " + ex.Message);
            return false;
        }
    }

    internal static bool BoundsFittingPrefix(Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite __instance)
    {
        if (__instance == null || __instance.TargetContainer == null)
        {
            return false;
        }

        Renderer[] renderers = __instance.TargetContainer.GetComponentsInChildren<Renderer>();
        if (renderers == null || renderers.Length == 0 || renderers[0] == null)
        {
            return false;
        }

        // Only take over bounds calculation if this container contains a Chinese overlay
        // or an enabled Renderer without a MeshFilter (which would throw NullReferenceException in the original method).
        bool needsCustomBounds = false;
        for (int i = 0; i < renderers.Length; i++)
        {
            Renderer r = renderers[i];
            if (r == null)
            {
                continue;
            }
            if (string.Equals(r.gameObject.name, OverlayChildName, StringComparison.Ordinal))
            {
                needsCustomBounds = true;
                break;
            }
            if (r.enabled)
            {
                MeshFilter mf = r.GetComponent<MeshFilter>();
                if (mf == null)
                {
                    needsCustomBounds = true;
                    break;
                }
            }
        }

        if (!needsCustomBounds)
        {
            return true;
        }

        bool hasBounds = false;
        Bounds combined = new Bounds();
        for (int i = 0; i < renderers.Length; i++)
        {
            Renderer r = renderers[i];
            if (r == null || !r.enabled)
            {
                continue;
            }

            bool valid = false;
            MeshFilter mf = r.GetComponent<MeshFilter>();
            if (mf != null && mf.sharedMesh != null)
            {
                valid = true;
            }
            else
            {
                TextMesh tm = r.GetComponent<TextMesh>();
                if (tm != null && !string.IsNullOrEmpty(tm.text))
                {
                    valid = true;
                }
            }

            if (!valid)
            {
                continue;
            }

            Bounds rb = r.bounds;
            if (!hasBounds)
            {
                combined = rb;
                hasBounds = true;
            }
            else
            {
                combined.Encapsulate(rb);
            }
        }

        if (!object.ReferenceEquals(boundsSetMethod, null))
        {
            boundsSetMethod.Invoke(__instance, new object[] { hasBounds ? combined : new Bounds() });
        }
        return false;
    }
}
