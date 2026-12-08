#!/usr/bin/env python3
"""Tạo assets/words/<chủ đề>.tsv từ tools/words_src/<chủ đề>.txt.

Nguồn: mỗi dòng  chữ Hán|nghĩa Việt|nghĩa Anh|câu ví dụ|dịch câu ví dụ
Pinyin (có dấu thanh) sinh tự động bằng pypinyin.  Chạy: python3 tools/build_words.py
"""
import json, os, re, sys
from pypinyin import pinyin, Style

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'tools', 'words_src')
OUT = os.path.join(ROOT, 'assets', 'words')
ORDER = ['qa', 'solvent', 'shoes', 'textile', 'production', 'sales', 'office', 'food', 'iso', 'audit',
         'sell_fabric', 'sell_food', 'plastic', 'bags', 'sell_shoes', 'accessory']
HAN = re.compile(r'[㐀-鿿]')


FIX = {}
_fix = os.path.join(ROOT, 'tools', 'pinyin_fix.txt')
if os.path.exists(_fix):
    for _l in open(_fix, encoding='utf-8'):
        if '|' in _l and not _l.startswith('#'):
            _a, _b = _l.strip().split('|', 1)
            FIX[_a] = _b


def py(term):
    if term in FIX:
        return FIX[term]
    syl = [x[0] for x in pinyin(term, style=Style.TONE, heteronym=False, errors=lambda s: [s])]
    if len(syl) == len(term):
        syl = _sandhi(term, syl)
    han = [s for s, ch in zip(syl, term) if HAN.match(ch)]
    if len(term) <= 4 and len(han) == len(term):
        out = syl[0]
        for s in syl[1:]:
            out += ("'" if s[:1] in VOWEL0 else '') + s
        return out
    return ' '.join(syl)


VOWEL0 = set('aāáǎàoōóǒòeēéěè')
T4 = set('àèìòùǜ')
NUM = set('零一二三四五六七八九十百千万第两')


def _tone4(s):
    return any(c in T4 for c in s)


def _sandhi(term, syl):
    """Biến điệu 一/不 theo cách viết pinyin chuẩn (yí/yì, bú)."""
    syl = list(syl)
    for i, ch in enumerate(term):
        if i + 1 >= len(term) or not HAN.match(term[i + 1]):
            continue
        nxt = syl[i + 1]
        if ch == '不' and syl[i] in ('bù', 'bú'):
            syl[i] = 'bú' if _tone4(nxt) else 'bù'
        elif ch == '一' and syl[i] in ('yī', 'yí', 'yì'):
            if (i > 0 and term[i - 1] in NUM) or term[i + 1] in NUM or term[i + 1] in '月号日楼':
                continue
            syl[i] = 'yí' if _tone4(nxt) else 'yì'
    return syl


def main():
    os.makedirs(OUT, exist_ok=True)
    seen, index, problems = {}, {}, []
    files = [f[:-4] for f in os.listdir(SRC) if f.endswith('.txt')]
    for tid in [t for t in ORDER if t in files] + sorted(set(files) - set(ORDER)):
        rows = []
        for n, line in enumerate(open(os.path.join(SRC, tid + '.txt'), encoding='utf-8'), 1):
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            p = [x.strip() for x in line.split('|')]
            if len(p) != 5 or not all(p):
                problems.append(f'{tid}:{n} thiếu cột: {line}')
                continue
            term = p[0]
            if term in seen:
                problems.append(f'{tid}:{n} trùng "{term}" (đã có ở {seen[term]})')
                continue
            seen[term] = tid
            if len(rows) >= 500:
                problems.append(f'{tid}:{n} quá 500 từ, bỏ "{term}"')
                continue
            rows.append([term, py(term), p[1], p[2], p[3], p[4]])
        with open(os.path.join(OUT, tid + '.tsv'), 'w', encoding='utf-8') as f:
            for r in rows:
                f.write('\t'.join(r) + '\n')
        index[tid] = len(rows)
    with open(os.path.join(OUT, 'index.json'), 'w', encoding='utf-8') as f:
        json.dump(index, f, ensure_ascii=False)
    for k, v in index.items():
        print(f'{k:12s} {v:4d} từ')
    print(f'Tổng {sum(index.values())} từ')
    for p in problems:
        print('!!', p)
    return 1 if problems and '--strict' in sys.argv else 0


if __name__ == '__main__':
    sys.exit(main())
