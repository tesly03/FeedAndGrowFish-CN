#!/usr/bin/env python3
r"""Validate Feed and Grow: Fish Chinese translation dictionaries.

Checks:
- Valid UTF-8 encoding
- XUnity.AutoTranslator-compatible line parsing (\=, \\, \n, \r, \uXXXX, %3D)
- Exactly one unescaped '=' separator per active line (rejects unescaped '=' in key/value)
- No empty decoded key or value
- No duplicate decoded keys across all active official .txt files
- All r: regex patterns compile cleanly and replacement backreferences ($1..$n) are in range
"""

import os
import re
import sys
from typing import Dict, List, Optional, Tuple

BACKREF_RE = re.compile(r"(?<!\$)\$([1-9]\d*)")
OFFICIAL_FILES = ("Achievements.txt", "FishNames.txt", "Interface.txt")


def normalize_newlines(text: str) -> str:
    if "\r" in text:
        text = text.replace("\r\n", "\n").replace("\r", "\n")
    return text


def parse_translation_line(line: str) -> Tuple[Optional[Tuple[str, str]], Optional[str]]:
    """Parse one non-comment dictionary line using XUnity.AutoTranslator TextHelper rules.

    Returns ((key, value), None) on success, or (None, error_message) on failure.
    """
    parts: List[str] = []
    buf: List[str] = []
    escape_next = False
    i = 0
    length = len(line)

    while i < length:
        c = line[i]
        if escape_next:
            if c in ("=", "\\"):
                buf.append(c)
            elif c == "n":
                buf.append("\n")
            elif c == "r":
                buf.append("\r")
            elif c == "u":
                if i + 4 >= length:
                    return None, f"Truncated unicode escape at column {i + 1}: {line!r}"
                hex_part = line[i + 1 : i + 5]
                try:
                    code = int(hex_part, 16)
                except ValueError:
                    return None, f"Invalid unicode escape '\\u{hex_part}' at column {i + 1}"
                buf.append(chr(code))
                i += 4
            else:
                # Preserve unknown escapes (such as regex sequences \d, \., \[, \s).
                buf.append("\\")
                buf.append(c)
            escape_next = False
        elif c == "\\":
            escape_next = True
        elif c == "=":
            if len(parts) >= 1:
                return (
                    None,
                    "Multiple unescaped '=' characters found (escape literal '=' as '\\='): "
                    f"{line!r}",
                )
            parts.append("".join(buf))
            buf = []
        elif c == "%" and i + 2 < length and line[i + 1] == "3" and line[i + 2] == "D":
            buf.append("=")
            i += 2
        elif c == "/" and i + 1 < length and line[i + 1] == "/":
            # XUnity treats unescaped '//' as an inline comment.
            break
        else:
            buf.append(c)
        i += 1

    if escape_next:
        return None, f"Dangling trailing backslash: {line!r}"

    if len(parts) != 1:
        return None, f"Missing unescaped '=' separator: {line!r}"

    parts.append("".join(buf))
    key = normalize_newlines(parts[0])
    val = normalize_newlines(parts[1])
    if not key or not val:
        return None, f"Empty key or value: {line!r}"

    return (key, val), None


def load_dictionary_dir(dict_dir: str) -> Dict[str, object]:
    seen: Dict[str, Tuple[str, int]] = {}
    exact: Dict[str, str] = {}
    regexes: List[Tuple[str, int, re.Pattern, str, str]] = []
    duplicates: List[Tuple[str, str, int, str, int]] = []
    errors: List[Tuple[str, int, str]] = []

    files = sorted(
        f for f in os.listdir(dict_dir) if f.endswith(".txt") and not f.startswith("_")
    )
    if not files:
        errors.append(("", 0, "No dictionary .txt files found."))

    for filename in files:
        filepath = os.path.join(dict_dir, filename)
        try:
            with open(filepath, "r", encoding="utf-8-sig") as f:
                lines = f.readlines()
        except Exception as exc:
            errors.append((filename, 0, f"UTF-8 read error: {exc}"))
            continue

        for lineno, raw in enumerate(lines, 1):
            line = raw.rstrip("\r\n")
            if not line or line.startswith("#") or line.startswith(";") or line.startswith("//"):
                continue

            parsed, err = parse_translation_line(line)
            if err is not None or parsed is None:
                errors.append((filename, lineno, err or "Unknown parse error"))
                continue

            key, val = parsed
            if key in seen:
                prev_file, prev_line = seen[key]
                duplicates.append((key, filename, lineno, prev_file, prev_line))
            else:
                seen[key] = (filename, lineno)

            if key.startswith("r:"):
                pattern_str = key[2:]
                try:
                    compiled = re.compile(pattern_str)
                except re.error as exc:
                    errors.append((filename, lineno, f"Invalid regex {pattern_str!r}: {exc}"))
                    continue

                for m in BACKREF_RE.finditer(val):
                    group_num = int(m.group(1))
                    if group_num > compiled.groups:
                        errors.append(
                            (
                                filename,
                                lineno,
                                f"Replacement references '${group_num}' but regex only has {compiled.groups} capture group(s)",
                            )
                        )
                regexes.append((filename, lineno, compiled, pattern_str, val))
            else:
                exact[key] = val

    return {
        "files": files,
        "seen": seen,
        "exact": exact,
        "regexes": regexes,
        "duplicates": duplicates,
        "errors": errors,
    }


def main(argv: Optional[List[str]] = None) -> int:
    args = argv if argv is not None else sys.argv[1:]
    if args:
        dict_dir = args[0]
    else:
        repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        dict_dir = os.path.join(repo_root, "AutoTranslator", "Translation", "zh-CN", "Text")

    if not os.path.isdir(dict_dir):
        print(f"ERROR: Dictionary directory not found: {dict_dir}", file=sys.stderr)
        return 1

    result = load_dictionary_dir(dict_dir)
    files = result["files"]
    exact = result["exact"]
    regexes = result["regexes"]
    seen = result["seen"]
    duplicates = result["duplicates"]
    errors = result["errors"]

    print(f"Checked files: {', '.join(files)}")
    print(f"Exact entries: {len(exact)}")
    print(f"Regex entries: {len(regexes)}")
    print(f"Total unique:  {len(seen)}")
    print(f"Duplicates:    {len(duplicates)}")
    print(f"Errors:        {len(errors)}")

    for key, fn, ln, pfn, pln in duplicates:
        print(f"  DUPLICATE: {key!r} at {fn}:{ln} (first seen at {pfn}:{pln})", file=sys.stderr)
    for fn, ln, msg in errors:
        print(f"  ERROR: {fn}:{ln}: {msg}", file=sys.stderr)

    return 1 if (duplicates or errors) else 0


if __name__ == "__main__":
    sys.exit(main())
