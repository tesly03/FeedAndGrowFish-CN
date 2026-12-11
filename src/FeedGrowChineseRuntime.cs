using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using UnityEngine;
using UnityEngine.SceneManagement;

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
    private readonly Dictionary<string, string> translateCache = new Dictionary<string, string>(StringComparer.Ordinal);
    private readonly Dictionary<int, OverlayInfo> overlays = new Dictionary<int, OverlayInfo>();
    private readonly List<OverlayInfo> overlayList = new List<OverlayInfo>();
    private readonly Dictionary<tk2dFontData, float> fontCapHeightCache = new Dictionary<tk2dFontData, float>();

    private Font chineseFont;
    private bool initialized;
    private int lastSceneIndex = -1;

    private static readonly Regex StripColorRegex = new Regex(@"\^[cC][0-9a-fA-F]{4,8}", RegexOptions.Compiled);
    private static readonly Regex StripSizeRegex = new Regex(@"\^[sS][0-9]+", RegexOptions.Compiled);
    private static readonly Regex WhitespaceRunRegex = new Regex(@"\s+", RegexOptions.Compiled);
    private static readonly Regex AchievementUnlockedRegex = new Regex(@"^Achievement '(.+)' unlocked!$", RegexOptions.Compiled);
    private static readonly Regex RequiresAchievementRegex = new Regex(@"^Requires achievement:\n([^:\n]+): (.+)$", RegexOptions.Compiled | RegexOptions.Singleline);

    private static readonly string NoStartPunctuation = "，。！？；：、）》」】”’,.!?;:)]}%>";
    private static readonly string NoEndPunctuation = "（《「【“‘([{";

    private void Awake()
    {
        instance = this;
        StartCoroutine(Initialize());
    }

    private IEnumerator Initialize()
    {
        for (int frame = 0; frame < 20; frame++)
        {
            yield return null;
        }
        try
        {
            chineseFont = CreateChineseFont();
            LoadTranslations();
            TryPatchBoundsFittingSlicedSprite();
            initialized = true;
            lastSceneIndex = SceneManager.GetActiveScene().buildIndex;
            Debug.Log("Chinese patch initialized with " + translations.Count + " exact translations and " + regexTranslations.Count + " regex translations. Font: " + (chineseFont == null ? "missing" : chineseFont.name));
            StartCoroutine(ScanLoop());
        }
        catch (Exception exception)
        {
            Debug.LogError("Chinese patch initialization failed: " + exception);
        }
    }

    private Font CreateChineseFont()
    {
        string[] preferred =
        {
            "Microsoft YaHei",
            "Microsoft YaHei UI",
            "SimHei",
            "DengXian",
            "Noto Sans CJK SC",
            "Arial Unicode MS"
        };
        string selected = "Arial";
        try
        {
            string[] installed = Font.GetOSInstalledFontNames();
            for (int i = 0; i < preferred.Length; i++)
            {
                for (int j = 0; j < installed.Length; j++)
                {
                    if (string.Equals(preferred[i], installed[j], StringComparison.OrdinalIgnoreCase))
                    {
                        selected = installed[j];
                        return Font.CreateDynamicFontFromOSFont(selected, FontPixelSize);
                    }
                }
            }
        }
        catch (Exception exception)
        {
            Debug.LogWarning("Could not enumerate system fonts: " + exception.Message);
        }
        return Font.CreateDynamicFontFromOSFont(selected, FontPixelSize);
    }

    private void LoadTranslations()
    {
        translations.Clear();
        collapsedTranslations.Clear();
        regexTranslations.Clear();
        translateCache.Clear();

        string directory = Path.Combine(GameRoot, @"AutoTranslator\Translation\zh-CN\Text");
        if (!Directory.Exists(directory))
        {
            Debug.LogWarning("Translation directory not found: " + directory);
            return;
        }

        string[] files = Directory.GetFiles(directory, "*.txt");
        Array.Sort(files, StringComparer.OrdinalIgnoreCase);

        int duplicateCount = 0;
        for (int i = 0; i < files.Length; i++)
        {
            string file = files[i];
            string name = Path.GetFileName(file);
            if (name.StartsWith("_", StringComparison.Ordinal))
            {
                continue;
            }
            using (StreamReader reader = new StreamReader(file, Encoding.UTF8, true))
            {
                int lineNo = 0;
                while (!reader.EndOfStream)
                {
                    lineNo++;
                    string line = reader.ReadLine();
                    if (string.IsNullOrEmpty(line) || line.StartsWith("#", StringComparison.Ordinal) || line.StartsWith(";", StringComparison.Ordinal))
                    {
                        continue;
                    }
                    int separator = line.IndexOf('=');
                    if (separator <= 0)
                    {
                        continue;
                    }
                    string key = NormalizeNewlines(line.Substring(0, separator).Replace("\\n", "\n"));
                    string value = NormalizeNewlines(line.Substring(separator + 1).Replace("\\n", "\n"));
                    if (string.IsNullOrEmpty(key) || string.IsNullOrEmpty(value))
                    {
                        continue;
                    }
                    if (key.StartsWith("r:", StringComparison.Ordinal))
                    {
                        try
                        {
                            regexTranslations.Add(new RegexTranslation
                            {
                                Pattern = new Regex(key.Substring(2), RegexOptions.Compiled),
                                Replacement = value
                            });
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
                            duplicateCount++;
                            Debug.LogWarning("Duplicate translation key in " + name + ":" + lineNo + ": " + key);
                        }
                        translations[key] = value;
                        if (key.Length >= 20 || key.IndexOf('\n') >= 0)
                        {
                            string collapsed = CollapseWhitespace(key);
                            if (!string.IsNullOrEmpty(collapsed) && !collapsedTranslations.ContainsKey(collapsed))
                            {
                                collapsedTranslations[collapsed] = value;
                            }
                        }
                    }
                }
            }
        }

        if (duplicateCount > 0)
        {
            Debug.LogWarning("Chinese patch loaded with " + duplicateCount + " duplicate key(s).");
        }
    }

    private IEnumerator ScanLoop()
    {
        while (true)
        {
            try
            {
                ScanTexts();
            }
            catch (Exception exception)
            {
                Debug.LogError("Chinese text scan failed: " + exception);
            }
            for (int frame = 0; frame < 6; frame++)
            {
                yield return null;
                int curScene = SceneManager.GetActiveScene().buildIndex;
                if (curScene != lastSceneIndex)
                {
                    lastSceneIndex = curScene;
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

            // Keep original hidden and sync color/alpha/sorting every frame (zero allocation).
            if (info.OriginalRenderer != null)
            {
                if (info.OriginalRenderer.enabled)
                {
                    info.OriginalRenderer.enabled = false;
                }
                if (info.Renderer != null)
                {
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

            bool isTextInput = source.GetComponentInParent<tk2dUITextInput>() != null;
            string current = source.text ?? string.Empty;
            if (isTextInput && !IsAllowedTextInputPlaceholder(current))
            {
                continue;
            }

            string translated = TranslateForSource(source, current);
            if (string.IsNullOrEmpty(current) || string.IsNullOrEmpty(translated) || string.Equals(translated, current, StringComparison.Ordinal))
            {
                continue;
            }

            info = CreateOverlay(source, current, translated, isTextInput);
            if (info != null)
            {
                overlays[id] = info;
                overlayList.Add(info);
            }
        }
    }

    private static bool IsAllowedTextInputPlaceholder(string text)
    {
        string trimmed = (text ?? string.Empty).Trim();
        return string.Equals(trimmed, "Player name", StringComparison.Ordinal);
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

        return Translate(text);
    }

    private string Translate(string rawText)
    {
        if (string.IsNullOrEmpty(rawText))
        {
            return rawText;
        }

        string cached;
        if (translateCache.TryGetValue(rawText, out cached))
        {
            return cached;
        }

        string result = TranslateCore(rawText);
        if (translateCache.Count < 2048)
        {
            translateCache[rawText] = result;
        }
        return result;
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

    private static string CollapseWhitespace(string text)
    {
        if (string.IsNullOrEmpty(text))
        {
            return text;
        }
        return WhitespaceRunRegex.Replace(text.Trim(), " ");
    }

    private static string NormalizeNewlines(string text)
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

    private OverlayInfo CreateOverlay(tk2dTextMesh source, string original, string translated, bool isTextInput)
    {
        MeshRenderer originalRenderer = source.GetComponent<MeshRenderer>();
        if (originalRenderer == null)
        {
            return null;
        }

        // Remove any stale __CN_Text children if somehow present
        Transform existing = source.transform.Find("__CN_Text");
        if (existing != null)
        {
            UnityEngine.Object.Destroy(existing.gameObject);
        }

        GameObject child = null;
        try
        {
            child = new GameObject("__CN_Text");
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
            originalRenderer.enabled = true;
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

        float targetEmHeight = tkCapHeight * srcScaleY * OpticalCapRatio;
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
        CharacterInfo ci;
        if (chineseFont.GetCharacterInfo(c, out ci, FontPixelSize, ChineseFontStyle))
        {
            if (ci.advance > 0)
            {
                return ci.advance;
            }
        }
        return c > 127 ? FontPixelSize : (FontPixelSize * 0.52f);
    }

    private float MeasureMaxLineWidthPx(string text)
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

    private string WrapText(string text, float maxWidthPx)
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

    private static bool IsAsciiWordChar(char c)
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

    private static string StripFormatting(string text, bool formatting)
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
                renderer.enabled = true;
            }
        }
        if (info.Child != null)
        {
            UnityEngine.Object.Destroy(info.Child);
        }
    }

    private static void TryPatchBoundsFittingSlicedSprite()
    {
        if (harmonyPatched)
        {
            return;
        }
        try
        {
            Type targetType = typeof(Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite);
            MethodInfo targetMethod = targetType.GetMethod("RecalculateBounds", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            PropertyInfo boundsProp = targetType.GetProperty("Bounds", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
            boundsSetMethod = !object.ReferenceEquals(boundsProp, null) ? boundsProp.GetSetMethod(true) : null;
            if (object.ReferenceEquals(targetMethod, null) || object.ReferenceEquals(boundsSetMethod, null))
            {
                return;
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
                Debug.LogWarning("Chinese patch: Harmony not loaded, skipping BoundsFittingSlicedSprite guard.");
                return;
            }

            MethodInfo createMethod = harmonyType.GetMethod("Create", BindingFlags.Public | BindingFlags.Static, null, new Type[] { typeof(string) }, null);
            object harmony = createMethod.Invoke(null, new object[] { "FeedGrowChineseRuntime" });

            MethodInfo prefixInfo = typeof(FeedGrowChineseRuntime).GetMethod("BoundsFittingPrefix", BindingFlags.Static | BindingFlags.NonPublic);
            object prefixHarmonyMethod = Activator.CreateInstance(harmonyMethodType, new object[] { prefixInfo });

            MethodInfo patchMethod = harmonyType.GetMethod("Patch", new Type[] { typeof(MethodBase), harmonyMethodType, harmonyMethodType, harmonyMethodType });
            patchMethod.Invoke(harmony, new object[] { targetMethod, prefixHarmonyMethod, null, null });
            harmonyPatched = true;
            Debug.Log("Chinese patch: BoundsFittingSlicedSprite.RecalculateBounds guarded successfully.");
        }
        catch (Exception ex)
        {
            Debug.LogWarning("Chinese patch: Could not patch BoundsFittingSlicedSprite: " + ex.Message);
        }
    }

    private static bool BoundsFittingPrefix(Assets.Code.GameLogic.UI.BoundsFittingSlicedSprite __instance)
    {
        if (__instance == null || __instance.TargetContainer == null)
        {
            return false;
        }

        Renderer[] renderers = __instance.TargetContainer.GetComponentsInChildren<Renderer>();
        if (renderers == null || renderers.Length == 0)
        {
            return false;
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

        if (hasBounds && !object.ReferenceEquals(boundsSetMethod, null))
        {
            boundsSetMethod.Invoke(__instance, new object[] { combined });
        }
        return false;
    }
}
