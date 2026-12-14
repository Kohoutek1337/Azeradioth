import cairocffi as cairo, math
from dolphin import dolphin_path
from font5x7 import text_dots

DW, DH = 110, 30          # LCD dots
PITCH = 6                 # px per dot in the preview
SS = 12                   # supersampling for coverage

def hexc(h, a=1.0):
    h = h.lstrip('#'); return (int(h[0:2],16)/255, int(h[2:4],16)/255, int(h[4:6],16)/255, a)

def rrect(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x+w-r, y+r, r, -math.pi/2, 0); c.arc(x+w-r, y+h-r, r, 0, math.pi/2)
    c.arc(x+r, y+h-r, r, math.pi/2, math.pi); c.arc(x+r, y+r, r, math.pi, 1.5*math.pi)
    c.close_path()

# ------------------------------------------------------------------ LCD content
def dolphin_levels(t, x0=0, y0=8, w=40, h=22):
    """Dots of the leaping dolphin scene for phase t in [0,1)."""
    lv = {}
    water = y0 + 16.5
    # dolphin travels right -> left along an arc
    px = x0 + w - 6 - t * (w - 4)
    arc = math.sin(t * math.pi)
    py = water + 4 - arc * 13
    rot = 0.75 * math.cos(t * math.pi)        # nose up while rising, down while diving
    m = cairo.ImageSurface(cairo.FORMAT_A8, DW*SS, DH*SS); c = cairo.Context(m)
    s = 0.74 * SS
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
            for i, (dx, dy) in enumerate([(-2,-2),(0,-4),(2,-3),(-1,-6),(3,-6),(1,-8)]):
                if i < k * 6: lv[(sx + dx, int(water) + dy)] = 2
    return lv

def put_text(lv, s, x, y, level=3, clip=None):
    pts, wdt = text_dots(s)
    for (dx, dy) in pts:
        X = x + dx
        if clip and not (clip[0] <= X < clip[1]): continue
        if 0 <= X < DW and 0 <= y + dy < DH: lv[(X, y + dy)] = level
    return wdt

