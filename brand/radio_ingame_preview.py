"""Put the generated radio layers together the way Radio.lua does, to check the layout.
python3 radio_ingame_preview.py [body] [presets]  ->  radio_ingame.png"""
import math, re, sys, pathlib
from PIL import Image, ImageDraw, ImageFont, ImageChops

ROOT = pathlib.Path(__file__).resolve().parent.parent
MEDIA = ROOT / "addon/Azeradioth/Media/Radio"
data = (ROOT / "addon/Azeradioth/RadioData.lua").read_text()

def num(pattern, text=data):
    return float(re.search(pattern, text).group(1))

PITCH = num(r"pitch = ([\d.]+)")

def variant(v):
    block = re.search(v + r" = \{(.*?)\n\t\},", data, re.S).group(1)
    knob = [float(x) for x in re.search(r"knob = \{ x = ([\d.]+), y = ([\d.]+), r = ([\d.]+), ring = ([\d.]+)", block).groups()]
    lcd = [float(x) for x in re.search(r"lcd = \{ x = ([\d.]+), y = ([\d.]+)", block).groups()]
    rects = lambda key: [[float(n) for n in r.split(",")] for r in re.findall(r"\{ ([\d., ]+) \}", re.search(key + r" = \{(.*)\},", block).group(1))]
    w, h = int(num(r"w = (\d+)", block)), int(num(r"h = (\d+)", block))
    return dict(w=w, h=h, knob=knob, lcd=lcd, buttons=rects("buttons"), presets=rects("presets"))

def load(name):
    im = Image.open(MEDIA / f"{name}.tga").convert("RGBA")
    m = re.search(name + r" = \{ ([\d.]+), ([\d.]+) \}", data)
    if m:
        im = im.crop((0, 0, round(float(m.group(1)) * im.width), round(float(m.group(2)) * im.height)))
    return im

def tint(im, rgb):
    r, g, b, a = im.split()
    return Image.merge("RGBA", [ch.point(lambda v, k=k: int(v * k)) for ch, k in zip((r, g, b), rgb)] + [a])

def compose(body="midnight", presets=False, volume=0.64, pos=0.45, title="SEAFARER", artist="SILVER SEA BAND",
            label="SPOTIFY", frame=None, ctx=2):
    v = variant("p" if presets else "n")
    bodies = dict(re.findall(r'id = "(\w+)".*?color = \{ ([\d., ]+) \}', data))
    col = [float(x) for x in bodies[body].split(",")]
    out = Image.new("RGBA", (v['w'], v['h']), (0, 0, 0, 0))
    b = load(f"body_{'p' if presets else 'n'}").resize((v['w'], v['h']), Image.LANCZOS)
    out.alpha_composite(tint(b, col))
    out.alpha_composite(load(f"face_{'p' if presets else 'n'}"))
    add = Image.new("RGBA", out.size, (0, 0, 0, 0))
    led = load("led")
    kx, ky, kr, ring = v['knob']
    n = 27
    for i in range(n):
        a = math.radians(135 + 270 * i / (n - 1))
        lit = i / (n - 1) <= volume
        s = int(ring * 0.22)
        L = tint(led.resize((s, s)), (0.35, 0.69, 1.0) if lit else (0.10, 0.25, 0.45))
        add.alpha_composite(L, (int(kx + math.cos(a) * ring - s / 2), int(ky + math.sin(a) * ring - s / 2)))
    a = math.radians(135 + 270 * volume)
    s = int(kr * 0.22)
    add.alpha_composite(tint(led.resize((s, s)), (0.23, 0.6, 1.0)), (int(kx + math.cos(a) * (kr - 12 * 0.69) - s / 2), int(ky + math.sin(a) * (kr - 12 * 0.69) - s / 2)))
    lit = load("btn_lit")
    x, y, w, h = v['buttons'][1]
    gl = num(r"glow = ([\d.]+)")
    out.alpha_composite(lit, (int(x - gl), int(y - gl)))
    if presets:
        pl = load("preset_lit")
        x, y, w, h = v['presets'][ctx]
        out.alpha_composite(pl, (int(x - gl), int(y - gl)))
    # display
    ox, oy = v['lcd']
    dot = load("dot")
    COL = {1: (0x1f, 0x6f, 0x90), 2: (0x4f, 0xbf, 0xe3), 3: (0xb8, 0xf4, 0xff)}
    if frame:
        ds = int(PITCH * 2)
        for (dx, dy), l in frame.items():
            d = tint(dot.resize((ds, ds)), [c / 255 for c in COL[l]])
            cx, cy = ox + (dx + 0.39) * PITCH, oy + (dy + 0.39) * PITCH
            add.alpha_composite(d, (int(cx - ds / 2), int(cy - ds / 2)))
    font = lambda k: ImageFont.truetype(str(MEDIA / "lcd.ttf"), int(round(8 * PITCH * k)))
    def text(s, col, dx, dy, k=1, clip=None):
        layer = Image.new("RGBA", add.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).text((ox + dx * PITCH, oy + (dy - k) * PITCH), s, font=font(k), fill=COL[col] + (255,), anchor="la")
        if clip:
            layer = layer.crop((0, 0, int(ox + clip * PITCH), add.height))
        add.alpha_composite(layer, (0, 0))
    text(label[:12], 3, 0, 0, clip=72)
    text("RND", 3, 76, 0)
    text("2:14", 2, 116, 0)
    text("TA", 3, 149, 0)
    text(title, 3, 63, 12, 2, clip=160)
    text(artist, 2, 63, 30, clip=160)
    bar = load("bar")
    bw = int((160 - 63) * PITCH)
    bar = bar.resize((bw, int(2 * PITCH)))
    bar = bar.crop((0, 0, int(bw * pos), bar.height))
    add.alpha_composite(bar, (int(ox + 63 * PITCH), int(oy + 41 * PITCH)))
    out = Image.alpha_composite(out, add)
    return out

if __name__ == "__main__":
    sys.path.insert(0, str(pathlib.Path(__file__).parent))
    import radio
    fr = radio.dolphin_levels(0.45)
    imgs = [compose(frame=fr), compose("crimson", True, frame=fr, volume=0.3, title="Elwynn Nights",
                                       artist="Golden Lute", label="APPLE MUSIC"),
            compose("silver", False, frame=fr, volume=0.9)]
    W = max(i.width for i in imgs); H = sum(i.height + 10 for i in imgs)
    bg = Image.new("RGBA", (W + 20, H + 10), (40, 44, 52, 255))
    y = 10
    for i in imgs:
        bg.alpha_composite(i, (10, y)); y += i.height + 10
    bg.convert("RGB").save(pathlib.Path(__file__).parent / "radio_ingame.png")
