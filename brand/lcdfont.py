"""The radio display's dot-matrix font (own 5x7 design) as a TrueType file for WoW.

python3 lcdfont.py  ->  addon/Azeradioth/Media/Radio/lcd.ttf

One em is 8 dots: glyph rows 0..6 sit on the baseline, one dot above them stays free.
Lowercase letters use the capitals (like a real car radio). Accented capitals squeeze the letter
into six rows with the accent on top.
"""
import pathlib, unicodedata
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from font5x7 import G as BASE

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOT, ADV, DOTSIZE = 100, 600, 82

G = dict(BASE)
G.update({
    '!': ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    '?': ["01110", "10001", "00001", "00010", "00100", "00000", "00100"],
    ',': ["00000", "00000", "00000", "00000", "01100", "00100", "01000"],
    ';': ["00000", "01100", "01100", "00000", "01100", "00100", "01000"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    '"': ["01010", "01010", "10100", "00000", "00000", "00000", "00000"],
    '(': ["00010", "00100", "01000", "01000", "01000", "00100", "00010"],
    ')': ["01000", "00100", "00010", "00010", "00010", "00100", "01000"],
    '[': ["01110", "01000", "01000", "01000", "01000", "01000", "01110"],
    ']': ["01110", "00010", "00010", "00010", "00010", "00010", "01110"],
    '{': ["00110", "00100", "00100", "01000", "00100", "00100", "00110"],
    '}': ["01100", "00100", "00100", "00010", "00100", "00100", "01100"],
    '&': ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    '+': ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    '=': ["00000", "00000", "11111", "00000", "11111", "00000", "00000"],
    '*': ["00000", "10101", "01110", "11111", "01110", "10101", "00000"],
    '#': ["01010", "01010", "11111", "01010", "11111", "01010", "01010"],
    '@': ["01110", "10001", "10111", "10101", "10111", "10000", "01110"],
    '$': ["00100", "01111", "10100", "01110", "00101", "11110", "00100"],
    '_': ["00000", "00000", "00000", "00000", "00000", "00000", "11111"],
    '<': ["00010", "00100", "01000", "10000", "01000", "00100", "00010"],
    '>': ["01000", "00100", "00010", "00001", "00010", "00100", "01000"],
    '\\': ["10000", "01000", "01000", "00100", "00010", "00010", "00001"],
    '|': ["00100", "00100", "00100", "00100", "00100", "00100", "00100"],
    '^': ["00100", "01010", "10001", "00000", "00000", "00000", "00000"],
    '~': ["00000", "00000", "01000", "10101", "00010", "00000", "00000"],
    '`': ["01000", "00100", "00010", "00000", "00000", "00000", "00000"],
    'ß': ["01110", "10001", "10010", "10110", "10001", "10001", "10110"],
    'Ø': ["01110", "10011", "10011", "10101", "11001", "11001", "01110"],
    'Æ': ["01111", "10100", "10100", "11110", "10100", "10100", "10111"],
    '°': ["01100", "10010", "10010", "01100", "00000", "00000", "00000"],
    '♪': ["00110", "00101", "00100", "00100", "01100", "11100", "01000"],
    '▶': ["10000", "11000", "11100", "11110", "11100", "11000", "10000"],
    '■': ["00000", "11111", "11111", "11111", "11111", "11111", "00000"],
    '…': ["00000", "00000", "00000", "00000", "00000", "00000", "10101"],
    '–': ["00000", "00000", "00000", "01110", "00000", "00000", "00000"],
    '·': ["00000", "00000", "00000", "00100", "00000", "00000", "00000"],
})
G['—'] = G['-']

ACCENTS = {  # combining mark -> top row
    '̈': "01010", '́': "00010", '̀': "01000", '̂': "00100",
    '̃': "01110", '̊': "00100", '̧': None, '̌': "00100",
}

def squeeze(rows):
    """7 rows -> 6 (drop the middle row of the top half, which letters can best lose)."""
    return rows[:2] + rows[3:]

def glyph_rows(ch):
    if ch in G:
        return G[ch]
    up = ch.upper()
    if len(up) == 1 and up in G:
        return G[up]
    d = unicodedata.normalize('NFD', up)
    if len(d) == 2 and d[0] in G and d[1] in ACCENTS:
        top = ACCENTS[d[1]]
        if top is None:                         # cedilla: keep the letter, add a dot below
            return G[d[0]]
        return [top] + squeeze(G[d[0]])
    return None

def draw(rows):
    pen = TTGlyphPen(None)
    for r, row in enumerate(rows):
        for col, b in enumerate(row):
            if b != '1':
                continue
            x0, y0 = col * DOT + (DOT - DOTSIZE) // 2, (6 - r) * DOT + (DOT - DOTSIZE) // 2
            pen.moveTo((x0, y0)); pen.lineTo((x0, y0 + DOTSIZE))
            pen.lineTo((x0 + DOTSIZE, y0 + DOTSIZE)); pen.lineTo((x0 + DOTSIZE, y0)); pen.closePath()
    return pen.glyph()

def main():
    chars = list(dict.fromkeys([chr(c) for c in range(32, 127)] + [chr(c) for c in range(0xA0, 0x180)] + list("♪▶■…–—·")))
    order, glyphs, cmap, adv = [".notdef"], {}, {}, {}
    glyphs[".notdef"] = draw(G['?']); adv[".notdef"] = (ADV, 0)
    for ch in chars:
        rows = glyph_rows(ch)
        if rows is None:
            continue
        name = f"u{ord(ch):04X}"
        order.append(name)
        glyphs[name] = draw(rows)
        adv[name] = (ADV, 0)
        cmap[ord(ch)] = name
    fb = FontBuilder(800, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(adv)
    fb.setupHorizontalHeader(ascent=800, descent=0)
    fb.setupNameTable({"familyName": "Azeradioth LCD", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=800, sTypoDescender=0, sTypoLineGap=0, usWinAscent=800, usWinDescent=0)
    fb.setupPost()
    out = ROOT / "addon/Azeradioth/Media/Radio/lcd.ttf"
    out.parent.mkdir(parents=True, exist_ok=True)
    fb.save(str(out))
    print(out, len(cmap), "characters")

if __name__ == "__main__":
    main()
