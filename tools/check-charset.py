#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""UTF-8 ファイル内で Shift_JIS に変換できない文字を報告する"""
import os
import sys
import collections

roots = sys.argv[1:] or ['.']
exts = ('.md', '.html', '.txt')
bad = collections.defaultdict(list)
files = 0

for root in roots:
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in ('.git', '__pycache__', 'bin')]
        for fn in filenames:
            if not fn.endswith(exts):
                continue
            p = os.path.join(dirpath, fn)
            try:
                text = open(p, encoding='utf-8').read()
            except Exception as e:
                print('READ ERR %s: %s' % (p, e))
                continue
            files += 1
            for lineno, line in enumerate(text.split('\n'), 1):
                for ch in line:
                    try:
                        ch.encode('shift_jis')
                    except UnicodeEncodeError:
                        bad[ch].append((p, lineno))

print('走査ファイル数: %d' % files)
total = sum(len(v) for v in bad.values())
print('Shift_JIS 非対応文字の延べ出現: %d / 種類: %d' % (total, len(bad)))
print()
for ch, occ in sorted(bad.items(), key=lambda kv: -len(kv[1])):
    hexs = 'U+%04X' % ord(ch)
    paths = sorted(set(p for p, _ in occ))
    print('  %s %s  出現 %d  ファイル %d  例: %s:%d' % (
        ch, hexs, len(occ), len(paths), paths[0], occ[0][1]))
