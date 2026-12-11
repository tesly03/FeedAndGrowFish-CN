#!/usr/bin/env python3
"""Validate Feed and Grow: Fish Chinese translation dictionaries.

Checks:
- Valid UTF-8 encoding
- No malformed lines (missing '=' or empty key/value)
- No duplicate keys across all active .txt files
- All r: regex patterns compile cleanly
"""

import os
import re
import sys


def main() -> int:
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    dict_dir = os.path.join(repo_root, "AutoTranslator", "Translation", "zh-CN", "Text")

    if not os.path.isdir(dict_dir):
        print(f"ERROR: Dictionary directory not found: {dict_dir}", file=sys.stderr)
        return 1

    seen = {}
    duplicates = []
    errors = []
    exact_count = 0
    regex_count = 0

    files = sorted(f for f in os.listdir(dict_dir) if f.endswith(".txt") and not f.startswith("_"))
    if not files:
        print("ERROR: No dictionary .txt files found.", file=sys.stderr)
        return 1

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
            if not line or line.startswith("#") or line.startswith(";"):
                continue
            if "=" not in line:
                errors.append((filename, lineno, f"Missing '=' separator: {line!r}"))
                continue
            key, val = line.split("=", 1)
            if not key or not val:
                errors.append((filename, lineno, f"Empty key or value: {line!r}"))
                continue
            if key in seen:
                prev_file, prev_line = seen[key]
                duplicates.append((key, filename, lineno, prev_file, prev_line))
            else:
                seen[key] = (filename, lineno)

            if key.startswith("r:"):
                regex_count += 1
                pattern = key[2:].replace("\\n", "\n")
                try:
                    re.compile(pattern)
                except re.error as exc:
                    errors.append((filename, lineno, f"Invalid regex {pattern!r}: {exc}"))
            else:
                exact_count += 1

    print(f"Checked files: {', '.join(files)}")
    print(f"Exact entries: {exact_count}")
    print(f"Regex entries: {regex_count}")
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
