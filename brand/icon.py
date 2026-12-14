import cairocffi as cairo, math
from dolphin import dolphin_path

W = 512
def rrect(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x+w-r, y+r, r, -math.pi/2, 0); c.arc(x+w-r, y+h-r, r, 0, math.pi/2)
    c.arc(x+r, y+h-r, r, math.pi/2, math.pi); c.arc(x+r, y+r, r, math.pi, 1.5*math.pi)
    c.close_path()

def hexc(h, a=1.0):
    h = h.lstrip('#'); return (int(h[0:2],16)/255, int(h[2:4],16)/255, int(h[4:6],16)/255, a)

# ---- scene on a dot grid -------------------------------------------------
N = 34                       # dots per side
SS = 16                      # supersampling per cell for coverage
mask = cairo.ImageSurface(cairo.FORMAT_A8, N*SS, N*SS)
m = cairo.Context(mask)
eye = dolphin_path(m, s=0.93*SS, ox=0.6*SS, oy=3.2*SS, rot=0.2, k=0.018)
m.set_source_rgba(0,0,0,1); m.fill()
m.set_operator(cairo.OPERATOR_CLEAR); m.arc(eye[0], eye[1], 0.55*SS, 0, 7); m.fill()
mask.flush()
stride = mask.get_stride(); data = mask.get_data()
def coverage(cx, cy):
    tot = 0
    for yy in range(cy*SS, cy*SS+SS):
        row = yy*stride
        tot += sum(data[row+cx*SS: row+cx*SS+SS])
    return tot / (SS*SS*255)

levels = [[0]*N for _ in range(N)]           # 0 off, 1 dim, 2 mid, 3 bright
for y in range(N):
    for x in range(N):
        cv = coverage(x, y)
        if cv > 0.5: levels[y][x] = 3
        elif cv > 0.18: levels[y][x] = 2
# shading: belly edge a bit darker, eye off
body = [[levels[y][x] == 3 for x in range(N)] for y in range(N)]
for y in range(N - 1):
    for x in range(N):
        if body[y][x] and not body[y + 1][x] and y > 12:
            levels[y][x] = 2
ex, ey = int(eye[0] // SS), int(eye[1] // SS)
levels[ey][ex] = 0
# water: two rolling wave rows near the bottom
for x in range(N):
    crest = 26.5 + 1.4*math.sin(x*0.42 + 0.8) + 0.6*math.sin(x*0.9)
    for y in range(N):
        if y >= crest:
            d = y - crest
            lvl = 2 if d < 1.2 else (1 if d < 2.6 or (x + y) % 3 == 0 else 0)
            if (x*7 + y*3) % 11 == 0 and d > 2: lvl = 2      # glints
            levels[y][x] = max(levels[y][x], lvl)
# splash drops under the tail and a few stars
for (x, y, l) in [(27,22,2),(29,21,1),(25,23,1),(30,23,2),(28,24,1),(4,4,1),(9,2,2),(16,3,1),(23,1,1),(30,5,2),(2,9,1),(12,6,1)]:
    levels[y][x] = max(levels[y][x], l)

# ---- draw ----------------------------------------------------------------
surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, W)
c = cairo.Context(surf)

# base tile
rrect(c, 0, 0, W, W, 104)
g = cairo.LinearGradient(0, 0, 0, W); g.add_color_stop_rgba(0, *hexc('1a1f2e')); g.add_color_stop_rgba(1, *hexc('07090f'))
c.set_source(g); c.fill()

# silver faceplate bezel
B = 30
rrect(c, B, B, W-2*B, W-2*B, 78)
g = cairo.LinearGradient(0, B, 0, W-B)
for p, col in [(0,'e9edf2'),(0.18,'b9c0c9'),(0.5,'8b939e'),(0.82,'c6ccd4'),(1,'6c737d')]:
    g.add_color_stop_rgba(p, *hexc(col))
c.set_source(g); c.fill()
# inner dark frame
F = 50
rrect(c, F, F, W-2*F, W-2*F, 60); c.set_source_rgba(*hexc('0a0d14')); c.fill()
# blue edge light
rrect(c, F-3, F-3, W-2*F+6, W-2*F+6, 63); c.set_line_width(3)
c.set_source_rgba(*hexc('4aa8ff', 0.55)); c.stroke()

# LCD panel
L = 62; P = W - 2*L
rrect(c, L, L, P, P, 46)
g = cairo.RadialGradient(W/2, W*0.45, 20, W/2, W/2, P*0.75)
g.add_color_stop_rgba(0, *hexc('0b2a3a')); g.add_color_stop_rgba(1, *hexc('03111a'))
c.set_source(g); c.fill()

cell = P / (N + 2)
ox = L + cell; oy = L + cell
cols = {0: hexc('0e3446', 0.55), 1: hexc('2a7fa3'), 2: hexc('55c3e6'), 3: hexc('b4f3ff')}
dot = cell * 0.78

# glow layer
glow = cairo.ImageSurface(cairo.FORMAT_ARGB32, W//4, W//4)
gc = cairo.Context(glow); gc.scale(0.25, 0.25)
for y in range(N):
    for x in range(N):
        l = levels[y][x]
        if l >= 2:
            gc.set_source_rgba(*hexc('5fd6ff', 0.9 if l == 3 else 0.5))
            gc.rectangle(ox + x*cell - cell*0.4, oy + y*cell - cell*0.4, cell*1.8, cell*1.8); gc.fill()

c.save(); rrect(c, L, L, P, P, 46); c.clip()
for y in range(N):
    for x in range(N):
        rrect(c, ox + x*cell + (cell-dot)/2, oy + y*cell + (cell-dot)/2, dot, dot, dot*0.22)
        c.set_source_rgba(*cols[levels[y][x]]); c.fill()
# soft glow (blurred by up-scaling the small layer)
c.save(); c.scale(4, 4); pat = cairo.SurfacePattern(glow); pat.set_filter(cairo.FILTER_BEST)
c.set_source(pat); c.set_operator(cairo.OPERATOR_ADD); c.paint_with_alpha(0.35); c.restore()
# glass sheen
g = cairo.LinearGradient(L, L, L + P*0.7, L + P*0.7)
g.add_color_stop_rgba(0, 1, 1, 1, 0.13); g.add_color_stop_rgba(0.45, 1, 1, 1, 0.04); g.add_color_stop_rgba(0.46, 1, 1, 1, 0.0)
c.set_source(g); c.paint()
c.restore()

surf.write_to_png('azeradioth-icon-512.png')
