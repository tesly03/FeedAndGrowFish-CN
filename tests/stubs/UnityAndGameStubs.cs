// Minimal non-copyrighted API stubs for compiling and unit-testing FeedGrowChineseRuntime.cs
// in CI without game binaries. Mirrors only the public signatures referenced by the runtime.

using System;
using System.Collections;
using System.Collections.Generic;

namespace UnityEngine
{
    public enum FontStyle { Normal = 0, Bold = 1, Italic = 2, BoldAndItalic = 3 }
    public enum TextAnchor
    {
        UpperLeft = 0, UpperCenter = 1, UpperRight = 2,
        MiddleLeft = 3, MiddleCenter = 4, MiddleRight = 5,
        LowerLeft = 6, LowerCenter = 7, LowerRight = 8
    }
    public enum TextAlignment { Left = 0, Center = 1, Right = 2 }

    public struct Vector2
    {
        public float x;
        public float y;
        public Vector2(float x, float y) { this.x = x; this.y = y; }
    }

    public struct Vector3
    {
        public float x;
        public float y;
        public float z;
        public Vector3(float x, float y, float z) { this.x = x; this.y = y; this.z = z; }
        public static Vector3 zero { get { return new Vector3(0f, 0f, 0f); } }
        public static bool operator ==(Vector3 a, Vector3 b) { return a.x == b.x && a.y == b.y && a.z == b.z; }
        public static bool operator !=(Vector3 a, Vector3 b) { return !(a == b); }
        public override bool Equals(object o) { return o is Vector3 && this == (Vector3)o; }
        public override int GetHashCode() { return x.GetHashCode() ^ y.GetHashCode() ^ z.GetHashCode(); }
    }

    public struct Quaternion
    {
        public static Quaternion identity { get { return new Quaternion(); } }
    }

    public struct Color
    {
        public float r, g, b, a;
        public static bool operator ==(Color a, Color b) { return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a; }
        public static bool operator !=(Color a, Color b) { return !(a == b); }
        public override bool Equals(object o) { return o is Color && this == (Color)o; }
        public override int GetHashCode() { return r.GetHashCode() ^ g.GetHashCode(); }
    }

    public struct Bounds
    {
        public Vector3 center;
        public Vector3 size;
        public Bounds(Vector3 center, Vector3 size) { this.center = center; this.size = size; }
        public void Encapsulate(Bounds bounds) { size = new Vector3(size.x + bounds.size.x, size.y + bounds.size.y, size.z + bounds.size.z); }
    }

    public struct CharacterInfo
    {
        public int advance;
    }

    public static class Mathf
    {
        public static float Abs(float f) { return Math.Abs(f); }
        public static float Max(float a, float b) { return Math.Max(a, b); }
    }

    public static class Time
    {
        public static float unscaledTime = 0f;
    }

    public static class Application
    {
        public static string dataPath = ".";
    }

    public static class Debug
    {
        public static void Log(object message) { }
        public static void LogWarning(object message) { }
        public static void LogError(object message) { }
    }

    public class Object
    {
        public string name = string.Empty;
        public static void DontDestroyOnLoad(Object target) { }
        public static void Destroy(Object obj) { }
        public static T[] FindObjectsOfType<T>() where T : Object { return new T[0]; }
        public int GetInstanceID() { return GetHashCode(); }
    }

    public class Material : Object { }
    public class Mesh : Object { }

    public class Font : Object
    {
        public Material material = new Material();
        public static string[] GetOSInstalledFontNames() { return new string[] { "Microsoft YaHei", "Arial" }; }
        public static Font CreateDynamicFontFromOSFont(string fontname, int size) { Font f = new Font(); f.name = fontname; return f; }
        public static Font CreateDynamicFontFromOSFont(string[] fontnames, int size) { Font f = new Font(); f.name = fontnames.Length > 0 ? fontnames[0] : "Arial"; return f; }
        public void RequestCharactersInTexture(string characters, int size, FontStyle style) { }
        public bool GetCharacterInfo(char ch, out CharacterInfo info, int size, FontStyle style)
        {
            info = new CharacterInfo { advance = ch > 127 ? size : size / 2 };
            return true;
        }
    }

    public class Component : Object
    {
        public GameObject gameObject;
        public Transform transform { get { return gameObject != null ? gameObject.transform : null; } }
        public T GetComponent<T>() where T : Component { return gameObject != null ? gameObject.GetComponent<T>() : null; }
        public T GetComponentInParent<T>() where T : Component { return GetComponent<T>(); }
    }

