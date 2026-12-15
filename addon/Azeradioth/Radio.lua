-- Azeradioth Car Radio: an optional skin (layout "radio") with a dot-matrix display,
-- one volume knob with an LED ring, three slim transport buttons and optional station row.
-- Textures and the display animations come from RadioData.lua (brand/radio_assets.py).

local _, A = ...
local T = A.T
local R = {}
A.Radio = R

local MEDIA = "Interface\\AddOns\\Azeradioth\\Media\\Radio\\"
local FONT = MEDIA .. "lcd.ttf"
-- for titles our display font can't show (Cyrillic, Korean, Chinese, ...): the game's own font,
-- which in those clients has their letters
local FALLBACK = (GetLocale and GetLocale():match("^[kz][oh]") or GetLocale and GetLocale() == "ruRU")
	and (STANDARD_TEXT_FONT or "Fonts\\ARIALN.TTF") or "Fonts\\ARIALN.TTF"
local K = 0.5                               -- UI units per texture pixel
local floor, min, max, abs, sin, cos, rad = math.floor, math.min, math.max, math.abs, math.sin, math.cos, math.rad
local LEDS = 27
local FRAME_TIME = 0.09
local LEVEL = { { 0x1f / 255, 0x6f / 255, 0x90 / 255 }, { 0x4f / 255, 0xbf / 255, 0xe3 / 255 }, { 0xb8 / 255, 0xf4 / 255, 0xff / 255 } }
local LOOPS = { "dolphin", "dragon", "bobber", "campfire" }
R.ANIMS = {
	{ id = "dolphin",     name = T["Dolphin"] },
	{ id = "dragon",      name = T["Dragon"] },
	{ id = "bobber",      name = T["Fishing bobber"] },
	{ id = "campfire",    name = T["Campfire"] },
	{ id = "random",      name = T["Random (each song)"] },
	{ id = "situational", name = T["What you're doing"] },
}
R.PRESETS = { "PVP", "QUEST", "DUNGEON", "RAID", "CITY", "INN" }

local D, f, v              -- data, the radio frame, the current variant (D.n or D.p)
local p                    -- display dot pitch in UI units

local function db() return A.db end

-- the textures sit in power-of-two canvases; show only the picture
local function tex(t, name)
	t:SetTexture(MEDIA .. name .. ".tga")
	local tc = D.texcoord[name]
	if tc then t:SetTexCoord(0, tc[1], 0, tc[2]) end
end

---------------------------------------------------------------------------
-- Display text: our font knows Latin letters; anything else uses a plain font
---------------------------------------------------------------------------
local SWAP = {
	["\226\128\152"] = "'", ["\226\128\153"] = "'", ["\226\128\156"] = '"', ["\226\128\157"] = '"',
	["\226\128\162"] = "\194\183", ["\226\152\133"] = "*", ["\226\130\172"] = "E", ["\226\128\178"] = "'",
	["\226\128\179"] = '"', ["\226\153\165"] = "*", ["\226\134\146"] = ">", ["\226\132\162"] = "TM",
}
local function lcdText(s)
	s = (s or ""):gsub("\226[\128-\191][\128-\191]", function(c) return SWAP[c] end)
	-- what's left beyond Latin (and our three symbols) needs the plain font
	local probe = s:gsub("\226\153\170", ""):gsub("\226\128[\147\148\166]", ""):gsub("\226\150[\160\182]", "")
	return s, probe:find("[\198-\255]") ~= nil
end
R.LcdText = lcdText

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function lcdString(layer, size)
	local fs = f.lcd:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlightSmall")   -- a font even if ours fails to load
	fs:SetFont(FONT, size or 8 * p, "")
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	fs:SetShadowOffset(0, 0)
	return fs
end

-- a text at display dot (x, y); k = 2 for double height
local function place(fs, x, y, k, parent)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", parent or f.lcd, "TOPLEFT", x * p, -(y - (k or 1)) * p)
end

