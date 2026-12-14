"""More display animations for the radio (own designs): fishing bobber, campfire, level up.
Each returns {(x, y): level} on the 160x44 display, inside the animation area x 0..61, y 9..43."""
import math, random
import cairocffi as cairo
import numpy as np
from radio import DW, DH, put_text

X0, Y0, W, H = 0, 9, 62, 35
SS = 8

def raster(draw):
    """Draw with cairo in dot units; -> coverage per dot (H x W floats) for the area."""
    m = cairo.ImageSurface(cairo.FORMAT_A8, W * SS, H * SS)
    c = cairo.Context(m)
    c.scale(SS, SS); c.translate(-X0, -Y0)
    c.set_source_rgba(0, 0, 0, 1)
    draw(c)
    m.flush()
    a = np.frombuffer(m.get_data(), np.uint8).reshape(H * SS, m.get_stride())[:, :W * SS].astype(np.float32) / 255
    return a.reshape(H, SS, W, SS).mean(axis=(1, 3))

def merge(lv, cov, hi=0.45, lo=0.15, top=3, mid=2):
    for y in range(H):
        for x in range(W):
            v = cov[y, x]
            l = top if v > hi else (mid if v > lo else 0)
            if l: lv[(X0 + x, Y0 + y)] = max(lv.get((X0 + x, Y0 + y), 0), l)

def stars(lv, t, spots=((5, 2), (13, 5), (24, 1), (44, 3), (57, 6), (30, 7), (51, 11))):
    for i, (sx, sy) in enumerate(spots):
        if (int(t * 12) + i) % 4: lv.setdefault((X0 + sx, Y0 + sy), 1 if i % 2 else 2)

def moon(lv, cx, cy):
    for dx in range(-3, 4):
        for dy in range(-3, 4):
            if dx * dx + dy * dy <= 9 and not ((dx - 1.5) ** 2 + (dy + 0.5) ** 2 <= 6):
                lv.setdefault((X0 + cx + dx, Y0 + cy + dy), 2)

# --------------------------------------------------------------------- fishing bobber
def bobber(t):
    lv = {}
    water = Y0 + 23.5
    bx = X0 + 36
    bite = 0.58 <= t < 0.78                     # the fish takes it
    k = (t - 0.58) / 0.2 if bite else 0
    dip = math.sin(k * math.pi) * 4.5 if bite else 0
    bob = 0.6 * math.sin(t * 2 * math.pi * 3) if not bite else 0
    by = water - 2.2 + bob + dip
    def line(c):
        # the line from the rod tip (top left) down to the bobber, slack and thin
        c.set_line_width(0.3)
        c.move_to(X0 + 3, Y0 + 2)
        c.curve_to(X0 + 16, Y0 + 6 + dip * 0.5, bx - 8, by - 14, bx, by - 4.6)
        c.stroke()
    def rod(c):
        c.set_line_width(1.0)
        c.move_to(X0 - 2, Y0 + 6); c.line_to(X0 + 3, Y0 + 2); c.stroke()
    def float_(c):
        c.rectangle(bx - 0.5, by - 4.8, 1.0, 2.4); c.fill()
        c.arc(bx, by, 3.1, 0, 2 * math.pi); c.fill()
    cutoff = lambda cov: [cov.__setitem__((y, slice(None)), 0) for y in range(H) if Y0 + y > water + 0.5] and cov or cov
    lcov = raster(line)
    for y in range(H):
        for x in range(W):
            if lcov[y, x] > 0.12 and Y0 + y < water: lv[(X0 + x, Y0 + y)] = 1
    merge(lv, raster(rod), top=2, mid=1)
    fc = raster(float_)
    for y in range(H):
        if Y0 + y > water + 0.5: fc[y, :] = 0
    merge(lv, fc)
    # band across the float
    for dx in range(-3, 4):
        y = int(round(by))
        if Y0 <= y < Y0 + H and y <= water: lv[(bx + dx, y)] = 2
    # water and ripples
    rip = [((t * 2 + ph) % 1.0) for ph in (0.0, 0.5)]
    for x in range(X0, X0 + W):
        crest = water + 0.5 * math.sin(x * 0.5 + t * 6.28) + 0.3 * math.sin(x * 0.21 - t * 12.56)
        for y in range(int(math.floor(crest)), Y0 + H):
            dd = y - crest
            lvl = 2 if dd < 1 else (1 if (x + y + int(t * 10)) % 3 == 0 or dd < 2 else 0)
            if lvl: lv[(x, y)] = max(lv.get((x, y), 0), lvl)
        for r in rip:
            rr = 3 + r * 16
            if abs(abs(x - bx) - rr) < 0.8 and r < 0.85:
                lv[(x, int(math.floor(crest)))] = 3 if r < 0.5 else 2
    if bite:
        for i, (dx, dy) in enumerate([(-3, -2), (3, -2), (-1, -4), (2, -5), (-4, -4), (4, -3), (0, -6)]):
            if i < 2 + k * 6: lv[(bx + dx, int(water) + dy)] = 2 if i % 2 else 3
    moon(lv, 52, 5)
    stars(lv, t)
    return lv

