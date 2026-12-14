import cairocffi as cairo, math
from dolphin import dolphin_path
from font5x7 import text_dots

DW, DH = 160, 44          # LCD dots
PITCH = 4.4               # px per dot in the preview
SS = 10                   # supersampling for coverage

def hexc(h, a=1.0):
    h = h.lstrip('#'); return (int(h[0:2],16)/255, int(h[2:4],16)/255, int(h[4:6],16)/255, a)

def rrect(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x+w-r, y+r, r, -math.pi/2, 0); c.arc(x+w-r, y+h-r, r, 0, math.pi/2)
    c.arc(x+r, y+h-r, r, math.pi/2, math.pi); c.arc(x+r, y+r, r, math.pi, 1.5*math.pi)
    c.close_path()

# ------------------------------------------------------------------ LCD content
def dolphin_levels(t, x0=0, y0=9, w=62, h=35):
    """Dots of the leaping dolphin scene for phase t in [0,1)."""
    lv = {}
    water = y0 + 26.5
    # dolphin travels right -> left along an arc
    px = x0 + w - 6 - t * (w - 4)
    arc = math.sin(t * math.pi)
    py = water + 8 - arc * 20
    rot = 0.75 * math.cos(t * math.pi)        # nose up while rising, down while diving
    m = cairo.ImageSurface(cairo.FORMAT_A8, DW*SS, DH*SS); c = cairo.Context(m)
    s = 1.32 * SS
    # dolphin_path centers rotation at unit (17, 11)
    eye = dolphin_path(c, s, px*SS - 17*s, py*SS - 11*s, rot=rot, k=0.018)
    c.set_source_rgba(0,0,0,1); c.fill()
    m.flush(); d = bytes(m.get_data()); st = m.get_stride()
    for y in range(DH):
        for x in range(x0, x0 + w):
            tot = 0
            for yy in range(y*SS, y*SS+SS, 2):
                row = yy*st
                tot += sum(d[row+x*SS: row+x*SS+SS: 2])
            cv = tot / ((SS//2)**2 * 255)
            if y < water and cv > 0.45: lv[(x, y)] = 3
            elif y < water and cv > 0.15: lv[(x, y)] = 2
    # waves
    for x in range(x0, x0 + w):
        crest = water + 0.8 * math.sin(x * 0.45 + t * 6.28) + 0.5 * math.sin(x * 0.17 - t * 6.28)
        for y in range(int(math.floor(crest)), y0 + h):
            dd = y - crest
            lvl = 2 if dd < 1 else (1 if (x + y + int(t * 8)) % 3 == 0 or dd < 2 else 0)
            if lvl: lv[(x, y)] = max(lv.get((x, y), 0), lvl)
    # splash where the dolphin enters / leaves the water
    for sx, phase in ((x0 + w - 8, 0.08), (x0 + 6, 0.92)):
        k = 1 - min(1, abs(t - phase) / 0.12)
        if k > 0:
            for i, (dx, dy) in enumerate([(-3,-2),(0,-5),(3,-3),(-2,-8),(4,-8),(1,-11),(-4,-5),(5,-5)]):
                if i < k * 8: lv[(sx + dx, int(water) + dy)] = 2
    return lv

def put_text(lv, s, x, y, level=3, clip=None, scale=1):
    pts, wdt = text_dots(s)
    for (dx, dy) in pts:
        for sx in range(scale):
            for sy in range(scale):
                X, Y = x + dx * scale + sx, y + dy * scale + sy
                if clip and not (clip[0] <= X < clip[1]): continue
                if 0 <= X < DW and 0 <= Y < DH: lv[(X, Y)] = level
    return wdt * scale

def lcd(t, title="SEAFARER", artist="SILVER SEA BAND", station="P3 DUNGEON", pos=0.42, playing=True):
    lv = dolphin_levels(t if playing else 0.97)
    put_text(lv, station, 0, 0, 3)
    put_text(lv, "TA", DW - 11, 0, 3)
    put_text(lv, "2:14", DW - 47, 0, 2)
    X = 63
    span = DW - X
    tw = len(title) * 12
    off = 0 if tw <= span else int((t * (tw - span + 24)) % (tw - span + 24))
    put_text(lv, title, X - off, 12, 3, clip=(X, DW), scale=2)
    put_text(lv, artist, X, 30, 2, clip=(X, DW))
    for x in range(X, DW):
        on = (x - X) < pos * span
        lv[(x, 41)] = 3 if on else 1
        lv[(x, 42)] = 2 if on else 0
    if not playing:
        put_text(lv, "PAUSE", 14, 14, 2, scale=1)
    return lv

# ------------------------------------------------------------------ drawing
COL = {0: hexc('0d3a4a', 0.45), 1: hexc('1f6f90'), 2: hexc('4fbfe3'), 3: hexc('b8f4ff')}

def draw_lcd(c, ox, oy, lv):
    # background glass
    rrect(c, ox - 14, oy - 14, DW*PITCH + 28, DH*PITCH + 28, 14)
    g = cairo.LinearGradient(0, oy, 0, oy + DH*PITCH)
    g.add_color_stop_rgba(0, *hexc('06202c')); g.add_color_stop_rgba(1, *hexc('020c12'))
    c.set_source(g); c.fill()
    dot = PITCH * 0.78
    glow = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(DW*PITCH)//4 + 8, int(DH*PITCH)//4 + 8)
    gc = cairo.Context(glow); gc.scale(0.25, 0.25)
    for y in range(DH):
        for x in range(DW):
            l = lv.get((x, y), 0)
            c.rectangle(ox + x*PITCH, oy + y*PITCH, dot, dot)
            c.set_source_rgba(*COL[l]); c.fill()
            if l >= 2:
                gc.set_source_rgba(*hexc('5fd6ff', 0.9 if l == 3 else 0.45))
                gc.rectangle(x*PITCH - 4 + 16, y*PITCH - 4 + 16, PITCH + 8, PITCH + 8); gc.fill()
    c.save(); c.translate(ox - 16, oy - 16); c.scale(4, 4)
    pat = cairo.SurfacePattern(glow); pat.set_filter(cairo.FILTER_BEST)
    c.set_source(pat); c.set_operator(cairo.OPERATOR_ADD); c.paint_with_alpha(0.28); c.restore()
    # glass sheen
    c.save(); rrect(c, ox - 14, oy - 14, DW*PITCH + 28, DH*PITCH + 28, 14); c.clip()
    g = cairo.LinearGradient(ox, oy - 14, ox, oy + DH*PITCH*0.5)
    g.add_color_stop_rgba(0, 1, 1, 1, 0.10); g.add_color_stop_rgba(1, 1, 1, 1, 0.0)
    c.set_source(g); c.paint(); c.restore()

def label(c, s, x, y, size=13, color='b9c3cf', align='center', bold=False):
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    c.set_font_size(size)
    ext = c.text_extents(s)
    dx = -ext[2]/2 - ext[0] if align == 'center' else 0
    c.move_to(x + dx, y); c.set_source_rgba(*hexc(color)); c.show_text(s)

def ring_glow(c, cx, cy, r, color='3a9bff', width=4):
    for i in range(10, 0, -1):
        c.arc(cx, cy, r + i * 1.4, 0, 2*math.pi); c.set_source_rgba(*hexc(color, 0.03)); c.fill()
    c.arc(cx, cy, r, 0, 2*math.pi); c.set_source_rgba(*hexc(color)); c.set_line_width(width); c.stroke()

def metal_disc(c, cx, cy, r):
    g = cairo.RadialGradient(cx - r*0.35, cy - r*0.45, r*0.1, cx, cy, r)
    for p, col in [(0,'f4f6f8'),(0.45,'b9c0c8'),(0.8,'7c848f'),(1,'4a515b')]:
        g.add_color_stop_rgba(p, *hexc(col))
    c.arc(cx, cy, r, 0, 2*math.pi); c.set_source(g); c.fill()
    for i in range(30):
        c.arc(cx, cy, r * (0.2 + i / 38), 0, 2*math.pi)
        c.set_source_rgba(1, 1, 1, 0.03 if i % 2 else 0.0); c.set_line_width(1); c.stroke()

def volume_knob(c, cx, cy, r, level):
    # scale: 270 degree arc of ticks, lit up to the level
    start, sweep = math.radians(135), math.radians(270)
    n = 28
    for i in range(n + 1):
        a = start + sweep * i / n
        lit = i / n <= level
        r0, r1 = r + 12, r + (20 if i % 7 == 0 else 17)
        c.move_to(cx + math.cos(a) * r0, cy + math.sin(a) * r0)
        c.line_to(cx + math.cos(a) * r1, cy + math.sin(a) * r1)
        c.set_source_rgba(*hexc('5fb6ff' if lit else '3b4450', 1)); c.set_line_width(3 if lit else 2); c.stroke()
    ring_glow(c, cx, cy, r + 4, width=3)
    c.arc(cx, cy, r + 1, 0, 2*math.pi); c.set_source_rgba(*hexc('0b0e14')); c.fill()
    metal_disc(c, cx, cy, r - 2)
    a = start + sweep * level
    c.arc(cx + math.cos(a)*(r-13), cy + math.sin(a)*(r-13), 4, 0, 2*math.pi)
    c.set_source_rgba(*hexc('3a9bff')); c.fill()

def icon(c, kind, cx, cy, s, color='1d232b'):
    c.set_source_rgba(*hexc(color))
    if kind == 'play':
        c.move_to(cx - s*0.55, cy - s*0.7); c.line_to(cx + s*0.75, cy); c.line_to(cx - s*0.55, cy + s*0.7); c.close_path(); c.fill()
    elif kind == 'playpause':
        c.move_to(cx - s*0.95, cy - s*0.6); c.line_to(cx + s*0.05, cy); c.line_to(cx - s*0.95, cy + s*0.6); c.close_path(); c.fill()
        c.rectangle(cx + s*0.25, cy - s*0.6, s*0.25, s*1.2); c.fill()
        c.rectangle(cx + s*0.7, cy - s*0.6, s*0.25, s*1.2); c.fill()
    elif kind in ('next', 'prev'):
        d = 1 if kind == 'next' else -1
        for k in (0, 1):
            x = cx + d * (k * s * 0.6 - s * 0.45)
            c.move_to(x - d*s*0.3, cy - s*0.45); c.line_to(x + d*s*0.35, cy); c.line_to(x - d*s*0.3, cy + s*0.45); c.close_path(); c.fill()

def transport(c, cx, cy, r):
    ring_glow(c, cx, cy, r + 4, width=3)
    c.arc(cx, cy, r + 1, 0, 2*math.pi); c.set_source_rgba(*hexc('0b0e14')); c.fill()
    metal_disc(c, cx, cy, r - 2)
    # split into prev | play/pause | next
    for sx in (-1, 1):
        c.move_to(cx + sx * r * 0.36, cy - (r - 6) * 0.93)
        c.line_to(cx + sx * r * 0.36, cy + (r - 6) * 0.93)
        c.set_source_rgba(0, 0, 0, 0.35); c.set_line_width(2); c.stroke()
    icon(c, 'prev', cx - r * 0.66, cy, r * 0.2)
    icon(c, 'next', cx + r * 0.66, cy, r * 0.2)
    c.arc(cx, cy, r * 0.3, 0, 2*math.pi); c.set_source_rgba(*hexc('2f8dff', 0.2)); c.fill()
    icon(c, 'playpause', cx, cy, r * 0.17, '0f2238')

def pill(c, x, y, w, h, lit=False, text=None):
    rrect(c, x, y, w, h, 6)
    g = cairo.LinearGradient(0, y, 0, y + h)
    g.add_color_stop_rgba(0, *hexc('3a414b')); g.add_color_stop_rgba(1, *hexc('23282f'))
    c.set_source(g); c.fill_preserve()
    c.set_source_rgba(1, 1, 1, 0.08); c.set_line_width(1); c.stroke()
    rrect(c, x + 8, y + h - 6, w - 16, 3, 1.5)
    c.set_source_rgba(*hexc('3a9bff' if lit else '1d3550', 1 if lit else 0.9)); c.fill()
    if lit:
        rrect(c, x + 4, y + h - 9, w - 8, 9, 4); c.set_source_rgba(*hexc('3a9bff', 0.18)); c.fill()
    if text: label(c, text, x + w/2, y + h/2 + 2, 11, 'dfe6ee' if lit else 'a9b4c1', bold=True)

def faceplate(lv, W=1160, H=380, volume=0.68):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H); c = cairo.Context(surf)
    # one-piece body: gunmetal with an even chrome bevel
    rrect(c, 6, 6, W - 12, H - 12, 30)
    g = cairo.LinearGradient(0, 6, 0, H - 6)
    for p, col in [(0,'c3c9d0'),(0.5,'6f7782'),(1,'3a4049')]: g.add_color_stop_rgba(p, *hexc(col))
    c.set_source(g); c.fill()
    rrect(c, 11, 11, W - 22, H - 22, 26)
    g = cairo.LinearGradient(0, 11, 0, H - 11)
    for p, col in [(0,'363c45'),(0.5,'262b32'),(1,'1b1f25')]: g.add_color_stop_rgba(p, *hexc(col))
    c.set_source(g); c.fill()
    c.save(); rrect(c, 11, 11, W - 22, H - 22, 26); c.clip()
    for i in range(0, H, 3):                     # brushed texture
        c.rectangle(11, i, W - 22, 1); c.set_source_rgba(1, 1, 1, 0.018 if (i // 3) % 2 else 0.0); c.fill()
    g = cairo.LinearGradient(0, 11, 0, 60)
    g.add_color_stop_rgba(0, 1, 1, 1, 0.10); g.add_color_stop_rgba(1, 1, 1, 1, 0)
    c.set_source(g); c.paint(); c.restore()

    # display window, recessed with a thin chrome ring
    lw, lh = DW * PITCH, DH * PITCH
    ox, oy = (W - lw) / 2, 58
    rrect(c, ox - 22, oy - 22, lw + 44, lh + 44, 20)
    g = cairo.LinearGradient(0, oy - 22, 0, oy + lh + 22)
    g.add_color_stop_rgba(0, *hexc('15181d')); g.add_color_stop_rgba(1, *hexc('4a515b'))
    c.set_source(g); c.fill()
    rrect(c, ox - 20, oy - 20, lw + 40, lh + 40, 18); c.set_source_rgba(*hexc('05080c')); c.fill()
    rrect(c, ox - 21.5, oy - 21.5, lw + 43, lh + 43, 19.5); c.set_source_rgba(*hexc('3a9bff', 0.18)); c.set_line_width(1); c.stroke()
    draw_lcd(c, ox, oy, lv)
    label(c, "A Z E R A D I O T H", ox - 8, oy - 30, 11, '9aa6b4', 'left', bold=True)
    label(c, "TA · SPOKEN", ox + lw + 8 - 80, oy - 30, 10, '6f7c8b', 'left')

    # controls
    volume_knob(c, 128, oy + lh / 2, 62, volume)
    label(c, "VOLUME", 128, H - 34, 10, '8d99a7', bold=True)
    transport(c, W - 128, oy + lh / 2, 62)
    label(c, "◀◀     ▶ ❙❙     ▶▶", W - 128, H - 34, 10, '8d99a7', bold=True)

    # station presets
    names = ["PVP", "QUEST", "DUNGEON", "RAID", "CITY", "INN"]
    bw, gap = 100, 10
    x0 = W/2 - (6*bw + 5*gap)/2
    for i, n in enumerate(names):
        pill(c, x0 + i*(bw + gap), H - 74, bw, 32, lit=(i == 2), text=f"{i+1} · {n}")
    return surf

if __name__ == "__main__":
    import sys
    from PIL import Image
    faceplate(lcd(0.45)).write_to_png('radio_preview.png')
    faceplate(lcd(0.45, playing=False, pos=0.61)).write_to_png('radio_paused.png')
    frames = []
    N = 28
    for i in range(N):
        t = i / N
        f = faceplate(lcd(t, pos=0.45 + i * 0.002))
        f.write_to_png('/tmp/frame.png')
        frames.append(Image.open('/tmp/frame.png').convert('RGB').resize((870, 285), Image.LANCZOS))
    pal = frames[N // 2].quantize(colors=128, method=Image.MEDIANCUT)
    q = [fr.quantize(palette=pal, dither=Image.Dither.NONE) for fr in frames]
    q[0].save('radio_animation.gif', save_all=True, append_images=q[1:], duration=90, loop=0, optimize=False)