local function color(t, level, a)
	local c = LEVEL[level]
	if t.SetTextColor then t:SetTextColor(c[1], c[2], c[3], a or 1) else t:SetVertexColor(c[1], c[2], c[3], a or 1) end
end

local function Button(x, y, w, h, onClick, tip)
	local b = CreateFrame("Button", nil, f)
	b:SetSize(w, h)
	b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then Azeradioth_OpenSettings() else onClick() end
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(tip) == "function" and tip() or tip)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- One text line that can scroll inside a clipped window of the display.
local function Marquee(x, y, w, k)
	local clip = CreateFrame("Frame", nil, f)
	clip:SetClipsChildren(true)
	clip:SetPoint("TOPLEFT", f.lcd, "TOPLEFT", x * p, -(y - k) * p)
	clip:SetSize(w * p, (8 * k + 1) * p)
	local fs = clip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetWordWrap(false)
	fs:SetJustifyH("LEFT")
	fs:SetShadowOffset(0, 0)
	clip.fs, clip.k, clip.w = fs, k, w
	clip.offset, clip.wait = 0, 2
	fs:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
	return clip
end

local function SetMarquee(m, text, level)
	local s, plain = lcdText(text)
	if m.text == s and m.level == level then return end
	m.text, m.level = s, level
	if plain then
		if not m.fs:SetFont(FALLBACK, m.k == 2 and 11 * p or 7 * p, "") and STANDARD_TEXT_FONT then
			m.fs:SetFont(STANDARD_TEXT_FONT, m.k == 2 and 11 * p or 7 * p, "")
		end
	else
		m.fs:SetFont(FONT, 8 * p * m.k, "")
	end
	m.fs:SetText(s)
	color(m.fs, level)
	m.offset, m.wait = 0, 2
	m.fs:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 0)
end

-- like a car radio: hold, step left dot by dot, hold, start over
local function ScrollMarquee(m, elapsed)
	local over = m.fs:GetStringWidth() - m.w * p
	if over <= 1 then return end
	if m.wait > 0 then m.wait = m.wait - elapsed return end
	m.acc = (m.acc or 0) + elapsed
	if m.acc < 0.075 then return end
	m.acc = 0
	m.offset = m.offset + 1
	if m.offset * p * m.k > over + p then
		m.offset, m.wait = 0, 2.5
	elseif m.offset * p * m.k >= over then
		m.wait = 1.5
	end
	m.fs:SetPoint("TOPLEFT", m, "TOPLEFT", -m.offset * p * m.k, 0)
end

