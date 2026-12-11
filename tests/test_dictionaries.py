#!/usr/bin/env python3
"""Automated regression tests for dictionary parsing, escaping, and regex rules."""

import os
import re
import sys
import unittest

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(REPO_ROOT, "scripts"))

import validate_dictionaries as vd  # noqa: E402


def apply_regex_list(text: str, regexes, reverse: bool = False) -> str:
    items = list(reversed(regexes)) if reverse else list(regexes)
    for _fn, _ln, compiled, _raw, replacement in items:
        if compiled.search(text):
            py_repl = re.sub(r"\$(\d+)", r"\\g<\1>", replacement)
            return compiled.sub(py_repl, text)
    return text


class DictionaryParserTests(unittest.TestCase):
    def test_escaped_equals_and_specials(self):
        parsed, err = vd.parse_translation_line(r"A \= B=甲 \= 乙")
        self.assertIsNone(err)
        self.assertEqual(parsed, ("A = B", "甲 = 乙"))

        parsed, err = vd.parse_translation_line(r"Line1\nLine2=第一行\n第二行")
        self.assertIsNone(err)
        self.assertEqual(parsed, ("Line1\nLine2", "第一行\n第二行"))

        parsed, err = vd.parse_translation_line(r"X \u003d Y=X \u003d Y")
        self.assertIsNone(err)
        self.assertEqual(parsed, ("X = Y", "X = Y"))

        parsed, err = vd.parse_translation_line("X %3D Y=X %3D Y")
        self.assertIsNone(err)
        self.assertEqual(parsed, ("X = Y", "X = Y"))

        parsed, err = vd.parse_translation_line(r"Backslash \\ here=反斜杠 \\ 在此")
        self.assertIsNone(err)
        self.assertEqual(parsed, ("Backslash \\ here", "反斜杠 \\ 在此"))

        parsed, err = vd.parse_translation_line(r"Hello=你好 // inline comment")
        self.assertIsNone(err)
        self.assertEqual(parsed, ("Hello", "你好 "))

    def test_preserves_regex_escapes(self):
        parsed, err = vd.parse_translation_line(r"r:^Level: (\d+) / (\d+)$=等级：$1 / $2")
        self.assertIsNone(err)
        self.assertEqual(parsed, (r"r:^Level: (\d+) / (\d+)$", "等级：$1 / $2"))

    def test_rejects_malformed_lines(self):
        # Multiple unescaped '=' (the exact v1.0.0 bug!)
        parsed, err = vd.parse_translation_line("SteamAPI.Init() == FALSE=失败 == FALSE")
        self.assertIsNone(parsed)
        self.assertIn("Multiple unescaped '='", err)

        parsed, err = vd.parse_translation_line("NoSeparatorHere")
        self.assertIsNone(parsed)
        self.assertIn("Missing unescaped '='", err)

        parsed, err = vd.parse_translation_line("=EmptyKey")
        self.assertIsNone(parsed)
        self.assertIn("Empty key or value", err)

        parsed, err = vd.parse_translation_line("EmptyVal=")
        self.assertIsNone(parsed)
        self.assertIn("Empty key or value", err)

        parsed, err = vd.parse_translation_line("TrailingBackslash=abc\\")
        self.assertIsNone(parsed)
        self.assertIn("Dangling trailing backslash", err)

        parsed, err = vd.parse_translation_line(r"BadUnicode=\u12G4")
        self.assertIsNone(parsed)
        self.assertIn("Invalid unicode escape", err)


class RepositoryDictionaryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.dict_dir = os.path.join(REPO_ROOT, "AutoTranslator", "Translation", "zh-CN", "Text")
        cls.loaded = vd.load_dictionary_dir(cls.dict_dir)

    def test_zero_errors_and_zero_duplicates(self):
        self.assertEqual(self.loaded["errors"], [])
        self.assertEqual(self.loaded["duplicates"], [])
        self.assertGreaterEqual(len(self.loaded["seen"]), 750)

    def test_v1_broken_equals_entries_now_match_exact(self):
        exact = self.loaded["exact"]

        steam_err = "You need to have the Steam Client running and be logged on. \n\n SteamAPI.Init() == FALSE"
        self.assertIn(steam_err, exact)
        self.assertEqual(
            exact[steam_err],
            "请确保 Steam 客户端正在运行并已登录。\n\nSteamAPI.Init() == FALSE",
        )

        lod_tip = (
            "A technique increasing performance by decreasing the workload.\n"
            "( low = better performance, but movement may appear more shaky in distnace )\n"
            "( high = worse performence, but smoother movement )"
        )
        self.assertIn(lod_tip, exact)
        self.assertEqual(
            exact[lod_tip],
            "通过降低远景计算量来提升性能的技术。\n"
            "（低 = 性能更好，但远处移动可能略显抖动）\n"
            "（高 = 性能消耗更大，但移动更流畅）",
        )

    def test_respawn_regex_order_independent_and_no_mixed_language(self):
        regexes = self.loaded["regexes"]
        cases = [
            (
                "Respawn available in 3 seconds...\nPress [Esc] to open menu.",
                "距离可重生还有 3 秒……\n按 [Esc] 打开菜单。",
            ),
            (
                "Respawn available in 1 second...\nPress [Esc] to open menu.",
                "距离可重生还有 1 秒……\n按 [Esc] 打开菜单。",
            ),
            ("Respawn available in 3 seconds...", "距离可重生还有 3 秒……"),
            ("Respawn available in 1 second...", "距离可重生还有 1 秒……"),
            ("Respawn available in 5", "距离可重生还有 5"),
            ("3 seconds...", "3 秒……"),
            ("1 second...", "1 秒……"),
            ("early access - v. 0.14.3/3", "抢先体验 - v. 0.14.3/3"),
            ("Level: 4 / 10", "等级：4 / 10"),
            ("Coins gathered: 12", "已收集金币：12"),
            ("5 players online", "当前在线：5 人"),
            (
                "Server host has changed the rules.\nEcosystem will be reset in 15 seconds.",
                "房主已更改规则。\n生态系统将在 15 秒后重置。",
            ),
        ]
        for src, expected in cases:
            # Must match identically in BOTH forward order (FeedGrowChineseRuntime)
            # and reverse order (XUnity.AutoTranslator).
            fwd = apply_regex_list(src, regexes, reverse=False)
            rev = apply_regex_list(src, regexes, reverse=True)
            self.assertEqual(fwd, expected, f"Forward regex mismatch for {src!r}")
            self.assertEqual(rev, expected, f"Reverse regex mismatch for {src!r}")

    def test_validator_cli_exits_zero(self):
        rc = vd.main([self.dict_dir])
        self.assertEqual(rc, 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