    public class Transform : Component
    {
        public Vector3 position = Vector3.zero;
        public Vector3 localPosition = Vector3.zero;
        public Quaternion localRotation = Quaternion.identity;
        public Vector3 localScale = new Vector3(1f, 1f, 1f);
        public void SetParent(Transform parent, bool worldPositionStays) { }
        public Transform Find(string n) { return null; }
    }

    public class Behaviour : Component
    {
        public bool enabled = true;
    }

    public class Coroutine { }

    public class MonoBehaviour : Behaviour
    {
        public Coroutine StartCoroutine(IEnumerator routine) { return new Coroutine(); }
    }

    public class Renderer : Component
    {
        public bool enabled = true;
        public Material sharedMaterial;
        public int sortingLayerID;
        public int sortingOrder;
        public Bounds bounds = new Bounds(Vector3.zero, new Vector3(1f, 1f, 1f));
    }

    public class MeshRenderer : Renderer { }

    public class MeshFilter : Component
    {
        public Mesh sharedMesh;
    }

    public class TextMesh : Component
    {
        public Font font;
        public int fontSize;
        public float characterSize;
        public FontStyle fontStyle;
        public float lineSpacing;
        public bool richText;
        public TextAnchor anchor;
        public TextAlignment alignment;
        public Color color;
        public string text;
    }

    public class GameObject : Object
    {
        public int layer;
        public bool activeInHierarchy = true;
        public Transform transform;
        private readonly List<Component> components = new List<Component>();
        private readonly List<GameObject> children = new List<GameObject>();

        public GameObject() : this(string.Empty) { }
        public GameObject(string name)
        {
            this.name = name;
            this.transform = new Transform();
            this.transform.gameObject = this;
        }

        public T AddComponent<T>() where T : Component, new()
        {
            T comp = new T();
            comp.gameObject = this;
            components.Add(comp);
            return comp;
        }

        public void AddChild(GameObject child)
        {
            children.Add(child);
        }

        public T GetComponent<T>() where T : Component
        {
            for (int i = 0; i < components.Count; i++)
            {
                T c = components[i] as T;
                if (c != null) return c;
            }
            return null;
        }

        public T[] GetComponentsInChildren<T>() where T : Component
        {
            List<T> result = new List<T>();
            CollectComponents(result);
            return result.ToArray();
        }

        private void CollectComponents<T>(List<T> result) where T : Component
        {
            for (int i = 0; i < components.Count; i++)
            {
                T c = components[i] as T;
                if (c != null) result.Add(c);
            }
            for (int i = 0; i < children.Count; i++)
            {
                children[i].CollectComponents(result);
            }
        }
    }

    namespace SceneManagement
    {
        public struct Scene
        {
            public int buildIndex { get { return 0; } }
        }
        public static class SceneManager
        {
            public static Scene GetActiveScene() { return new Scene(); }
        }
    }
}

public class tk2dFontChar
{
    public UnityEngine.Vector3 p0;
    public UnityEngine.Vector3 p1;
}

public class tk2dFontData
{
    public UnityEngine.Vector2 texelSize = new UnityEngine.Vector2(1f, 1f);
    public bool useDictionary;
    public Dictionary<int, tk2dFontChar> charDict;
    public tk2dFontChar[] chars;
    public float lineHeight = 2.4f;
}

public class tk2dTextMesh : UnityEngine.MonoBehaviour
{
    public UnityEngine.Color color;
    public string text;
    public UnityEngine.TextAnchor anchor;
    public UnityEngine.Vector3 scale = new UnityEngine.Vector3(1f, 1f, 1f);
    public int wordWrapWidth;
    public bool formatting;
    public bool inlineStyling;
    public tk2dFontData font;
    public UnityEngine.Bounds GetEstimatedMeshBoundsForString(string s)
    {
        return new UnityEngine.Bounds(UnityEngine.Vector3.zero, new UnityEngine.Vector3(10f, 2f, 0f));
    }
}

public class tk2dUITextInput : UnityEngine.MonoBehaviour { }

namespace Assets.Code.GameLogic.UI
{
    public class BoundsFittingSlicedSprite : UnityEngine.MonoBehaviour
    {
        public UnityEngine.GameObject TargetContainer;
        public UnityEngine.Bounds Bounds { get; private set; }
        public void RecalculateBounds() { }
    }
}
