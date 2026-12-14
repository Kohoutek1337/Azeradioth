"""Textures and layout for the in-game Car Radio skin.

Writes addon/Azeradioth/Media/Radio/*.tga and addon/Azeradioth/RadioData.lua (layout + display
animations). Run from the brand folder:  python3 radio_assets.py

Layers (so the body color can change in the game and the controls can light up):
  body_<v>.tga   the housing silhouette in grey, tinted in the game (v = n: no presets, p: presets)
  face_<v>.tga   everything else that never changes: rim, display glass with unlit dots, labels,
                 knob, buttons and preset pills
  btn_lit / btn_hi / preset_lit / led / dot / bar   small overlays
"""
import math, pathlib
import cairocffi as cairo
import numpy as np
from PIL import Image
import radio
from radio import rrect, hexc, label, metal_disc, icon, DW, DH, PITCH, COL
from radio_compact import silhouette, small_button, BODIES

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "addon/Azeradioth/Media/Radio"
RS = 0.69            # texture pixels per design pixel
LW, LH = DW * PITCH, DH * PITCH

TEXCOORD = {}

def save(surf, name, half=False):
    w, h = surf.get_width(), surf.get_height()
    a = np.frombuffer(surf.get_data(), np.uint8).reshape(h, surf.get_stride() // 4, 4)[:, :w].astype(np.float32)
    alpha = a[..., 3:4]
    rgb = np.where(alpha > 0, a[..., :3] * 255.0 / np.maximum(alpha, 1), 0)
    out = np.concatenate([rgb[..., 2:3], rgb[..., 1:2], rgb[..., 0:1], alpha], axis=2).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    if half:   # smooth layers: half the pixels are plenty
        im = im.resize(((w + 1) // 2, (h + 1) // 2), Image.LANCZOS)
    # power-of-two canvas (safe on every engine); the game crops with texture coordinates
    pw, ph = 1 << (im.width - 1).bit_length(), 1 << (im.height - 1).bit_length()
    canvas = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    canvas.paste(im, (0, 0))
    canvas.save(OUT / f"{name}.tga")
    TEXCOORD[name] = (im.width / pw, im.height / ph)
    return w, h

def geometry(presets):
    kr, pad, side = 70, 14, 64
    preset_h = 26 if presets else 0
    x_disp = 2 * kr + 46
    W = x_disp + LW + 22 + side + 16
    H = LH + 2 * pad + preset_h + 40
    g = dict(W=W, H=H, kr=kr, kx=kr + 18, ky=H / 2, ox=x_disp, oy=pad + 28, side=side)
    g['bx0'], g['by0'], g['bx1'], g['by1'] = g['kx'], 10, W - 4, H - 4
    bh, gap = 30, 12
    top = g['oy'] + LH / 2 - (3 * bh + 2 * gap) / 2
    bx = g['ox'] + LW + 22
    g['buttons'] = [(bx, top + i * (bh + gap), side, bh) for i in range(3)]
    g['presets'] = []
    if presets:
        n, pg = 6, 10
        w = (LW - (n - 1) * pg) / n
        y = g['oy'] + LH + 18
        g['presets'] = [(g['ox'] + i * (w + pg), y + 2, w, 9) for i in range(n)]
    return g

def surface(W, H):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(math.ceil(W * RS)), int(math.ceil(H * RS)))
    c = cairo.Context(s); c.scale(RS, RS)
    return s, c

def sil(c, g, inset=0):
    silhouette(c, g['kx'], g['ky'], g['kr'] + 12, g['bx0'], g['by0'], g['bx1'], g['by1'], 34, inset)

PRESET_NAMES = ["PVP", "QUEST", "DUNGEON", "RAID", "CITY", "INN"]

def body(g):
    s, c = surface(g['W'], g['H'])
    sil(c, g, 2)
    gr = cairo.LinearGradient(0, 0, 0, g['H'])
    for p, v in ((0, 1.0), (0.45, 0.66), (1, 0.36)):
        gr.add_color_stop_rgba(p, v, v, v, 1)
    c.set_source(gr); c.fill()
    return s

def face(g):
    s, c = surface(g['W'], g['H'])
    W, H = g['W'], g['H']
    # rim
    sil(c, g)
    gr = cairo.LinearGradient(0, 0, 0, H)
    gr.add_color_stop_rgba(0, *hexc('aab4c4')); gr.add_color_stop_rgba(1, *hexc('3b4458'))
    c.set_source(gr); c.fill()
    c.set_operator(cairo.OPERATOR_CLEAR); sil(c, g, 2); c.fill(); c.set_operator(cairo.OPERATOR_OVER)
    # sheen
    c.save(); sil(c, g, 2); c.clip()
    gr = cairo.LinearGradient(0, 0, 0, H * 0.5)
    gr.add_color_stop_rgba(0, 1, 1, 1, 0.09); gr.add_color_stop_rgba(1, 1, 1, 1, 0.0)
    c.set_source(gr); c.paint(); c.restore()
    # display
    ox, oy = g['ox'], g['oy']
    rrect(c, ox - 10, oy - 10, LW + 20, LH + 20, 10); c.set_source_rgba(*hexc('03060c')); c.fill()
    lv = {(x, 41): 1 for x in range(63, DW)}
    radio.draw_lcd(c, ox, oy, lv)
    label(c, "A Z E R A D I O T H", ox - 2, 24, 11, 'c7d2e2', 'left', bold=True)
    label(c, "DOT-MATRIX  ·  RDS", ox + LW - 2 - 118, 20, 9, '7f8fa8', 'left')
    # knob: halo, dark track for the LEDs, metal
    kx, ky, kr = g['kx'], g['ky'], g['kr']
    for i in range(10, 0, -1):
        c.arc(kx, ky, kr + 3 + i * 1.3, 0, 2 * math.pi); c.set_source_rgba(*hexc('2f8dff', 0.02)); c.fill()
    c.arc(kx, ky, kr + 4, 0, 2 * math.pi); c.set_source_rgba(*hexc('0c1a30')); c.set_line_width(7); c.stroke()
    c.arc(kx, ky, kr + 1, 0, 2 * math.pi); c.set_source_rgba(*hexc('070a12')); c.fill()
    metal_disc(c, kx, ky, kr - 2)
    # buttons
    for (x, y, w, h), kind in zip(g['buttons'], ('prev', 'playpause', 'next')):
        small_button(c, x, y, w, h, kind)
    # presets
    for i, (x, y, w, h) in enumerate(g['presets']):
        label(c, f"{i + 1} {PRESET_NAMES[i]}", x + w / 2, y - 4, 8, '8fa0ba', bold=True)
        rrect(c, x, y, w, h, 4.5)
        gr = cairo.LinearGradient(0, y, 0, y + h)
        gr.add_color_stop_rgba(0, *hexc('8a9bb3')); gr.add_color_stop_rgba(1, *hexc('56657c'))
        c.set_source(gr); c.fill()
    return s

GLOW = 7  # design px of glow around lit overlays

def btn_lit(g):
    x, y, w, h = g['buttons'][1]
    s, c = surface(w + 2 * GLOW, h + 2 * GLOW)
    small_button(c, GLOW, GLOW, w, h, 'playpause', lit=True)
    return s

def btn_hi(g):
    x, y, w, h = g['buttons'][0]
    s, c = surface(w, h)
    rrect(c, 2, 2, w - 4, h - 4, (h - 4) / 2.2); c.set_source_rgba(1, 1, 1, 0.28); c.fill()
    return s

def preset_lit(g):
    x, y, w, h = g['presets'][0]
    s, c = surface(w + 2 * GLOW, h + 2 * GLOW)
    for k in range(6, 0, -1):
        rrect(c, GLOW - k, GLOW - k, w + 2 * k, h + 2 * k, 4.5 + k); c.set_source_rgba(*hexc('3a9bff', 0.04)); c.fill()
    rrect(c, GLOW, GLOW, w, h, 4.5)
    gr = cairo.LinearGradient(0, GLOW, 0, GLOW + h)
    gr.add_color_stop_rgba(0, *hexc('9ec9ff')); gr.add_color_stop_rgba(1, *hexc('3f86e0'))
    c.set_source(gr); c.fill()
    return s

def led():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 32, 32); c = cairo.Context(s)
    gr = cairo.RadialGradient(16, 16, 0, 16, 16, 16)
    gr.add_color_stop_rgba(0, 1, 1, 1, 1); gr.add_color_stop_rgba(0.28, 1, 1, 1, 1)
    gr.add_color_stop_rgba(0.45, 1, 1, 1, 0.35); gr.add_color_stop_rgba(1, 1, 1, 1, 0)
    c.set_source(gr); c.paint()
    return s

def dot():
    # one LCD dot: a lit square with a soft glow; the texture is 2x the dot pitch
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 32, 32); c = cairo.Context(s)
    gr = cairo.RadialGradient(16, 16, 2, 16, 16, 16)
    gr.add_color_stop_rgba(0, 1, 1, 1, 0.45); gr.add_color_stop_rgba(1, 1, 1, 1, 0)
    c.set_source(gr); c.paint()
    rrect(c, 16 - 6.2, 16 - 6.2, 12.4, 12.4, 1.5); c.set_source_rgba(1, 1, 1, 1); c.fill()
    return s