# --------------------------------------------------------------------- campfire
def campfire(t):
    lv = {}
    ground = Y0 + 30.5
    cx = X0 + 31
    def flame(c, x, h, w, lean):
        c.move_to(x - w, ground - 2)
        c.curve_to(x - w * 1.1, ground - 2 - h * 0.45, x + lean - w * 0.3, ground - 2 - h * 0.7, x + lean, ground - 2 - h)
        c.curve_to(x + lean + w * 0.3, ground - 2 - h * 0.7, x + w * 1.1, ground - 2 - h * 0.45, x + w, ground - 2)
        c.close_path(); c.fill()
    p = t * 2 * math.pi
    outer = [(cx - 4, 11 + 3 * math.sin(p * 2 + 1), 3.2, -1.2 * math.sin(p * 3)),
             (cx, 16 + 3 * math.sin(p * 3), 4.2, 1.4 * math.sin(p * 2 + 2)),
             (cx + 4, 12 + 3 * math.sin(p * 4 + 2), 3.0, 1.0 * math.sin(p * 3 + 1))]
    cov_o = raster(lambda c: [flame(c, *f) for f in outer])
    inner = [(cx - 1, 9 + 2 * math.sin(p * 3 + 0.5), 2.2, 0.8 * math.sin(p * 4)),
             (cx + 1.5, 7 + 2 * math.sin(p * 4 + 1), 1.8, -0.8 * math.sin(p * 3))]
    cov_i = raster(lambda c: [flame(c, *f) for f in inner])
    merge(lv, cov_o, hi=0.4, lo=0.12, top=2, mid=1)
    merge(lv, cov_i, hi=0.4, lo=0.2, top=3, mid=3)
    # logs, crossed
    def logs(c):
        c.set_line_width(1.6)
        c.move_to(cx - 9, ground + 0.5); c.line_to(cx + 7, ground - 2.5); c.stroke()
        c.move_to(cx + 9, ground + 0.5); c.line_to(cx - 7, ground - 2.5); c.stroke()
    for (k, v) in list(lv.items()):
        if k[1] >= ground - 2: lv[k] = min(v, 2)
    lc = raster(logs)
    for y in range(H):
        for x in range(W):
            if lc[y, x] > 0.3: lv[(X0 + x, Y0 + y)] = 3 if lc[y, x] > 0.7 else 2
    # sparks
    rnd = random.Random(7)
    for i in range(7):
        ph, sx, sp = rnd.random(), rnd.uniform(-4, 4), rnd.uniform(0.8, 1.3)
        a = (t * sp * 2 + ph) % 1.0
        y = ground - 8 - a * 22
        x = cx + sx + 2.5 * math.sin(a * 9 + i)
        if Y0 <= y < Y0 + H:
            lv[(int(round(x)), int(round(y)))] = 3 if a < 0.4 else (2 if a < 0.75 else 1)
    # ground
    for x in range(X0, X0 + W):
        for y in range(int(ground) + 1, Y0 + H):
            dd = y - ground
            lvl = 2 if dd < 1.5 else (1 if (x * 3 + y) % 4 == 0 else 0)
            if lvl: lv.setdefault((x, y), lvl)
    stars(lv, t, ((4, 3), (12, 8), (20, 2), (44, 4), (55, 9), (49, 1), (8, 14), (57, 15)))
    moon(lv, 53, 4) if False else None
    return lv

