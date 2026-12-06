#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Shift_JIS 非対応文字を Shift_JIS 内の文字に置換する"""
import io
import os
import sys

MAP = {
    '\u2014': '\u2015',   # — EM DASH        -> ― HORIZONTAL BAR
    '\u2705': '\u25cb',   # ✅ WHITE HEAVY CHECK -> ○ WHITE CIRCLE
    '\u274c': '\u00d7',   # ❌ CROSS MARK     -> × MULTIPLICATION SIGN
    '\u2194': '\u21d4',   # ↔                 -> ⇔
    '\u5904': '\u51e6',   # 处 (簡体)          -> 処
    '\u5f00': '\u958b',   # 开 (簡体)          -> 開
}

roots = sys.argv[1:] or ['.']
exts = ('.md', '.html', '.txt')
changed = 0

for root in roots:
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in ('.git', '__pycache__', 'bin')]
        for fn in filenames:
            if not fn.endswith(exts):
                continue
            p = os.path.join(dirpath, fn)
            text = io.open(p, encoding='utf-8', newline='').read()
            orig = text
            n = 0
            for bad, good in MAP.items():
                c = text.count(bad)
                if c:
                    text = text.replace(bad, good)
                    n += c
            if text != orig:
                io.open(p, 'w', encoding='utf-8', newline='').write(text)
                print('  fixed %-45s %d chars' % (os.path.relpath(p, root), n))
                changed += 1

print('更新ファイル数: %d' % changed)
