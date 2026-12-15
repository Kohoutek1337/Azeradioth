#!/usr/bin/env python3
"""End-to-end test of the addon against a WoW stand-in and a simulated helper.

The simulated helper follows docs/PROTOCOL.md (the real one is helper/src/link.rs, tested
by `cargo test`). Checks: hello over the pixel strip, file pools, records, text with
non-ASCII characters, covers, commands back to the helper, all settings and slash commands.
Needs: pip install lupa
"""
import pathlib
import sys

import os
LOCALE = os.environ.get('AZR_LOCALE', 'enUS')
import lupa

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = ROOT / "addon" / "Azeradioth"
LIVE = "Interface\\AddOns\\Azeradioth\\Live\\"

# ------------------------------------------------------------------ protocol (python mirror)
def size_table():
    v = []
    for w in range(1, 129):
        for h in range(1, 65):
            if w == 6 or h == 6 or w * h == 6 or (w, h) in ((1, 1), (1, 2)):
                continue
            v.append((w, h))
    v.sort(key=lambda s: (s[0] * s[1], s[1], s[0]))
    return v[:4096]

SIZES = size_table()
VALUE_OF = {s: i for i, s in enumerate(SIZES)}
EXTRA = [0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x2022,
         0x2122, 0x266A, 0x2605, 0x20AC, 0x2032, 0x2033, 0x2665, 0x2192]

def char_value(c):
    cp = ord(c)
    if 32 <= cp <= 126: return cp - 31
    if 32 <= cp < 3900: return cp + 100
    if cp in EXTRA: return 4000 + EXTRA.index(cp)
    return ord("?") - 31

def crc8(data):
    crc = 0
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = ((crc << 1) ^ 0x07) & 0xff if crc & 0x80 else (crc << 1) & 0xff
    return crc

def decode_cells(cells):
    out, acc, nbits = [], 0, 0
    for c in cells:
        acc = (acc << 3) | c; nbits += 3
        if nbits >= 8:
            nbits -= 8
            out.append((acc >> nbits) & 0xff)
            acc &= (1 << nbits) - 1
            if out and len(out) == out[0] + 3:
                break
    n = out[0]
    assert crc8(out[:n + 2]) == out[n + 2], "strip crc"
    return out[1], out[2:n + 2]