def bar():
    # the lit progress line: 97 dots, two rows (bright, mid), drawn like the LCD dots
    n = DW - 63
    P = 8
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n * P, 2 * P); c = cairo.Context(s)
    for x in range(n):
        for row, col in ((0, COL[3]), (1, COL[2])):
            c.rectangle(x * P, row * P, P * 0.78, P * 0.78); c.set_source_rgba(*col); c.fill()
    return s

# ---------------------------------------------------------------- display animations
AX, AY, AW, AH = 0, 9, 62, 35   # animation area on the display (dots)

def region(lv):
    return [[lv.get((AX + x, AY + y), 0) for x in range(AW)] for y in range(AH)]

def pack(frame):
    flat = [v for row in frame for v in row]
    while len(flat) % 3: flat.append(0)
    return "".join(chr(48 + flat[i] * 16 + flat[i + 1] * 4 + flat[i + 2]) for i in range(0, len(flat), 3))

def lua_long(s):
    level = 1
    while ("]" + "=" * level + "]") in s: level += 1
    eq = "=" * level
    return f"[{eq}[{s}]{eq}]"

def animations():
    import dragon, anims
    out = {}
    N = 28
    out['dolphin'] = [region(radio.dolphin_levels(i / N)) for i in range(N)]
    out['dragon'] = [region(dragon.dragon_levels(i / N)) for i in range(N)]
    out['bobber'] = [region(anims.bobber(i / 32)) for i in range(32)]
    out['campfire'] = [region(anims.campfire(i / 24)) for i in range(24)]
    out['levelup'] = [region(anims.levelup(i / 30)) for i in range(30)]
    return out

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    lua = ["-- Generated by brand/radio_assets.py. Do not edit.", "local _, A = ...", "A.RadioData = {"]
    lua.append(f"\tpitch = {PITCH * RS:.4f}, lcd = {{ w = {DW}, h = {DH} }},")
    lua.append(f"\tanimArea = {{ x = {AX}, y = {AY}, w = {AW}, h = {AH} }},")
    lua.append("\tbodies = {")
    for name, cols in BODIES.items():
        r, gg, b = (int(cols[0][i:i + 2], 16) / 255 for i in (0, 2, 4))
        lua.append(f'\t\t{{ id = "{name}", name = "{name.capitalize()}", color = {{ {r:.3f}, {gg:.3f}, {b:.3f} }} }},')
    lua.append("\t},")
    for v, presets in (("n", False), ("p", True)):
        g = geometry(presets)
        bw, bh = save(body(g), f"body_{v}", half=True)
        fw, fh = save(face(g), f"face_{v}")
        assert (bw, bh) == (fw, fh)
        k = RS
        def rect(r): return "{ %.1f, %.1f, %.1f, %.1f }" % (r[0] * k, r[1] * k, r[2] * k, r[3] * k)
        lua.append(f"\t{v} = {{")
        lua.append(f"\t\tw = {bw}, h = {bh},")
        lua.append(f"\t\tknob = {{ x = {g['kx'] * k:.1f}, y = {g['ky'] * k:.1f}, r = {g['kr'] * k:.1f}, ring = {(g['kr'] + 4) * k:.1f} }},")
        lua.append(f"\t\tlcd = {{ x = {g['ox'] * k:.1f}, y = {g['oy'] * k:.1f} }},")
        lua.append("\t\tbuttons = { " + ", ".join(rect(r) for r in g['buttons']) + " },")
        lua.append("\t\tpresets = { " + ", ".join(rect(r) for r in g['presets']) + " },")
        lua.append("\t},")
        if presets:
            pl = preset_lit(g); save(pl, "preset_lit")
        else:
            save(btn_lit(g), "btn_lit"); save(btn_hi(g), "btn_hi")
    lua.append(f"\tglow = {GLOW * RS:.2f},")
    save(led(), "led"); save(dot(), "dot"); save(bar(), "bar")
    lua.append("\ttexcoord = {")
    for name, (u, v) in sorted(TEXCOORD.items()):
        lua.append(f"\t\t{name} = {{ {u:.5f}, {v:.5f} }},")
    lua.append("\t},")
    lua.append("\tanims = {")
    for name, frames in animations().items():
        lua.append(f"\t\t{name} = {{")
        for f in frames:
            lua.append("\t\t\t" + lua_long(pack(f)) + ",")
        lua.append("\t\t},")
    lua.append("\t},")
    lua.append("}")
    (ROOT / "addon/Azeradioth/RadioData.lua").write_text("\n".join(lua) + "\n", encoding="utf-8")
    for p in sorted(OUT.iterdir()):
        print(f"{p.stat().st_size:>8}  {p.name}")

if __name__ == "__main__":
    main()
