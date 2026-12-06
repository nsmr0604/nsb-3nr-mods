#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ドキュメント文字規約チェッカー / 一括修正 (UTF-8 + Shift_JIS 内の文字のみ)

使い方:
    python3 charset.py check <dir> [...]     # 非対応文字を一覧
    python3 charset.py fix   <dir> [...]     # 既知の置換表で修正
    python3 charset.py report <dir> [...]    # 文脈つき詳細レポート

規約:
    - ファイルは UTF-8
    - 使用してよい文字は Shift_JIS (JIS X 0208) に収まるものだけ
    - 絵文字・丸数字・各種ダッシュ・異体字・簡体字・ハングルは禁止
"""
import io
import os
import sys
import collections
import unicodedata

EXTS = ('.md', '.html', '.txt')
SKIP_DIRS = {'.git', '__pycache__', 'node_modules', 'bin', 'target', 'dist',
             'build', 'vendor', '.agent-work', '.venv', 'venv'}

# 第三者クローン・上流ソース・生成物を除外するための追加パターン
# 環境変数 CHARSET_SKIP にカンマ区切りで部分パスを指定する
#   例: CHARSET_SKIP=nsb-3xx,microfeed-fork
SKIP_PARTS = [p for p in os.environ.get('CHARSET_SKIP', '').split(',') if p]
# CHARSET_STRICT=1 で、削除でしか対応できない文字があった場合に中止する
STRICT = os.environ.get('CHARSET_STRICT') == '1'

# 置換表（上が先に適用される。複合語を先に置く）
PAIRS = [
    # --- 複合語（文脈依存） ---
    ('尝试', '試行'),
    ('复制', '複製'),
    ('적용', '適用'),
    ('드라이브', 'ドライブ'),
    ('简体中文', '簡体中文'),
    ('蓝天小禽兽', '藍天小禽獣'),
    # --- 絵文字つきラベル（語を残す） ---
    ('⚠️', '※'),
    ('⚠', '※'),
    ('🔒 変更不可', '変更不可'),
    ('🔒', ''),
    ('「🔗 ', '「'),
    ('🔗 ', ''),
    ('🔗', ''),
    ('🏆 ', ''),
    ('😅 ', ''),
    ('🎁 ', ''),
    ('🐾 ', ''),
    ('📎 ', ''),
    ('🖥️ ', ''),
    ('🖥️', ''),
    ('📱 ', ''),
    ('(🔲 / ☰)', '(≡)'),
    ('🖼', ''),
    ('🔥', ''),
    ('📊', ''),
    ('👁', ''),
    ('🔲', ''),
    ('☰', '≡'),
    ('\ufffdn', '○n'),
    # --- 記号 ---
    ('—', '―'),      # EM DASH -> HORIZONTAL BAR
    ('–', '―'),      # EN DASH -> HORIZONTAL BAR
    ('～', '〜'),     # FULLWIDTH TILDE -> WAVE DASH
    ('①', '(1)'),
    ('②', '(2)'),
    ('③', '(3)'),
    ('④', '(4)'),
    ('⑤', '(5)'),
    ('⑥', '(6)'),
    ('✅', '○'),
    ('✔', '○'),
    ('✓', '○'),
    ('❌', '×'),
    ('⛔', '×'),
    ('↗', '→'),
    ('↔', '⇔'),
    ('·', '・'),      # MIDDLE DOT -> KATAKANA MIDDLE DOT
    ('≤', '<='),
    ('≥', '>='),
    ('≈', '≒'),
    ('♥', '★'),
    # --- 図形・記号 (JIS X 0208 にある類似記号へ) ---
    ('█', '■'),
    ('░', '□'),
    ('▦', '■'),
    ('▶', '>'),
    ('►', '>'),
    ('▸', '>'),
    ('▾', '▼'),
    ('◀', '<'),
    ('▴', '▲'),
    ('✕', '×'),
    ('✎', '[編集]'),
    ('⚙', '[設定]'),
    ('⌫', '[BS]'),
    ('⌂', '[HOME]'),
    ('⌕', '[検索]'),
    ('☑', '[x]'),
    ('↳', '└'),
    ('␟', '|'),
    ('ʌ', '^'),
    ('⟦', '[['),
    ('⟧', ']]'),
    ('〝', '"'),
    ('〟', '"'),
    ('«', '<<'),
    ('»', '>>'),
    ('‹', '<'),
    ('›', '>'),
    ('©', '(c)'),
    ('®', '(R)'),
    ('½', '1/2'),
    ('¥', '￥'),      # U+00A5 -> U+FFE5 (JIS X 0208)
    # --- ラテン文字（発音記号なしへ） ---
    ('€', 'EUR'),
    ('ñ', 'n'),
    ('ç', 'c'),
    # --- 簡体字 / 異体字 -> 日本語 ---
    ('增', '増'),
    ('查', '査'),
    ('每', '毎'),
    ('蓝', '藍'),
    ('兽', '獣'),
    ('层', '層'),
    ('损', '損'),
    ('简', '簡'),
    ('进', '進'),
    ('请', '請'),
    ('处', '処'),
    ('间', '間'),
    ('换', '換'),
    ('开', '開'),
    ('复', '復'),
    # --- 不可視 / 破損 ---
    ('\ufe0f', ''),
    ('\ufffd', ''),
]

PAIR_MAP = dict(PAIRS)

# --- クラス単位の自動変換 (置換表で拾えなかった文字) -------------------------
# 丸数字 U+2460..U+2473 -> (1)..(20)
CIRCLED = {cp: '(%d)' % (cp - 0x2460 + 1) for cp in range(0x2460, 0x2474)}
# ローマ数字 U+2160..U+216F / U+2170..U+217F
ROMAN = {}
for _i, _s in enumerate(['I', 'II', 'III', 'IV', 'V', 'VI',
                          'VII', 'VIII', 'IX', 'X', 'XI', 'XII']):
    ROMAN[0x2160 + _i] = _s
    ROMAN[0x2170 + _i] = _s.lower()
ROMAN[0x216C] = 'L'
ROMAN[0x216D] = 'C'
ROMAN[0x216E] = 'D'
ROMAN[0x216F] = 'M'

# 無条件に削除してよい範囲 (絵文字 / 異体字セレクタ / 私用領域 / 制御記号)
DELETE_RANGES = [
    (0x1F000, 0x1FAFF),   # 絵文字
    (0x200B, 0x200F),     # ZWSP, ZWNJ, ZWJ, LRM, RLM
    (0xFE00, 0xFE0F),     # 異体字セレクタ
    (0xE000, 0xF8FF),     # 私用領域 (アイコンフォント)
    (0x2600, 0x27BF),     # その他の記号 / 装飾記号
    (0x2B00, 0x2BFF),     # 矢印・図形 (拡張)
    (0xFFF0, 0xFFFF),     # 特殊文字
]


def auto_replace(ch):
    """置換表で扱えない文字をクラス単位で変換する。None なら未解決。"""
    cp = ord(ch)
    if cp == 0xFEFF or cp == 0x00A0:
        return ''
    if cp in CIRCLED:
        return CIRCLED[cp]
    if cp in ROMAN:
        return ROMAN[cp]
    # ラテン文字のダイアクリティカルマークを落とす (Andres など)
    if 0x00C0 <= cp <= 0x024F:
        folded = ''.join(c for c in unicodedata.normalize('NFKD', ch) if ord(c) < 128)
        if folded:
            return folded
    for lo, hi in DELETE_RANGES:
        if lo <= cp <= hi:
            return ''
    return None



def walk(roots):
    for root in roots:
        if os.path.isfile(root):
            yield root
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames
                           if d not in SKIP_DIRS and not os.path.islink(os.path.join(dirpath, d))]
            if any(part in dirpath.replace('\\', '/') for part in SKIP_PARTS):
                continue
            for fn in sorted(filenames):
                if fn.endswith(EXTS):
                    p = os.path.join(dirpath, fn)
                    if any(part in p.replace('\\', '/') for part in SKIP_PARTS):
                        continue
                    yield p


def bad_chars(text):
    out = collections.OrderedDict()
    for lineno, line in enumerate(text.split('\n'), 1):
        for ch in line:
            try:
                ch.encode('shift_jis')
            except UnicodeEncodeError:
                out.setdefault(ch, []).append((lineno, line.strip()))
    return out


def load(path):
    return io.open(path, encoding='utf-8', errors='strict', newline='').read()


def save(path, text):
    io.open(path, 'w', encoding='utf-8', newline='').write(text)


def do_check(roots):
    total_files = 0
    total_occ = 0
    kinds = collections.Counter()
    for path in walk(roots):
        try:
            text = load(path)
        except Exception as e:
            print('READ ERROR %s: %s' % (path, e))
            continue
        total_files += 1
        bad = bad_chars(text)
        if not bad:
            continue
        for ch, occ in bad.items():
            kinds[ch] += len(occ)
            total_occ += len(occ)
        print('%s' % path)
        for ch, occ in sorted(bad.items(), key=lambda kv: -len(kv[1])):
            print('   U+%04X x%d  %s' % (ord(ch), len(occ), occ[0][1][:70] if occ[0][1] else ''))
    print()
    print('走査 %d ファイル / 非対応 %d 箇所 / %d 種類' % (total_files, total_occ, len(kinds)))
    for ch, n in kinds.most_common():
        try:
            name = unicodedata.name(ch)
        except ValueError:
            name = '(no name)'
        print('   U+%04X %-34s x%d' % (ord(ch), name, n))
    return 0 if total_occ == 0 else 1


def do_fix(roots):
    changed = 0
    replaced = 0
    unresolved = collections.Counter()
    deleted = collections.Counter()
    for path in walk(roots):
        try:
            text = load(path)
        except Exception as e:
            print('READ ERROR %s: %s' % (path, e))
            continue
        orig = text
        for bad, good in PAIRS:
            n = text.count(bad)
            if n:
                text = text.replace(bad, good)
                replaced += n
        # 置換表で残った文字をクラス単位で処理
        out = []
        for ch in text:
            try:
                ch.encode('shift_jis')
                out.append(ch)
                continue
            except UnicodeEncodeError:
                pass
            rep = auto_replace(ch)
            if rep is None:
                unresolved[(ch, path)] += 1
                # 既定では削除 (--strict で中止)
                if STRICT:
                    out.append(ch)
                else:
                    deleted[(ch, path)] += 1
                continue
            out.append(rep)
            replaced += 1
        text = ''.join(out)
        if text != orig:
            save(path, text)
            changed += 1
            print('  fixed %s' % path)
    print()
    print('修正 %d ファイル / 置換 %d 箇所' % (changed, replaced))
    if deleted:
        print('削除した文字 %d 種類 (アイコン等):' % len(set(k[0] for k in deleted)))
        for (ch, path), n in deleted.most_common(10):
            print('  U+%04X x%d  %s' % (ord(ch), n, path))
    if unresolved:
        print('未解決 %d 種類 (--strict 時のみ残る)' % len(set(k[0] for k in unresolved)))
        return 1
    return 0


def do_report(roots):
    for path in walk(roots):
        try:
            text = load(path)
        except Exception:
            continue
        bad = bad_chars(text)
        if not bad:
            continue
        print('=== %s ===' % path)
        for ch, occ in sorted(bad.items(), key=lambda kv: -len(kv[1])):
            try:
                name = unicodedata.name(ch)
            except ValueError:
                name = '(no name)'
            print('  U+%04X x%d %s' % (ord(ch), len(occ), name))
            for lineno, line in occ[:2]:
                print('    %d: %s' % (lineno, line[:120]))
        print()
    return 0


def main(argv):
    if len(argv) < 3:
        print(__doc__)
        return 2
    cmd, roots = argv[1], argv[2:]
    if cmd == 'check':
        return do_check(roots)
    if cmd == 'fix':
        return do_fix(roots)
    if cmd == 'report':
        return do_report(roots)
    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv))
