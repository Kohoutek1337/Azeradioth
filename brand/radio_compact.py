import cairocffi as cairo, math
from radio import lcd, draw_lcd, rrect, hexc, label, metal_disc, icon, DW, DH, PITCH

LW, LH = int(DW * PITCH), int(DH * PITCH)

def silhouette(c, kx, ky, kr, x0, y0, x1, y1, r, inset=0):
    """Knob bulge + display body as one shape."""
    c.new_path()
    c.arc(kx, ky, kr - inset, 0, 2 * math.pi)
    rrect(c, x0 + inset, y0 + inset, x1 - x0 - 2 * inset, y1 - y0 - 2 * inset, r - inset)

def small_button(c, x, y, w, h, kind=None, text=None, lit=False):
    rrect(c, x, y, w, h, h / 2.2)
    g = cairo.LinearGradient(0, y, 0, y + h)
    g.add_color_stop_rgba(0, *hexc('c9d4e4')); g.add_color_stop_rgba(1, *hexc('7f8ea6'))
    c.set_source(g); c.fill()
    rrect(c, x + 2, y + 2, w - 4, h - 4, (h - 4) / 2.2)
    g = cairo.LinearGradient(0, y, 0, y + h)
    g.add_color_stop_rgba(0, *hexc('9ec9ff' if lit else 'aebfd6')); g.add_color_stop_rgba(1, *hexc('4f8fe0' if lit else '7d8fa9'))
    c.set_source(g); c.fill()
    if lit:
        for i in range(6, 0, -1):
            rrect(c, x - i, y - i, w + 2 * i, h + 2 * i, (h + 2 * i) / 2.2)
            c.set_source_rgba(*hexc('3a9bff', 0.03)); c.fill()
    if kind: icon(c, kind, x + w / 2, y + h / 2, h * 0.28, '13233d')
    if text: label(c, text, x + w / 2, y + h / 2 + 4, 10, '13233d', bold=True)

def volume_knob(c, cx, cy, r, level):
    # LED ring: dim all around, bright up to the volume
    for i in range(10, 0, -1):
        c.arc(cx, cy, r + 3 + i * 1.3, 0, 2 * math.pi); c.set_source_rgba(*hexc('2f8dff', 0.025)); c.fill()
    c.arc(cx, cy, r + 4, 0, 2 * math.pi); c.set_source_rgba(*hexc('1d4f8f')); c.set_line_width(5); c.stroke()
    start, sweep = math.radians(135), math.radians(270)
    c.arc(cx, cy, r + 4, start, start + sweep * level); c.set_source_rgba(*hexc('59b0ff')); c.set_line_width(5); c.stroke()
    c.arc(cx, cy, r + 1, 0, 2 * math.pi); c.set_source_rgba(*hexc('070a12')); c.fill()
    metal_disc(c, cx, cy, r - 2)
    a = start + sweep * level
    c.arc(cx + math.cos(a) * (r - 12), cy + math.sin(a) * (r - 12), 3.5, 0, 2 * math.pi)
    c.set_source_rgba(*hexc('3a9bff')); c.fill()

BODIES = {
    'midnight': ('24304f', '161f36', '0b1022'),
    'graphite': ('3a3d44', '25272c', '121316'),
    'silver':   ('a9b1bd', '7c8592', '4d545f'),
    'crimson':  ('5a1d24', '3b1117', '1d070a'),
    'emerald':  ('1f4a3c', '133027', '081812'),
    'royal':    ('3b2a63', '261a44', '120b24'),
}

