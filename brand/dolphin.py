import cairocffi as cairo, math

# Original leaping dolphin (side view), unit space ~32 wide. Body is bent along an arc.
SEGS = [
 ('M', (3.0,12.3)),
 ('C', (4.2,11.7),(5.2,11.3),(6.4,11.1)),
 ('C', (8.4,8.6),(11.8,7.4),(15.2,7.6)),
 ('C', (16.6,6.6),(18.0,4.8),(20.0,3.6)),
 ('C', (19.4,5.2),(19.4,6.8),(20.4,8.2)),
 ('C', (23.8,8.8),(26.8,10.2),(29.0,11.6)),
 ('C', (29.8,10.4),(31.0,9.6),(32.2,9.2)),
 ('C', (31.6,10.4),(31.0,11.4),(30.8,12.2)),
 ('C', (31.2,13.0),(32.0,14.0),(32.6,15.0)),
 ('C', (31.2,14.6),(30.0,13.8),(29.0,13.0)),
 ('C', (25.6,13.6),(21.6,14.4),(17.6,14.6)),
 ('C', (16.6,15.8),(15.6,17.0),(14.2,17.8)),
 ('C', (14.4,16.6),(14.4,15.4),(14.0,14.6)),
 ('C', (10.8,14.6),(7.4,13.8),(4.6,13.1)),
 ('C', (4.0,12.9),(3.4,12.7),(3.0,12.3)),
]
EYE = (7.9, 10.9)

def bend(p, k):
    x, y = p
    return (x, y + k * (x - 17.0) ** 2)

def dolphin_path(ctx, s=1.0, ox=0.0, oy=0.0, k=0.018, rot=0.0):
    cx, cy = 17.0, 11.0
    def T(p):
        x, y = bend(p, k)
        x, y = x - cx, y - cy
        c, si = math.cos(rot), math.sin(rot)
        x, y = x * c - y * si, x * si + y * c
        return (ox + (x + cx) * s, oy + (y + cy) * s)
    for seg in SEGS:
        if seg[0] == 'M':
            ctx.move_to(*T(seg[1]))
        else:
            a, b, d = (T(q) for q in seg[1:])
            ctx.curve_to(*a, *b, *d)
    ctx.close_path()
    return T(EYE)

if __name__ == "__main__":
    S = 24
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, 36*S, 26*S); c = cairo.Context(surf)
    c.set_source_rgb(.03,.08,.12); c.paint()
    eye = dolphin_path(c, S, S, 2*S, rot=0.2)
    c.set_source_rgb(.5,.9,1); c.fill()
    c.arc(eye[0], eye[1], 0.5*S, 0, 7); c.set_source_rgb(.03,.08,.12); c.fill()
    surf.write_to_png('dolphin_shape.png')
