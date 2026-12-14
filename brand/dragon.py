import cairocffi as cairo, math
import radio
from radio import DW, DH, SS

def dragon_path(c, s, ox, oy, flap):
    """Original little dragon, side view, facing left. flap in [-1, 1] (wings up..down)."""
    P = lambda x, y: (ox + x * s, oy + y * s)
    # body + neck + head
    c.move_to(*P(4, 13))                                  # snout
    c.curve_to(*P(5, 11.6), *P(7, 11), *P(8.5, 10.6))     # top of head
    c.line_to(*P(9.2, 8.6)); c.line_to(*P(10, 10.4))      # horn
    c.curve_to(*P(12, 10.6), *P(13, 12), *P(14, 13.2))    # neck back
    c.curve_to(*P(17, 12.4), *P(21, 12.6), *P(24, 13.6))  # back
    c.curve_to(*P(28, 14.6), *P(31, 13.2), *P(34, 10.8))  # tail up
    c.line_to(*P(36.2, 9.8)); c.line_to(*P(35.2, 12.0))   # tail tip (spade)
    c.line_to(*P(36.6, 12.8)); c.line_to(*P(34.4, 12.4))
    c.curve_to(*P(31.6, 15.6), *P(28, 17.4), *P(23.6, 17.2))  # tail underside
    c.curve_to(*P(20, 18.4), *P(16, 18), *P(13.6, 16.4))  # belly
    c.line_to(*P(14.2, 19.2)); c.line_to(*P(12.8, 19.4)); c.line_to(*P(12.6, 16.2))  # leg
    c.curve_to(*P(11, 15.4), *P(9.6, 14.6), *P(8.4, 14.4))    # chest/neck
    c.curve_to(*P(7, 14.6), *P(5.4, 14.2), *P(4, 13))     # jaw
    c.close_path()
    c.fill()
    # bat-like wing with three fingers; f > 0 wings up, f < 0 down
    f = flap
    sign = 1 if f >= 0 else -1
    f = max(abs(f), 0.25) * sign
    W = lambda x, dy: P(x, 12.8 - dy * f)
    c.move_to(*P(14.6, 13.4))
    c.line_to(*W(16.5, 8))        # wrist
    c.line_to(*W(12.0, 14))       # finger 1
    c.line_to(*W(17.2, 9.5))
    c.line_to(*W(18.6, 15))       # finger 2
    c.line_to(*W(20.4, 9))
    c.line_to(*W(24.8, 12))       # finger 3
    c.line_to(*W(22.6, 5.5))
    c.line_to(*P(23.4, 14.2))
    c.close_path()
    c.fill()

def dragon_levels(t, x0=0, y0=9, w=62, h=35):
    lv = {}
    m = cairo.ImageSurface(cairo.FORMAT_A8, DW * SS, DH * SS); c = cairo.Context(m)
    c.set_source_rgba(0, 0, 0, 1)
    flap = math.sin(t * 2 * math.pi * 3)              # three wing beats per pass
    px = x0 + w + 4 - t * (w + 46)                    # flies right -> left
    py = y0 + 6 + 2.2 * math.sin(t * 2 * math.pi * 3 + 1.2)
    dragon_path(c, 1.15 * SS, px * SS - 4 * 1.15 * SS, py * SS - 6 * 1.15 * SS, flap)
    m.flush(); d = bytes(m.get_data()); st = m.get_stride()
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            tot = 0
            for yy in range(y * SS, y * SS + SS, 2):
                row = yy * st
                tot += sum(d[row + x * SS: row + x * SS + SS: 2])
            cv = tot / ((SS // 2) ** 2 * 255)
            if cv > 0.45: lv[(x, y)] = 3
            elif cv > 0.15: lv[(x, y)] = 2
    # mountains (scrolling slowly) and a moon
    for x in range(x0, x0 + w):
        xx = x + t * 18
        ridge = y0 + h - 7 - 5 * abs(math.sin(xx * 0.11)) - 3 * abs(math.sin(xx * 0.27 + 1))
        for y in range(int(ridge), y0 + h):
            if (x, y) in lv: continue
            dd = y - ridge
            lv[(x, y)] = 2 if dd < 1 else (1 if (x + y) % 2 == 0 else 0)
    for dx in range(-3, 4):
        for dy in range(-3, 4):
            if dx * dx + dy * dy <= 9 and not ((dx - 1.5) ** 2 + (dy + 0.5) ** 2 <= 6):
                lv.setdefault((x0 + 50 + dx, y0 + 4 + dy), 2)
    for (sx, sy) in [(6, 2), (14, 6), (28, 1), (40, 9), (58, 13), (22, 12)]:
        if (int(t * 10) + sx) % 3: lv.setdefault((x0 + sx, y0 + sy), 1)
    return lv

def lcd_dragon(t, **kw):
    orig = radio.dolphin_levels
    radio.dolphin_levels = lambda tt: dragon_levels(tt)
    try:
        return radio.lcd(t, **kw)
    finally:
        radio.dolphin_levels = orig