def compact(lv, volume=0.68, presets=True, body='midnight'):
    kr = 70
    pad = 14
    side = 64                       # right column for the three buttons
    preset_h = 26 if presets else 0
    x_disp = 2 * kr + 46
    W = x_disp + LW + 22 + side + 16
    H = LH + 2 * pad + preset_h + 40
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    c = cairo.Context(surf)
    kx, ky = kr + 18, H / 2
    bx0, by0, bx1, by1 = kx, 10, W - 4, H - 4

    # edge, then body (same shape, inset)
    silhouette(c, kx, ky, kr + 12, bx0, by0, bx1, by1, 34)
    g = cairo.LinearGradient(0, 0, 0, H)
    g.add_color_stop_rgba(0, *hexc('aab4c4')); g.add_color_stop_rgba(1, *hexc('3b4458'))
    c.set_source(g); c.fill()
    silhouette(c, kx, ky, kr + 12, bx0, by0, bx1, by1, 34, inset=2)
    g = cairo.LinearGradient(0, 0, 0, H)
    for p, col in zip((0, 0.45, 1), BODIES[body]):
        g.add_color_stop_rgba(p, *hexc(col))
    c.set_source(g); c.fill()
    # soft sheen on the upper half
    c.save(); silhouette(c, kx, ky, kr + 12, bx0, by0, bx1, by1, 34, inset=2); c.clip()
    g = cairo.LinearGradient(0, 0, 0, H * 0.5)
    g.add_color_stop_rgba(0, 1, 1, 1, 0.09); g.add_color_stop_rgba(1, 1, 1, 1, 0.0)
    c.set_source(g); c.paint(); c.restore()

    # display
    ox, oy = x_disp, pad + 28
    rrect(c, ox - 10, oy - 10, LW + 20, LH + 20, 10); c.set_source_rgba(*hexc('03060c')); c.fill()
    draw_lcd(c, ox, oy, lv)
    label(c, "A Z E R A D I O T H", ox - 2, pad + 10, 11, 'c7d2e2', 'left', bold=True)
    label(c, "DOT-MATRIX  ·  RDS", ox + LW - 2 - 118, pad + 6, 9, '7f8fa8', 'left')

    # knob
    volume_knob(c, kx, ky, kr, volume)

    # right column: three slim buttons
    bx = ox + LW + 22
    bh, gap = 30, 12
    top = oy + LH / 2 - (3 * bh + 2 * gap) / 2
    small_button(c, bx, top, side, bh, 'prev')
    small_button(c, bx, top + bh + gap, side, bh, 'playpause', lit=True)
    small_button(c, bx, top + 2 * (bh + gap), side, bh, 'next')

    # presets: a slim row under the display
    if presets:
        names = ["PVP", "QUEST", "DUNGEON", "RAID", "CITY", "INN"]
        n = len(names)
        gap = 10
        w = (LW - (n - 1) * gap) / n
        y = oy + LH + 18
        for i, nm in enumerate(names):
            x = ox + i * (w + gap)
            label(c, f"{i + 1} {nm}", x + w / 2, y - 2, 8, '8fa0ba', bold=True)
            rrect(c, x, y + 2, w, 9, 4.5)
            g = cairo.LinearGradient(0, y + 2, 0, y + 11)
            lit = i == 2
            g.add_color_stop_rgba(0, *hexc('9ec9ff' if lit else '8a9bb3')); g.add_color_stop_rgba(1, *hexc('3f86e0' if lit else '56657c'))
            c.set_source(g); c.fill()
            if lit:
                for k in range(6, 0, -1):
                    rrect(c, x - k, y + 2 - k, w + 2 * k, 9 + 2 * k, 4.5 + k); c.set_source_rgba(*hexc('3a9bff', 0.03)); c.fill()
    return surf

if __name__ == "__main__":
    from PIL import Image
    compact(lcd(0.45)).write_to_png('radio_compact.png')
    compact(lcd(0.45, playing=False, pos=0.61)).write_to_png('radio_compact_paused.png')
    compact(lcd(0.45), presets=False).write_to_png('radio_compact_nopresets.png')
    frames = []
    N = 28
    for i in range(N):
        compact(lcd(i / N, pos=0.45 + i * 0.002)).write_to_png('/tmp/frame.png')
        im = Image.open('/tmp/frame.png').convert('RGBA')
        bg = Image.new('RGBA', im.size, (24, 26, 32, 255)); bg.alpha_composite(im)
        frames.append(bg.convert('RGB').resize((im.width * 3 // 4, im.height * 3 // 4), Image.LANCZOS))
    pal = frames[N // 2].quantize(colors=160, method=Image.MEDIANCUT)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    q[0].save('radio_compact_animation.gif', save_all=True, append_images=q[1:], duration=90, loop=0)