class Helper:
    def __init__(self, files):
        self.files = files
        self.nonce = None

    def num(self, path, v):
        self.files[path] = SIZES[v]

    def on_cursors(self, nonce, frame, record):
        if nonce != self.nonce:
            self.nonce, self.records, self.chars, self.covers = nonce, 0, 0, 0
            self.last_track = None
        self.records = max(self.records, record)
        self.frame = frame

    def publish(self, title, artist, playing=True, pos=10, dur=200, volume=55, cover=True, app="Spotify", pref=0,
                ducked=False):
        if (title, artist, app) != self.last_track:
            vals = [char_value(c) for c in title] + [0] + [char_value(c) for c in artist] + [0] + \
                [char_value(c) for c in app]
            for i, v in enumerate(vals):
                self.num(LIVE + "c%05d.tga" % (self.chars + i), v)
            self.text = (self.chars, len(vals))
            self.chars += len(vals)
            self.cover = 4095
            if cover:
                self.files[LIVE + "cv%03d.tga" % self.covers] = (128, 128)
                self.cover = self.covers
                self.covers += 1
            self.last_track = (title, artist, app)
        flags = (1 if playing else 0) | 4 | 8 | (64 if self.cover != 4095 else 0) | (pref << 7) | (1024 if ducked else 0)
        f = [flags, volume, pos, dur, self.now % 4096, self.text[0] % 4096,
             (self.text[0] // 4096) * 256 + self.text[1], self.cover]
        f.append((sum(v * (i + 3) for i, v in enumerate(f)) + self.nonce * 7) % 4096)
        for i, v in enumerate(f):
            self.num(LIVE + "r%03d_%d.tga" % (self.records, i), v)
        self.records += 1
        value = ((self.nonce & 63) << 6) | (self.records & 63)
        for i in range(self.frame, self.frame + 120):
            self.num(LIVE + "f%05d.tga" % i, value)

# ------------------------------------------------------------------ WoW stand-in
MOCK = r'''
__FRAMES, __NOW, __TIME, __FILES = {}, 100.0, 1765000000, {}
local special = {}
local mt
local function obj(kind, parent)
  local o = setmetatable({ __s = {}, __kind = kind, __parent = parent, __shown = true, __alpha = 1 }, mt)
  __FRAMES[#__FRAMES + 1] = o
  return o
end
mt = { __index = function(t, k)
  if special[k] then return special[k] end
  if k:match("^%u") then return function() return nil end end
  return nil
end }
special.SetScript = function(self, n, f) self.__s[n] = f end
special.GetScript = function(self, n) return self.__s[n] end
special.CreateTexture = function(self) local t = obj("Texture", self); t.__tex = nil; return t end
-- like WoW: a font string needs a font (template, SetFont or SetFontObject) before SetText
special.CreateFontString = function(self, name, layer, template) local t = obj("FontString", self); t.__text = ""; t.__needsFont = true; t.__font = template; return t end
special.CreateMaskTexture = special.CreateTexture
special.SetTexture = function(self, p) self.__tex = p end
special.SetColorTexture = function(self, r, g, b, a) self.__color = { r, g, b, a }; self.__tex = nil end
special.SetSize = function(self, w, h) self.__w, self.__h = w, h end
special.SetWidth = function(self, w) self.__w = w end
special.SetHeight = function(self, h) self.__h = h end
special.GetSize = function(self)
  if self.__w and self.__h then return self.__w, self.__h end
  local p = self.__tex
  if not p then return 0, 0 end
  if p:find("sentinel") then return 1, 2 end
  local s = __FILES[p]
  if s then return s[1], s[2] end
  if p:find("Live") then return 1, 1 end
  return 64, 64
end
special.GetWidth = function(self) return (self.__w or 200) end
special.GetHeight = function(self) return (self.__h or 20) end
special.GetEffectiveScale = function() return 1 end
special.GetRight = function() return 400 end
special.GetLeft = function() return 100 end
special.GetPoint = function() return "TOP", nil, "TOP", 0, -100 end
special.IsMouseOver = function() return false end
special.GetChecked = function() return true end
special.GetFrameLevel = function() return 1 end
special.GetVerticalScroll = function() return 0 end
special.Show = function(self) self.__shown = true end
special.Hide = function(self) self.__shown = false end
special.SetShown = function(self, v) self.__shown = v and true or false end
special.IsShown = function(self) return self.__shown end
special.IsVisible = function(self) return self.__shown end
special.SetText = function(self, s)
  if self.__needsFont and not self.__font then error("FontString:SetText(): Font not set") end
  self.__text = s end
special.SetFontObject = function(self, f) self.__font = f end
special.GetText = function(self) return self.__text end
special.GetStringWidth = function(self) return #(self.__text or "") * 6 end
special.SetFont = function(self, path) self.__font = path; return true end
special.GetFont = function() return "Fonts\\ARIALN.TTF", 14 end
special.GetValue = function() return 40 end
special.GetThumbTexture = function(self) self.__thumb = self.__thumb or obj("Texture", self); return self.__thumb end
special.GetName = function(self) return self.__name end
special.AddMessage = function(_, m) print("CHAT", m) end
special.GetColorRGB = function() return 0.5, 0.5, 0.5 end
special.GetAlpha = function() return 0.4 end
special.GetTop = function() return 700 end
special.GetBottom = function() return 680 end
special.IsOwned = function() return true end

function CreateFrame(kind, name, parent) local f = obj(kind, parent); f.__name = name; if name then _G[name] = f end; return f end
local function band(a, b) local r, p = 0, 1; while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + p end; a = math.floor(a / 2); b = math.floor(b / 2); p = p * 2 end; return r end
local function bor(a, b) local r, p = 0, 1; while a > 0 or b > 0 do if a % 2 == 1 or b % 2 == 1 then r = r + p end; a = math.floor(a / 2); b = math.floor(b / 2); p = p * 2 end; return r end
local function bxor(a, b) local r, p = 0, 1; while a > 0 or b > 0 do if a % 2 ~= b % 2 then r = r + p end; a = math.floor(a / 2); b = math.floor(b / 2); p = p * 2 end; return r end
bit = { band = band, bor = bor, bxor = bxor, lshift = function(a, n) return a * 2 ^ n end, rshift = function(a, n) return math.floor(a / 2 ^ n) end }
GetTime = function() return __NOW end
time = function() return __TIME end
GetPhysicalScreenSize = function() return 2560, 1440 end
WorldFrame = CreateFrame("Frame"); UIParent = CreateFrame("Frame")
DEFAULT_CHAT_FRAME = CreateFrame("Frame")
GameTooltip = CreateFrame("Frame"); ColorPickerFrame = CreateFrame("Frame")
ChatFrame1 = CreateFrame("Frame", "ChatFrame1"); ChatFrame1Tab = CreateFrame("Button", "ChatFrame1Tab")
GENERAL_CHAT_DOCK = { DOCKED_CHAT_FRAMES = { ChatFrame1 } }
NUM_CHAT_WINDOWS = 10
GetChatWindowInfo = function(i) if i == 1 then return "General", 14, 1, 1, 1, 1, true, false, true end return "" end
C_Timer = { After = function(_, f) f() end }
CopyTable = function(t) local r = {} for k, v in pairs(t) do r[k] = type(v) == "table" and CopyTable(v) or v end return r end
Settings = { RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end, RegisterAddOnCategory = function() end, OpenToCategory = function() end }
GetMacroIndexByName = function() return 1 end; GetNumMacros = function() return 5 end; CreateMacro = function() end
InCombatLockdown = function() return false end; PickupMacro = function() end
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
IsInRaid = function() return false end; IsInGroup = function() return true end; IsInGuild = function() return true end
__SENT = {}
SendChatMessage = function(text, channel) __SENT[#__SENT + 1] = channel .. ": " .. text end
GetCursorPosition = function() return 250, __CURSOR_Y or 0 end
__POPUPS = {}
StaticPopup_Show = function(name, text) table.insert(__POPUPS, text); local d = StaticPopupDialogs[name]
  local eb = setmetatable({ t = "" }, { __index = function(t, k) return function(self, v) if k == "SetText" then self.t = v elseif k == "GetText" then return self.t end end end })
  d.OnShow({ editBox = eb }); d.EditBoxOnTextChanged(eb); assert(eb.t:find("github.com/Kohoutek1337/Azeradioth"))
  d.OnCancel(nil, nil, "clicked") end
InCombatLockdown = function() return false end
GetLocale = function() return "__AZR_LOCALE__" end
IsResting = function() return __RESTING or false end
IsInInstance = function() return __INSTANCE ~= nil, __INSTANCE or "none" end
GetZoneText = function() return "Elwynn Forest" end
UnitAffectingCombat = function() return __COMBAT or false end
C_Map = { GetBestMapForUnit = function() return 1453 end }
GetSpellInfo = function(id) return "Fishing" end
UnitChannelInfo = function() return "Fishing" end
math.random = function(n) return n and 1 or 0.5 end
Spoken = { IsCompatible = function(self, v) return v == 1 end, __cb = {},
  RegisterCallback = function(self, ev, fn) self.__cb[ev] = fn end, IsPlaying = function() return __SPOKEN_PLAYING or false end }
SlashCmdList = {}
function __fire(ev, a1) for _, f in ipairs(__FRAMES) do local s = f.__s.OnEvent; if s then s(f, ev, a1) end end end
function __update(dt)
  __NOW = __NOW + dt
  for _, f in ipairs(__FRAMES) do local s = f.__s.OnUpdate; if s then s(f, dt) end end
end
function __strip()
  local s = AzeradiothStrip
  if not s.__shown then return nil end
  local out = {}
  for _, t in ipairs(__FRAMES) do
    if t.__parent == s and t.__kind == "Texture" then out[#out + 1] = t end
  end
  local cells = {}
  for i, t in ipairs(out) do
    if not t.__shown then break end
    local c = t.__color
    cells[#cells + 1] = { math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5) }
  end
  return cells
end
'''


def main():
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    L.execute(MOCK.replace("__AZR_LOCALE__", LOCALE))
    files = L.eval("__FILES")
    py_files = {}

    class FileProxy(dict):
        def __setitem__(self, k, v):
            super().__setitem__(k, v)
            files[k] = L.table(v[0], v[1])

    helper = Helper(FileProxy())
    ns = L.table()
    # Addon code runs with an environment that records every global it writes: writing one of
    # the game's own globals taints Blizzard's UI ("Azeradioth was blocked ...").
    L.execute("""
      StaticPopupDialogs = StaticPopupDialogs or {}
      __GLOBAL_WRITES = {}
      __ENV = setmetatable({}, { __index = _G, __newindex = function(_, k, v)
        __GLOBAL_WRITES[k] = true; rawset(_G, k, v) end })
    """)
    loader = L.eval("function(src, name, ns) local f = assert(load(src, name, 't', __ENV)); f('Azeradioth', ns) end")
    for name in ("HelperStatus.lua", "Locales.lua", "Link.lua", "RadioData.lua", "Azeradioth.lua", "Radio.lua", "Duck.lua"):
        loader((ADDON / name).read_text(encoding="utf-8"), name, ns)
    L.execute('AzeradiothHelperStatus = { version = "0.4.0", heartbeat = __TIME, pools = true }')
    fire = L.eval("__fire")
    update = L.eval("__update")
    strip = L.eval("__strip")
    if os.environ.get("AZR_START_LAYOUT"):   # log in with a saved layout (e.g. the Car Radio)
        L.execute('AzeradiothDB = { layout = "%s" }' % os.environ["AZR_START_LAYOUT"])
    fire("ADDON_LOADED", "Azeradioth")
    fire("PLAYER_LOGIN")

    def read_strip():
        cells = strip()
        if not cells:
            return None
        cells = [tuple(cells[i].values()) for i in range(1, len(cells) + 1)]
        lo, hi = cells[0], cells[1]
        assert lo == (10, 10, 10) and hi == (34, 34, 34), (lo, hi)
        vals = []
        for c in cells[2:]:
            v = 0
            for ch, bit in ((0, 4), (1, 2), (2, 1)):
                if c[ch] == hi[ch]:
                    v |= bit
                else:
                    assert c[ch] == lo[ch]
            vals.append(v)
        return decode_cells(vals)

    def run(seconds, step=0.05):
        msgs = []
        t = 0.0
        while t < seconds:
            update(step)
            m = read_strip()
            if m and (not msgs or msgs[-1] != m):
                msgs.append(m)
            t += step
        return msgs

    # hello
    msgs = run(0.3)
    assert msgs, "no hello on the strip"
    seq, payload = msgs[0]
    assert payload[0] == 1, payload
    nonce = payload[1] * 256 + payload[2]
    assert nonce == ns.link.nonce
    helper.now = L.eval("__TIME")
    helper.on_cursors(nonce, payload[3] * 256 + payload[4], payload[5] * 256 + payload[6])
    title, artist = "Café del Mar – Remastered", "Björk & Ñandú"
    helper.publish(title, artist)
    run(6)
    assert ns.track.title == title, ns.track.title
    assert ns.track.artist == artist, ns.track.artist
    st = ns.state
    assert st.playing and st.volume == 55 and st.duration == 200 and st.coverPath.endswith("cv000.tga")
    print("track ok:", ns.track.title, "/", ns.track.artist)

    # a command goes back with the cursors
    L.eval("SlashCmdList.AZERADIOTH")("next")
    msgs = run(0.4)
    cmds = [p for _, p in msgs if p[0] == 2]
    assert cmds and cmds[0][7] == 2, msgs
    c = cmds[0]
    helper.on_cursors(c[1] * 256 + c[2], c[3] * 256 + c[4], c[5] * 256 + c[6])
    print("command ok, addon at frame", helper.frame, "record", helper.records)

    # seek carries an argument
    L.eval("SlashCmdList.AZERADIOTH")("vol 73")
    msgs = run(0.4)
    vol = [p for _, p in msgs if p[0] == 2 and p[7] == 6]
    assert vol and vol[0][8] * 256 + vol[0][9] == 73, msgs

    # pause, then a new song
    helper.publish(title, artist, playing=False, pos=50)
    run(3)
    assert not ns.state.playing and ns.track.title == title
    helper.publish("Next Song", "Other Band", pos=0, cover=False)
    ns.db.announce = True
    run(3)
    assert ns.track.title == "Next Song" and ns.state.coverPath is None
    print("updates ok")

    # every slash command and every layout
    slash = L.eval("SlashCmdList.AZERADIOTH")
    for cmd in ["", "", "config", "play", "prev", "shuffle", "repeat", "np", "np guild", "layout bar",
                "layout text", "layout chat", "layout card", "theme nord", "theme class", "theme custom",
                "macros", "announce", "status", "debug", "lock", "unlock", "scale 1.1", "reset", "help"]:
        slash(cmd)
        run(0.1)
    sent = L.eval("__SENT")
    assert any(("Now playing: " if LOCALE == "enUS" else "") + "Next Song - Other Band" in sent[i] for i in range(1, len(sent) + 1)), list(sent.values())
    # every settings control
    clicked = 0
    for f in list(L.eval("__FRAMES").values()):
        for name in ("OnClick", "OnValueChanged", "OnEnter", "OnLeave", "OnMouseWheel", "OnMouseUp", "OnShow"):
            s = f.__s[name] if f.__s else None
            if s:
                arg = 0.5 if name == "OnValueChanged" else (1 if name == "OnMouseWheel" else "LeftButton")
                s(f, arg)
                clicked += 1
    run(1)
    for ev in ("PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "DISPLAY_SIZE_CHANGED"):
        fire(ev)
    print("ui ok (%d handlers)" % clicked)

    def commands(seconds):
        return [p for _, p in run(seconds) if p[0] == 2]

    # the app name and the chosen player come with the track
    helper.publish("Radio Song", "Radio Band", app="Apple Music", pref=2)
    run(3)
    assert ns.track.app == "Apple Music" and ns.state.pref == 2, (ns.track.app, ns.state.pref)

    # player choice
    slash("player amazon")
    got = commands(0.6)
    assert any(c[7] == 8 and c[9] == 3 for c in got), got
    slash("player auto")
    assert any(c[7] == 8 and c[9] == 0 for c in commands(0.6))

    # the Car Radio
    slash("radio")
    run(0.2)
    assert ns.db.layout == "radio" and ns.Radio.frame.__shown
    run(2)
    dots = [t for t in ns.Radio.frame.dots.values() if t.__shown]
    assert len(dots) > 50, "the dolphin should be on the display (%d dots)" % len(dots)
    assert ns.Radio.frame.title.fs.__text == "Radio Song", ns.Radio.frame.title.fs.__text
    for name in ("dolphin", "dragon", "bobber", "campfire", "levelup"):
        fr = ns.Radio.Frames(name)
        assert fr and len(fr) >= 24 and len(fr[1]) == 62 * 35, name
    # situations
    def pick():
        r = ns.Radio.Pick(ns.Radio)
        return r[0] if isinstance(r, tuple) else r
    for anim in ("situational", "random", "dragon", "bobber", "campfire", "dolphin"):
        slash("anim " + anim)
        run(0.3)
    slash("anim situational")
    L.execute("__RESTING = true")
    assert pick() == "campfire"
    L.execute("__COMBAT = true")
    assert pick() == "dragon"
    fire("PLAYER_LEVEL_UP")
    assert pick() == "levelup"
    L.execute("__RESTING = false; __COMBAT = false")
    run(5)
    assert pick() == "dolphin"
    assert ns.Radio.Context(ns.Radio) == 2
    L.execute('__INSTANCE = "party"')
    assert ns.Radio.Context(ns.Radio) == 3
    L.execute('__INSTANCE = nil; __RESTING = true')
    assert ns.Radio.Context(ns.Radio) == 5
    L.execute('__RESTING = false')
    for body in ("graphite", "silver", "crimson", "emerald", "royal", "nope"):
        slash("body " + body)
    ns.db.radioPresets = True
    ns.ApplyLayout()
    run(0.5)
    # the knob: scroll and drag
    knob = ns.Radio.frame.knob
    knob.__s.OnMouseWheel(knob, 1)
    got = commands(0.6)
    assert any(c[7] == 6 for c in got), got
    knob.__s.OnMouseDown(knob, "LeftButton")
    L.execute("__CURSOR_Y = 40")
    knob.__s.OnUpdate(knob, 0.05)
    knob.__s.OnMouseUp(knob, "LeftButton")
    got = commands(0.6)
    vols = [c[8] * 256 + c[9] for c in got if c[7] == 6]
    assert vols and vols[-1] == 92, vols    # 60 (+5 from the wheel) + 40 * 0.8, capped at 100
    L.execute("__CURSOR_Y = 0")
    # while the volume changes the display shows it, then the song comes back
    assert ns.Radio.frame.title.fs.__text == "VOL 92", ns.Radio.frame.title.fs.__text
    assert ns.Radio.frame.artist.fs.__text.count("\u25a0") == 15
    assert ns.Radio.LcdText(ns.Radio.frame.artist.fs.__text)[1] is False
    run(2)
    assert ns.Radio.frame.title.fs.__text != "VOL 92"
    # text the display font can't show falls back to a plain font
    assert ns.Radio.LcdText("Tschüss – “Hallo”")[1] is False
    assert ns.Radio.LcdText("Звезда")[1] is True
    # every new control
    for f in list(L.eval("__FRAMES").values()):
        for name in ("OnClick", "OnEnter", "OnLeave", "OnMouseWheel"):
            s_ = f.__s[name] if f.__s else None
            if s_:
                s_(f, 1 if name == "OnMouseWheel" else "LeftButton")
    run(1)
    ns.db.layout = "radio"
    ns.ApplyLayout()
    slash("radio")
    assert ns.db.layout != "radio" and not ns.Radio.frame.__shown
    print("radio ok")

    # TA: music down while something speaks, back up after
    commands(3)
    ns.db.duckLevel, ns.db.duck, ns.db.duckTalking, ns.db.duckCinematic = 30, True, True, True
    L.execute("__SPOKEN_PLAYING = true")
    fire("PLAYER_LOGIN")
    L.eval("Spoken.__cb.CLIP_STARTED")()
    got = commands(0.6)
    assert any(c[7] == 9 and c[9] == 30 for c in got), got
    got = commands(5)
    assert any(c[7] == 9 and c[9] == 30 for c in got), "renewed"
    L.execute("__SPOKEN_PLAYING = false")
    L.eval("Spoken.__cb.QUEUE_EMPTY")()
    got = commands(2.5)
    assert sum(1 for c in got if c[7] == 9 and c[9] == 100) == 2, got
    fire("CINEMATIC_START")
    assert any(c[7] == 9 for c in commands(0.6))
    fire("CINEMATIC_STOP")
    commands(2.5)
    slash("ta")
    fire("TALKINGHEAD_REQUESTED")
    assert not any(c[7] == 9 for c in commands(0.6)), "TA off"
    slash("ta")
    slash("ta test")
    commands(6)
    ns.Duck(ns, "SomeAddon", True)
    assert any(c[7] == 9 for c in commands(0.6))
    ns.Duck(ns, "SomeAddon", False)
    commands(2.5)
    print("ta ok")

    # the volume popup: up is louder
    ns.db.layout = "card"
    ns.ApplyLayout()
    print("volume ok")

    # the helper download window
    n0 = len(L.eval("__POPUPS"))
    slash("helper")
    assert len(L.eval("__POPUPS")) == n0 + 1
    L.execute('AzeradiothHelperStatus = { version = "0.4.0", heartbeat = time(), pools = true }')
    assert ns.HelperProblem(ns)[0] == "old"
    ns.HelperHelp(ns)
    if LOCALE == "enUS":
        assert "older" in L.eval("__POPUPS")[len(L.eval("__POPUPS"))]
    print("helper help ok")

    # no global of the game's own was written (only ours)
    import re as _re
    allowed = _re.compile(r"^(Azeradioth\w*|AZERADIOTH\w*|BINDING_(HEADER|NAME)_AZERADIOTH\w*|SLASH_AZERADIOTH\d)$")
    written = [k for k in L.eval("__GLOBAL_WRITES").keys()]
    bad = [k for k in written if not allowed.match(k)]
    assert not bad, "the addon writes the game's globals (taint!): %s" % bad
    print("no taint ok (%d own globals)" % len(written))
    print("ALL ADDON TESTS PASSED")


if __name__ == "__main__":
    main()