# --------------------------------------------------------------------- level up
def levelup(t):
    lv = {}
    ground = Y0 + 31.5
    cx = X0 + 31
    grow = min(1.0, t / 0.3)
    if t < 0.75:
        h = int(24 * grow)
        fade = 0 if t < 0.5 else 1
        for dy in range(h):
            y = int(ground) - dy
            for dx in range(-4, 5):
                edge = abs(dx)
                if edge <= 1: l = 3
                elif edge <= 3: l = 2 if (dy + int(t * 40)) % 4 else 3
                else: l = 1 if (dy + dx) % 2 == 0 else 0
                l = max(0, l - fade)
                if l and Y0 <= y: lv[(cx + dx, y)] = l
        # chevrons rushing up inside the beam
        for k in range(3):
            yy = int(ground - ((t * 60 + k * 8) % 24))
            if yy > ground - h:
                for dx in (-2, -1, 0, 1, 2):
                    lv[(cx + dx, yy + abs(dx))] = 1 if fade else 3
    # ring burst
    if 0.25 <= t < 0.7:
        r = (t - 0.25) / 0.45 * 30
        def ring(c):
            c.set_line_width(1.1)
            c.save(); c.translate(cx, ground - 3); c.scale(1.0, 0.35)
            c.arc(0, 0, r, 0, 2 * math.pi); c.restore(); c.stroke()
        merge(lv, raster(ring), top=3 if r < 18 else 2)
    # sparkles
    rnd = random.Random(3)
    for i in range(18):
        x0, y0, ph = rnd.uniform(4, 58), rnd.uniform(-2, 18), rnd.random()
        if t < 0.3 + ph * 0.2: continue
        y = y0 + (t - 0.3) * 30
        tw = int(t * 30 + i) % 3
        if tw and Y0 + y < ground:
            x, yy = X0 + int(x0), Y0 + int(y)
            lv[(x, yy)] = 3 if tw == 1 else 2
            if tw == 1:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): lv.setdefault((x + dx, yy + dy), 1)
    # text
    if t >= 0.35 and not (t < 0.55 and int(t * 20) % 2):
        put_text(lv, "LEVEL UP", X0 + 7, Y0 + 1, 3)
    for x in range(X0, X0 + W):
        for y in range(int(ground) + 1, Y0 + H):
            lvl = 2 if y - ground < 1.5 else (1 if (x + y) % 3 == 0 else 0)
            if lvl: lv.setdefault((x, y), lvl)
    return lv

if __name__ == "__main__":
    # preview strip of frames
    from radio import draw_lcd, PITCH
    import sys
    for name, fn, n in (("bobber", bobber, 32), ("campfire", campfire, 24), ("levelup", levelup, 30)):
        frames = []
        for i in range(0, n, max(1, n // 6)):
            s = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(64 * PITCH) + 28, int(DH * PITCH) + 28)
            c = cairo.Context(s)
            draw_lcd(c, 14, 14, fn(i / n))
            frames.append(s)
        W2 = sum(f.get_width() for f in frames)
        out = cairo.ImageSurface(cairo.FORMAT_ARGB32, W2, frames[0].get_height())
        c = cairo.Context(out); x = 0
        for f in frames:
            c.set_source_surface(f, x, 0); c.paint(); x += f.get_width()
        out.write_to_png(f"/tmp/anim_{name}.png")