function R:Build(card)
	if f then return end
	D = A.RadioData
	p = D.pitch * K
	f = CreateFrame("Frame", nil, card)
	f:SetAllPoints(card)
	R.frame = f
	f.body = f:CreateTexture(nil, "BACKGROUND")
	f.body:SetAllPoints()
	f.face = f:CreateTexture(nil, "BORDER")
	f.face:SetAllPoints()
	f.lcd = CreateFrame("Frame", nil, f)
	f.lcd:SetSize(D.lcd.w * p, D.lcd.h * p)

	-- LED ring and knob marker
	f.leds = {}
	for i = 1, LEDS do
		local t = f:CreateTexture(nil, "ARTWORK")
		t:SetTexture(MEDIA .. "led.tga")
		t:SetBlendMode("ADD")
		f.leds[i] = t
	end
	f.marker = f:CreateTexture(nil, "ARTWORK", nil, 2)
	f.marker:SetTexture(MEDIA .. "led.tga")
	f.marker:SetBlendMode("ADD")
	f.marker:SetVertexColor(0.23, 0.6, 1)

	-- the display
	f.dots, f.cur = {}, {}
	f.label = lcdString()
	f.rnd = lcdString(); f.rnd:SetText("RND")
	f.rpt = lcdString()
	f.time = lcdString()
	f.ta = lcdString(); f.ta:SetText("TA")
	f.pause = lcdString(); f.pause:SetText("PAUSE")
	f.title = Marquee(63, 12, 97, 2)
	f.artist = Marquee(63, 30, 97, 1)
	f.bar = f.lcd:CreateTexture(nil, "ARTWORK")
	tex(f.bar, "bar")
	f.bar:SetBlendMode("ADD")
	f.bar:SetPoint("TOPLEFT", f.lcd, "TOPLEFT", 63 * p, -41 * p)
	f.bar:SetHeight(2 * p)
	place(f.label, 0, 0); place(f.rnd, 76, 0); place(f.rpt, 96, 0); place(f.ta, 149, 0); place(f.pause, 16, 11)
	color(f.label, 3); color(f.rnd, 3); color(f.rpt, 3); color(f.time, 2); color(f.pause, 2)
	f.time:SetJustifyH("RIGHT")
	f.time:SetWidth(40 * p)
	f.time:SetPoint("TOPRIGHT", f.lcd, "TOPLEFT", 145 * p, p)

	-- knob: scroll or drag up/down for the volume
	f.knob = CreateFrame("Button", nil, f)
	f.knob:EnableMouseWheel(true)
	f.knob:RegisterForClicks("RightButtonUp")
	f.knob:SetScript("OnMouseWheel", function(_, d) A:SetVolume((A:Volume() or 50) + d * 5) end)
	f.knob:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then return end
		local _, y = GetCursorPosition()
		self.dragY, self.dragFrom = y / self:GetEffectiveScale(), A:Volume() or 50
	end)
	f.knob:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then Azeradioth_OpenSettings() return end
		if self.dragY and self.dragValue then A:SetVolume(self.dragValue, true) end
		self.dragY, self.dragValue = nil, nil
	end)
	f.knob:SetScript("OnUpdate", function(self)
		if not self.dragY then return end
		local _, y = GetCursorPosition()
		local value = floor(max(0, min(100, self.dragFrom + (y / self:GetEffectiveScale() - self.dragY) * 0.8)) + 0.5)
		if value ~= self.dragValue then
			self.dragValue = value
			A:SetVolume(value)
		end
	end)

	-- transport buttons
	f.buttons = {
		Button(0, 0, 1, 1, function() A:Send(A.CMD.PREV) end, T["Previous"]),
		Button(0, 0, 1, 1, function() A:Send(A.CMD.PLAY_PAUSE) end, function()
			return A.state and A.state.playing and T["Pause"] or T["Play"]
		end),
		Button(0, 0, 1, 1, function() A:Send(A.CMD.NEXT) end, T["Next"]),
	}
	for _, b in ipairs(f.buttons) do
		b:SetHighlightTexture(MEDIA .. "btn_hi.tga", "ADD")
		local h = b:GetHighlightTexture()
		if h then tex(h, "btn_hi"); h:SetBlendMode("ADD") end
	end
	f.lit = f:CreateTexture(nil, "ARTWORK", nil, 1)
	tex(f.lit, "btn_lit")

	-- station row (lights up where you are; stations themselves come in 0.6.0)
	f.presets = {}
	for i, name in ipairs(R.PRESETS) do
		local b = CreateFrame("Frame", nil, f)
		b:EnableMouse(true)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(i .. "  " .. T[name])
			GameTooltip:AddLine(T["Lights up where you are."], 1, 1, 1)
			GameTooltip:AddLine(T["Stations (a playlist for each) arrive in 0.6.0."], 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.presets[i] = b
	end
	f.presetLit = f:CreateTexture(nil, "ARTWORK", nil, 1)
	tex(f.presetLit, "preset_lit")

	f:SetScript("OnUpdate", function(_, elapsed) R:OnUpdate(elapsed) end)
	f:Hide()
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
function R:Size()
	local var = db() and db().radioPresets and A.RadioData.p or A.RadioData.n
	return var.w * K, var.h * K
end

function R:Apply(card)
	R:Build(card)
	local d = db()
	v = d.radioPresets and D.p or D.n
	local suffix = d.radioPresets and "p" or "n"
	tex(f.body, "body_" .. suffix)
	tex(f.face, "face_" .. suffix)
	local body = D.bodies[1]
	for _, b in ipairs(D.bodies) do if b.id == d.radioBody then body = b end end
	f.body:SetVertexColor(body.color[1], body.color[2], body.color[3])
	f.lcd:ClearAllPoints()
	f.lcd:SetPoint("TOPLEFT", f, "TOPLEFT", v.lcd.x * K, -v.lcd.y * K)

	local kx, ky, ring = v.knob.x * K, v.knob.y * K, v.knob.ring * K
	local s = v.knob.ring * 0.22 * K
	for i, t in ipairs(f.leds) do
		local a = rad(135 + 270 * (i - 1) / (LEDS - 1))
		t:SetSize(s, s)
		t:ClearAllPoints()
		t:SetPoint("CENTER", f, "TOPLEFT", kx + cos(a) * ring, -(ky + sin(a) * ring))
	end
	f.marker:SetSize(v.knob.r * 0.22 * K, v.knob.r * 0.22 * K)
	f.knob:ClearAllPoints()
	f.knob:SetSize(2 * v.knob.r * K, 2 * v.knob.r * K)
	f.knob:SetPoint("CENTER", f, "TOPLEFT", kx, -ky)

	for i, b in ipairs(f.buttons) do
		local r = v.buttons[i]
		b:SetSize(r[3] * K, r[4] * K)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", r[1] * K, -r[2] * K)
	end
	local g, r = D.glow * K, v.buttons[2]
	f.lit:SetSize(r[3] * K + 2 * g, r[4] * K + 2 * g)
	f.lit:ClearAllPoints()
	f.lit:SetPoint("TOPLEFT", f, "TOPLEFT", r[1] * K - g, -(r[2] * K - g))

	for i, b in ipairs(f.presets) do
		local pr = v.presets[i]
		b:SetShown(pr ~= nil)
		if pr then
			b:SetSize(pr[3] * K, (pr[4] + 12) * K)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", f, "TOPLEFT", pr[1] * K, -(pr[2] - 10) * K)
		end
	end
	f.context = nil
	f.volShown = nil
	f:Show()
	R:Update()
end

function R:Hide()
	if f then f:Hide() end
end

---------------------------------------------------------------------------
-- Animations
---------------------------------------------------------------------------
local decoded = {}
local function frames(name)
	if decoded[name] then return decoded[name] end
	local src = D.anims[name]
	if not src then return nil end
	local n = D.animArea.w * D.animArea.h
	local out = {}
	for fi, s in ipairs(src) do
		local fr, i = {}, 0
		for c = 1, #s do
			local b = s:byte(c) - 48
			fr[i + 1], fr[i + 2], fr[i + 3] = floor(b / 16), floor(b / 4) % 4, b % 4
			i = i + 3
		end
		for k = n + 1, i do fr[k] = nil end
		out[fi] = fr
	end
	decoded[name] = out
	return out
end
R.Frames = frames

local function dot(i)
	local t = f.dots[i]
	if t then return t end
	local a = D.animArea
	local x, y = (i - 1) % a.w, floor((i - 1) / a.w)
	t = f.lcd:CreateTexture(nil, "ARTWORK")
	t:SetTexture(MEDIA .. "dot.tga")
	t:SetBlendMode("ADD")
	t:SetSize(2 * p, 2 * p)
	t:SetPoint("CENTER", f.lcd, "TOPLEFT", (a.x + x + 0.39) * p, -(a.y + y + 0.39) * p)
	f.dots[i] = t
	return t
end

local function draw(fr)
	local cur = f.cur
	for i = 1, #fr do
		local l = fr[i]
		if l ~= (cur[i] or 0) then
			cur[i] = l
			local t = dot(i)
			if l == 0 then t:Hide() else color(t, l); t:Show() end
		end
	end
end

R.situation = { fishing = false, levelUntil = 0 }

-- Which animation plays now.
function R:Pick()
	local mode = db().radioAnim or "dolphin"
	local now = GetTime()
	if mode == "situational" or mode == "random" then
		if now < R.situation.levelUntil then return "levelup", true end
	end
	if mode == "situational" then
		if R.situation.fishing then return "bobber" end
		if UnitAffectingCombat and UnitAffectingCombat("player") then return "dragon" end
		if IsResting and IsResting() then return "campfire" end
		return "dolphin"
	elseif mode == "random" then
		local key = A.track and (A.track.title .. A.track.artist) or ""
		if key ~= R.randomKey then
			R.randomKey = key
			R.randomPick = LOOPS[math.random(#LOOPS)]
		end
		return R.randomPick
	end
	return D.anims[mode] and mode or "dolphin"
end

---------------------------------------------------------------------------
-- Where you are (the station row)
---------------------------------------------------------------------------
local CAPITALS = {
	[1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true,   -- classic maps
	[84] = true, [85] = true, [87] = true, [88] = true, [89] = true, [90] = true, [103] = true, [110] = true,
	[111] = true, [125] = true, [627] = true,
}
function R:Context()
	local _, kind = IsInInstance()
	if kind == "pvp" or kind == "arena" then return 1 end
	if kind == "raid" then return 4 end
	if kind == "party" or kind == "scenario" then return 3 end
	if IsResting and IsResting() then
		local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
		return (map and CAPITALS[map]) and 5 or 6
	end
	return 2
end

---------------------------------------------------------------------------
-- Updating
---------------------------------------------------------------------------
local function fmt(s)
	s = floor(s or 0)
	return ("%d:%02d"):format(floor(s / 60), s % 60)
end

-- title, artist and the RDS name from the current state
function R:Update()
	if not f or not f:IsShown() then return end
	if R.volUntil then R:Indicators() return end
	local st, tr = A.state, A.track
	local title, artist
	if not A.helperOK then
		title, artist = T["NO HELPER"], T["CLICK HERE FOR HELP"]
	elseif not st then
		title, artist = T["TUNING IN"], ""
	elseif not st.appFound then
		title, artist = T["NO MUSIC APP"], T["START YOUR PLAYER"]
	elseif tr.title == "" then
		title, artist = T["NO TRACK"], tr.app or ""
	else
		title, artist = tr.title, tr.artist
	end
	SetMarquee(f.title, title, 3)
	SetMarquee(f.artist, artist, 2)
	R:Indicators()
end

-- Like a real radio: while the volume changes, the display shows it for a moment.
local VOL_SEGMENTS = 16
function R:ShowVolume(v)
	if not f or not f:IsShown() or not v then return end
	R.volUntil = GetTime() + 1.5
	local n = floor(v / 100 * VOL_SEGMENTS + 0.5)
	SetMarquee(f.title, ("VOL %d"):format(v), 3)
	SetMarquee(f.artist, ("\226\150\160"):rep(n) .. ("\194\183"):rep(VOL_SEGMENTS - n), 2)
end

function R:Indicators()
	local st = A.state
	f.rnd:SetShown(st and st.shuffle or false)
	local rep = st and st.repeatMode or 0
	f.rpt:SetShown(rep ~= 0)
	f.rpt:SetText(rep == 1 and "RP1" or "RPT")
	f.lit:SetShown(st and st.playing or false)
end

local acc, blink, rdsAt, rdsShow = 0, 0, 0, 1
local animName, animIndex, animAcc = nil, 1, 0

function R:OnUpdate(elapsed)
	local d = db()
	if not d then return end
	if R.volUntil and GetTime() > R.volUntil then
		R.volUntil = nil
		R:Update()
	end
	ScrollMarquee(f.title, elapsed)
	ScrollMarquee(f.artist, elapsed)
	local st = A.state
	local playing = st and st.playing

	-- animation
	local name, oneShot = R:Pick()
	if name ~= animName then animName, animIndex, animAcc = name, 1, 0 end
	local fr = frames(animName)
	if fr then
		if playing or oneShot then
			animAcc = animAcc + elapsed
			while animAcc >= FRAME_TIME do
				animAcc = animAcc - FRAME_TIME
				animIndex = animIndex + 1
				if animIndex > #fr then animIndex = oneShot and #fr or 1 end
			end
		end
		if f.shownFrame ~= fr[animIndex] then
			f.shownFrame = fr[animIndex]
			draw(fr[animIndex])
		end
	end

	acc = acc + elapsed
	if acc < 0.1 then return end
	blink = (blink + acc) % 1.0
	acc = 0
	local on = blink < 0.6

	-- volume knob
	local vol = A:Volume()
	if vol ~= f.volShown then
		f.volShown = vol
		local lit = vol and floor(vol / 100 * (LEDS - 1) + 0.5) or -1
		for i, t in ipairs(f.leds) do
			if i - 1 <= lit then t:SetVertexColor(0.35, 0.69, 1, 1) else t:SetVertexColor(0.10, 0.25, 0.45, 0.9) end
		end
		local a = rad(135 + 270 * (vol or 0) / 100)
		local r = (v.knob.r - 8.3) * K
		f.marker:ClearAllPoints()
		f.marker:SetPoint("CENTER", f, "TOPLEFT", v.knob.x * K + cos(a) * r, -(v.knob.y * K + sin(a) * r))
		f.marker:SetAlpha(vol and 1 or 0.35)
	end

	-- top line: RDS name (app, then the zone), indicators, time, TA
	if GetTime() >= rdsAt then
		rdsAt = GetTime() + 6
		rdsShow = (rdsShow % 2) + 1
		local app = (A.track and A.track.app ~= "" and A.track.app) or "AZERADIOTH"
		local zone = GetZoneText and GetZoneText() or ""
		local text = (rdsShow == 2 and zone ~= "") and zone or app
		local s, plain = lcdText(text)
		if plain then s = app end
		f.label:SetText(s:sub(1, 40))
		while f.label:GetStringWidth() > 72 * p and #s > 1 do
			s = s:sub(1, #s - 1)
			f.label:SetText(s)
		end
	end
	if st and st.duration and st.duration > 0 then
		f.time:SetText(fmt(A:Position()))
		f.time:SetShown(playing or on)
		f.bar:SetWidth(max(0.001, 97 * p * min(1, A:Position() / st.duration)))
		local tc = D.texcoord.bar
		f.bar:SetTexCoord(0, tc[1] * min(1, A:Position() / st.duration), 0, tc[2])
		f.bar:Show()
	else
		f.time:SetText("")
		f.bar:Hide()
	end
	f.pause:SetShown(st and st.appFound and not playing and A.track.title ~= "" and on or false)
	local ta = A.TA and A.TA:Enabled()
	f.ta:SetShown(ta and (not A.TA:Active() or on) or false)
	color(f.ta, A.TA and A.TA:Active() and 3 or 2)

	-- station row
	if v and #v.presets > 0 then
		local c = R:Context()
		if c ~= f.context then
			f.context = c
			local r, g = v.presets[c], D.glow * K
			f.presetLit:ClearAllPoints()
			f.presetLit:SetSize(r[3] * K + 2 * g, r[4] * K + 2 * g)
			f.presetLit:SetPoint("TOPLEFT", f, "TOPLEFT", r[1] * K - g, -(r[2] * K - g))
		end
		f.presetLit:Show()
	else
		f.presetLit:Hide()
	end
end

---------------------------------------------------------------------------
-- Game moments for the T["What you're doing"] animation
---------------------------------------------------------------------------
local FISHING = { [7620] = true, [7731] = true, [7732] = true, [18248] = true, [33095] = true, [51294] = true,
	[88868] = true, [110410] = true, [131474] = true }
local fishingName
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, unit, _, spellID)
	if event == "PLAYER_LEVEL_UP" then
		R.situation.levelUntil = GetTime() + 30 * FRAME_TIME + 1.5
	elseif unit == "player" then
		if event == "UNIT_SPELLCAST_CHANNEL_START" then
			if not fishingName and GetSpellInfo then fishingName = GetSpellInfo(7620) end
			local name = UnitChannelInfo and UnitChannelInfo("player")
			R.situation.fishing = FISHING[spellID or 0] or (name ~= nil and name == fishingName) or false
		else
			R.situation.fishing = false
		end
	end
end)