def lcd(t, title="SILVER TIDE", artist="TAVERN BAND", station="P3 DUNGEON", pos=0.42, playing=True):
    lv = dolphin_levels(t if playing else 0.97)
    put_text(lv, station, 0, 0, 3)
    put_text(lv, "TA", 98, 0, 3)
    # title scrolls if long
    tw = len(title) * 6
    span = DW - 44
    off = 0 if tw <= span else int((t * (tw - span + 12)) % (tw - span + 12))
    put_text(lv, title, 44 - off, 10, 3, clip=(44, DW))
    put_text(lv, artist, 44, 19, 2, clip=(44, DW))
    # progress
    for x in range(44, DW):
        lv[(x, 28)] = 3 if (x - 44) < pos * span else 1
        lv[(x, 29)] = lv[(x, 28)] - 1 if lv[(x, 28)] > 1 else 0
    if not playing:
        put_text(lv, "PAUSE", 8, 10, 2)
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
    glow = cairo.ImageSurface(cairo.FORMAT_ARGB32, (DW*PITCH)//4 + 8, (DH*PITCH)//4 + 8)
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

def knob(c, cx, cy, r):
    # blue LED ring
    for i in range(10, 0, -1):
        c.arc(cx, cy, r + 4 + i * 1.6, 0, 2*math.pi); c.set_source_rgba(*hexc('2f8dff', 0.035)); c.fill()
    c.arc(cx, cy, r + 5, 0, 2*math.pi); c.set_source_rgba(*hexc('3a9bff')); c.set_line_width(4); c.stroke()
    c.arc(cx, cy, r + 1, 0, 2*math.pi); c.set_source_rgba(*hexc('0b0e14')); c.fill()
    g = cairo.RadialGradient(cx - r*0.35, cy - r*0.4, r*0.1, cx, cy, r)
    for p, col in [(0,'f4f6f8'),(0.45,'b7bec7'),(0.8,'7c848f'),(1,'4a515b')]:
        g.add_color_stop_rgba(p, *hexc(col))
    c.arc(cx, cy, r - 3, 0, 2*math.pi); c.set_source(g); c.fill()
    for i in range(36):    # brushed rings
        c.arc(cx, cy, (r - 3) * (0.25 + i / 48), 0, 2*math.pi)
        c.set_source_rgba(1, 1, 1, 0.025 if i % 2 else 0.0); c.set_line_width(1); c.stroke()
    a = -2.2
    c.arc(cx + math.cos(a)*(r-14), cy + math.sin(a)*(r-14), 3.5, 0, 2*math.pi)
    c.set_source_rgba(*hexc('3a9bff')); c.fill()

def pill(c, x, y, w, h, lit=False, text=None):
    rrect(c, x, y, w, h, h/2)
    g = cairo.LinearGradient(0, y, 0, y + h)
    g.add_color_stop_rgba(0, *hexc('d9dee4')); g.add_color_stop_rgba(1, *hexc('8d959f'))
    c.set_source(g); c.fill()
    rrect(c, x + 6, y + h - 5, w - 12, 3, 1.5)
    c.set_source_rgba(*hexc('3a9bff' if lit else '2a4f7a', 1 if lit else 0.8)); c.fill()
    if text: label(c, text, x + w/2, y + h/2 + 3, 11, '2a2f36', bold=True)

def faceplate(lv, W=1120, H=380):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H); c = cairo.Context(surf)
    # body
    rrect(c, 10, 10, W - 20, H - 20, 34)
    g = cairo.LinearGradient(0, 10, 0, H - 10)
    for p, col in [(0,'eef1f4'),(0.06,'aab2bc'),(0.12,'2b3038'),(0.88,'1b1f26'),(0.94,'9aa2ad'),(1,'5d646e')]:
        g.add_color_stop_rgba(p, *hexc(col))
    c.set_source(g); c.fill()
    # inner panel
    rrect(c, 30, 34, W - 60, H - 68, 24)
    g = cairo.LinearGradient(0, 34, 0, H - 34)
    g.add_color_stop_rgba(0, *hexc('262b33')); g.add_color_stop_rgba(1, *hexc('12151a'))
    c.set_source(g); c.fill()
    # LCD
    lw, lh = DW * PITCH, DH * PITCH
    ox, oy = (W - lw) / 2, 74
    draw_lcd(c, ox, oy, lv)
    # brand plate
    rrect(c, W/2 - 90, 40, 180, 22, 11); c.set_source_rgba(*hexc('0b0e14')); c.fill()
    label(c, "AZERADIOTH", W/2, 56, 13, 'c9d3df', bold=True)
    label(c, "RDS  •  DOT-MATRIX", ox + 4, 58, 10, '7f8b99', 'left')
    label(c, "TA  /  SPOKEN", ox + lw - 104, 58, 10, '7f8b99', 'left')
    # knobs
    knob(c, 118, H/2 - 6, 66); label(c, "VOL", 118, H - 46, 11, '9aa6b4', bold=True)
    knob(c, W - 118, H/2 - 6, 66); label(c, "◀◀  PLAY  ▶▶", W - 118, H - 46, 11, '9aa6b4', bold=True)
    # presets
    names = ["PVP", "QUEST", "DUNGEON", "RAID", "CITY", "INN"]
    bw, gap = 92, 12
    x0 = W/2 - (6*bw + 5*gap)/2
    for i, n in enumerate(names):
        pill(c, x0 + i*(bw + gap), H - 92, bw, 30, lit=(i == 2), text=f"{i+1}  {n}")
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
        frames.append(Image.open('/tmp/frame.png').convert('RGB').resize((840, 285), Image.LANCZOS))
    pal = frames[N // 2].quantize(colors=128, method=Image.MEDIANCUT)
    q = [fr.quantize(palette=pal, dither=Image.Dither.NONE) for fr in frames]
    q[0].save('radio_animation.gif', save_all=True, append_images=q[1:], duration=90, loop=0, optimize=False)
