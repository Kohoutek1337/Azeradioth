-- Azeradioth 0.5.6
-- Your music inside WoW Forever. The player, themes, layouts, chat integration and settings.
-- Talking to the helper lives in Link.lua.

local ADDON_NAME, A = ...
local VERSION = "0.5.6"
_G.Azeradioth = A
local T = A.T

local ICONS = "Interface\\AddOns\\Azeradioth\\Media\\icons.tga"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local CMD = A.CMD
local I = { PREV = 0, PLAY = 1, PAUSE = 2, NEXT = 3, NOTE = 4, SHUFFLE = 5, REPEAT = 6, SPEAKER = 7 }

---------------------------------------------------------------------------
-- Themes, layouts, fonts
---------------------------------------------------------------------------
local function hex(s)
	return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 }
end

local THEMES = {
	{ id = "cozy",       name = "Cozy",             bg = hex("1f1b28"), bgAlpha = 0.92, border = "thin",    borderColor = hex("c4a062"), title = hex("f4eee4"), artist = hex("bab0cc"), accent = hex("c4a062") },
	{ id = "blizzard",   name = "Azeroth",          bg = hex("000000"), bgAlpha = 0.80, border = "tooltip", borderColor = hex("ffffff"), title = hex("ffd100"), artist = hex("e6e6e6"), accent = hex("ffd100") },
	{ id = "parchment",  name = T["Parchment"],        bg = hex("e3cfa3"), bgAlpha = 0.95, border = "tooltip", borderColor = hex("8a6a3a"), title = hex("3b2410"), artist = hex("6b4c24"), accent = hex("7a4f1c"), noShadow = true },
	{ id = "midnight",   name = T["Midnight Glass"],   bg = hex("0b0e16"), bgAlpha = 0.60, border = "none",    borderColor = hex("000000"), title = hex("ffffff"), artist = hex("9aa6bd"), accent = hex("6fb2ff") },
	{ id = "catppuccin", name = "Catppuccin Mocha", bg = hex("1e1e2e"), bgAlpha = 0.95, border = "thin",    borderColor = hex("cba6f7"), title = hex("cdd6f4"), artist = hex("a6adc8"), accent = hex("cba6f7") },
	{ id = "rosepine",   name = "Rose Pine",        bg = hex("191724"), bgAlpha = 0.95, border = "thin",    borderColor = hex("ebbcba"), title = hex("e0def4"), artist = hex("908caa"), accent = hex("ebbcba") },
	{ id = "tokyo",      name = "Tokyo Night",      bg = hex("1a1b26"), bgAlpha = 0.95, border = "thin",    borderColor = hex("7aa2f7"), title = hex("c0caf5"), artist = hex("9aa5ce"), accent = hex("7aa2f7") },
	{ id = "dracula",    name = "Dracula",          bg = hex("282a36"), bgAlpha = 0.95, border = "thin",    borderColor = hex("bd93f9"), title = hex("f8f8f2"), artist = hex("a4a9c8"), accent = hex("ff79c6") },
	{ id = "nord",       name = "Nord",             bg = hex("2e3440"), bgAlpha = 0.95, border = "thin",    borderColor = hex("88c0d0"), title = hex("eceff4"), artist = hex("a9b4c4"), accent = hex("88c0d0") },
	{ id = "forest",     name = "Elwynn",           bg = hex("17241b"), bgAlpha = 0.92, border = "thin",    borderColor = hex("7fae6e"), title = hex("eef3e2"), artist = hex("a9c3a0"), accent = hex("9ccf7f") },
	{ id = "minimal",    name = "Minimal",          bg = hex("000000"), bgAlpha = 0.00, border = "none",    borderColor = hex("000000"), title = hex("ffffff"), artist = hex("d0d0d0"), accent = hex("ffffff") },
	{ id = "class",      name = T["Class color"] },
	{ id = "custom",     name = T["Custom"] },
}
local THEME_BY_ID = {}
for _, t in ipairs(THEMES) do THEME_BY_ID[t.id] = t end

local LAYOUTS = {
	{ id = "card", name = T["Card"] },
	{ id = "bar",  name = T["Bar"] },
	{ id = "text", name = T["Text only"] },
	{ id = "chat", name = T["Chat tab bar"] },
	{ id = "radio", name = T["Car Radio"] },
}
local BORDERS = {
	{ id = "theme",   name = T["Theme default"] },
	{ id = "thin",    name = T["Thin line"] },
	{ id = "tooltip", name = T["WoW tooltip"] },
	{ id = "none",    name = T["None"] },
}
local FONTS = {
	-- the game's own font: in Russian, Korean and Chinese clients it has their letters
	{ id = "friz",    name = "Friz Quadrata (WoW)", path = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" },
	{ id = "arialn",  name = "Arial Narrow (chat)", path = "Fonts\\ARIALN.TTF" },
	{ id = "morpheus", name = "Morpheus",           path = "Fonts\\MORPHEUS.TTF" },
	{ id = "skurri",  name = "Skurri",              path = "Fonts\\SKURRI.TTF" },
}
local FONT_BY_ID = {}
for _, f in ipairs(FONTS) do FONT_BY_ID[f.id] = f end
local SONG_COLORS = {
	{ id = "white",  name = T["White"] },
	{ id = "gold",   name = T["Gold"] },
	{ id = "theme",  name = T["Theme title"] },
	{ id = "accent", name = T["Theme accent"] },
}
local NP_CHANNELS = {
	{ id = "auto",  name = T["Group or guild"] },
	{ id = "PARTY", name = T["Party"] },
	{ id = "RAID",  name = T["Raid"] },
	{ id = "GUILD", name = T["Guild"] },
	{ id = "SAY",   name = T["Say"] },
}

local defaults = {
	shown = true, locked = false, scale = 1, point = nil,
	layout = "card", theme = "cozy", border = "theme", font = "friz", fontSize = 12,
	width = { card = 250, bar = 300, text = 280 },
	bgAlpha = nil,
	showCover = true, showArtist = true, showProgress = true, showTime = false, showState = true,
	showButtons = true, showExtras = true, buttonsOnHover = false, scroll = true, shadow = true,
	idleFade = false, idleAlpha = 0.35, hideCombat = false, hideIdle = false,
	textClick = true, wheelSkip = true,
	announce = false, chatFrame = 1, chatFade = true, songColor = "white", npChannel = "auto",
	custom = nil,
	radioBody = "midnight", radioAnim = "dolphin", radioPresets = false, lastLayout = "card",
	duck = true, duckLevel = 30, duckTalking = true, duckCinematic = true,
}

local db
local helperOK, poolsOK = false, false

-- The volume to show: what was just set (until the helper confirms it), else what the app says.
local pendingVol, pendingAt = nil, 0
function A:Volume()
	if pendingVol and GetTime() - pendingAt < 3 then return pendingVol end
	return A.state and A.state.volume
end

-- Set the volume; while dragging, sends at most 4 times a second (final = always send).
local volSentAt, volSent, volTrailing = 0, nil, false
local function SendVolume()
	volSentAt, volSent = GetTime(), pendingVol
	A:Send(A.CMD.VOLUME, pendingVol)
end
function A:SetVolume(v, final)
	v = floor(math.max(0, math.min(100, v)) + 0.5)
	pendingVol, pendingAt = v, GetTime()
	if final or GetTime() - volSentAt > 0.25 then
		SendVolume()
	elseif not volTrailing then
		-- too soon after the last one: the newest value follows a moment later
		volTrailing = true
		C_Timer.After(0.3, function()
			volTrailing = false
			if pendingVol and pendingVol ~= volSent then SendVolume() end
		end)
	end
	if A.Radio and A.Radio.frame then
		A.Radio.frame.volShown = -1
		if db.layout == "radio" then A.Radio:ShowVolume(v) end
	end
end

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffc4a062Azeradioth|r: " .. msg)
end
A.Print = Print

local function CopyColor(c) return { c[1], c[2], c[3] } end

local function Theme()
	if db.theme == "custom" and db.custom then return db.custom end
	if db.theme == "class" then
		local _, class = UnitClass("player")
		local cc = (RAID_CLASS_COLORS or {})[class or ""]
		local c = cc and { cc.r, cc.g, cc.b } or hex("c4a062")
		local base = THEME_BY_ID.midnight
		return { bg = base.bg, bgAlpha = 0.75, border = "thin", borderColor = c, title = hex("ffffff"), artist = hex("c8c8c8"), accent = c }
	end
	return THEME_BY_ID[db.theme] or THEME_BY_ID.cozy
end
A.Theme = Theme

local function fmtTime(s)
	s = floor(s or 0)
	return ("%d:%02d"):format(floor(s / 60), s % 60)
end

---------------------------------------------------------------------------
-- The player frame
---------------------------------------------------------------------------
local card = CreateFrame("Frame", "AzeradiothFrame", UIParent, "BackdropTemplate")
card:SetClampedToScreen(true)
card:SetMovable(true)
card:EnableMouse(true)
card:EnableMouseWheel(true)
card:RegisterForDrag("LeftButton")
card:SetFrameStrata("MEDIUM")

local function iconCoords(tex, i)
	tex:SetTexture(ICONS)
	tex:SetTexCoord(i * 64 / 512, (i + 1) * 64 / 512, 0, 1)
end

-- cover
local cover = card:CreateTexture(nil, "ARTWORK")
local coverBg = card:CreateTexture(nil, "BORDER")
local coverNote = card:CreateTexture(nil, "ARTWORK", nil, 1)
iconCoords(coverNote, I.NOTE)

-- clipped text lines that can scroll
local function NewLine(parent)
	local clip = CreateFrame("Frame", nil, parent)
	clip:SetClipsChildren(true)
	local fs = clip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", clip, "LEFT", 0, 0)
	fs:SetWordWrap(false)
	fs:SetJustifyH("LEFT")
	clip.fs = fs
	clip.offset, clip.dir, clip.pause = 0, -1, 2
	return clip
end
local titleLine = NewLine(card)
local artistLine = NewLine(card)
local oneLine = NewLine(card)

-- progress bar (click to seek)
local progress = CreateFrame("StatusBar", nil, card)
progress:SetStatusBarTexture(WHITE)
progress:SetMinMaxValues(0, 1)
progress.bg = progress:CreateTexture(nil, "BACKGROUND")
progress.bg:SetAllPoints()
progress.bg:SetTexture(WHITE)
progress:EnableMouse(true)
progress:SetScript("OnMouseUp", function(self, button)
	if button ~= "LeftButton" or not A.state or (A.state.duration or 0) <= 0 then return end
	local x = select(1, GetCursorPosition()) / self:GetEffectiveScale()
	local frac = (x - self:GetLeft()) / self:GetWidth()
	A:Send(CMD.SEEK, max(0, min(1, frac)) * A.state.duration)
end)
progress:SetScript("OnEnter", function(self)
	if not A.state then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(fmtTime(A:Position()) .. " / " .. fmtTime(A.state.duration))
	GameTooltip:AddLine(T["Click to jump"], 1, 1, 1)
	GameTooltip:Show()
end)
progress:SetScript("OnLeave", function() GameTooltip:Hide() end)
local timeText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
timeText:SetJustifyH("RIGHT")

-- equalizer (state icon)
local eq = CreateFrame("Frame", nil, card)
eq.bars = {}
for i = 1, 4 do
	local b = eq:CreateTexture(nil, "ARTWORK")
	b:SetTexture(WHITE)
	eq.bars[i] = { tex = b, h = 0.3, target = 0.5 }
end

-- buttons
local buttons = CreateFrame("Frame", nil, card)
local function MakeButton(icon, label, onClick)
	local b = CreateFrame("Button", nil, buttons)
	b:RegisterForClicks("LeftButtonUp")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	iconCoords(b.icon, icon)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		self.icon:SetAlpha(1)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(label) == "function" and label() or label)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(self)
		self.icon:SetAlpha(self.dim or 0.85)
		GameTooltip:Hide()
	end)
	b.icon:SetAlpha(0.85)
	return b
end
local btnPrev = MakeButton(I.PREV, T["Previous"], function() A:Send(CMD.PREV) end)
local btnPlay = MakeButton(I.PLAY, T["Play / Pause"], function() A:Send(CMD.PLAY_PAUSE) end)
local btnNext = MakeButton(I.NEXT, T["Next"], function() A:Send(CMD.NEXT) end)
local btnShuffle = MakeButton(I.SHUFFLE, function()
	return A.state and A.state.shuffle and T["Shuffle: on"] or T["Shuffle: off"]
end, function() A:Send(CMD.SHUFFLE) end)
local volumePopup
local btnVolume = MakeButton(I.SPEAKER, function()
	local v = A:Volume()
	return (v and T["Volume: %d%%"]:format(v) or T["Volume"]) .. "\n|cffffffff" .. T["Click: slider   Scroll: louder / quieter"] .. "|r"
end, function() volumePopup:SetShown(not volumePopup:IsShown()) end)
btnVolume:EnableMouseWheel(true)
btnVolume:SetScript("OnMouseWheel", function(_, d)
	A:SetVolume((A:Volume() or 50) + d * 5, true)
end)

-- volume slider popup: up is louder; it opens on the side of the button that has room
volumePopup = CreateFrame("Frame", nil, btnVolume, "BackdropTemplate")
volumePopup:SetSize(30, 124)
volumePopup:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
volumePopup:SetFrameStrata("DIALOG")
volumePopup:SetClampedToScreen(true)
volumePopup:EnableMouse(true)
volumePopup:EnableMouseWheel(true)
volumePopup:Hide()
local volText = volumePopup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
local volSlider = CreateFrame("Slider", nil, volumePopup)
volSlider:SetOrientation("VERTICAL")
volSlider:SetSize(14, 92)
volSlider:SetMinMaxValues(0, 100)          -- a vertical slider has its minimum at the top:
volSlider:SetValueStep(1)                  -- the value is 100 - volume
volSlider:SetObeyStepOnDrag(true)
volSlider.track = volSlider:CreateTexture(nil, "BACKGROUND")
volSlider.track:SetTexture(WHITE)
volSlider.track:SetPoint("TOP", 0, -4)
volSlider.track:SetPoint("BOTTOM", 0, 4)
volSlider.track:SetWidth(3)
volSlider.fill = volSlider:CreateTexture(nil, "BORDER")
volSlider.fill:SetTexture(WHITE)
volSlider.fill:SetPoint("BOTTOM", 0, 4)
volSlider.fill:SetWidth(3)
volSlider:SetThumbTexture(WHITE)
volSlider:GetThumbTexture():SetSize(14, 6)
local volBusy = false
local function ShowVolume(v)
	volText:SetText(v and tostring(v) or "?")
	volSlider.fill:SetHeight(max(0.01, (volSlider:GetHeight() - 8) * (v or 0) / 100))
end
volSlider:SetScript("OnValueChanged", function(_, value)
	local v = 100 - floor(value + 0.5)
	ShowVolume(v)
	if not volBusy then A:SetVolume(v) end
end)
volSlider:SetScript("OnMouseUp", function(self) A:SetVolume(100 - self:GetValue(), true) end)
volumePopup:SetScript("OnMouseWheel", function(_, d)
	local v = max(0, min(100, (A:Volume() or 50) + d * 5))
	volBusy = true
	volSlider:SetValue(100 - v)
	volBusy = false
	A:SetVolume(v, true)
end)

local function PlaceVolumePopup()
	volumePopup:ClearAllPoints()
	volText:ClearAllPoints()
	volSlider:ClearAllPoints()
	local s = btnVolume:GetEffectiveScale()
	local top, bottom = btnVolume:GetTop(), btnVolume:GetBottom()
	local screenTop = UIParent:GetTop() * UIParent:GetEffectiveScale()
	local need = (volumePopup:GetHeight() + 6) * s
	local roomAbove = top and (screenTop - top * s) or need
	local roomBelow = bottom and bottom * s or 0
	if roomAbove >= need or roomAbove >= roomBelow then
		volumePopup:SetPoint("BOTTOM", btnVolume, "TOP", 0, 4)
		volText:SetPoint("TOP", 0, -5)
		volSlider:SetPoint("BOTTOM", 0, 5)
	else
		volumePopup:SetPoint("TOP", btnVolume, "BOTTOM", 0, -4)
		volText:SetPoint("BOTTOM", 0, 5)
		volSlider:SetPoint("TOP", 0, -5)
	end
end
volumePopup:SetScript("OnShow", function()
	PlaceVolumePopup()
	local v = A:Volume()
	volBusy = true
	volSlider:SetValue(100 - (v or 50))
	volBusy = false
	ShowVolume(v)
end)

-- message when the helper is missing
local msg = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
msg:SetJustifyH("LEFT")
msg:SetWordWrap(false)

---------------------------------------------------------------------------
-- Chat tab bar anchor
---------------------------------------------------------------------------
local chatTab

local function ChatTarget()
	local cf = _G["ChatFrame" .. (db.chatFrame or 1)] or ChatFrame1
	local list = { cf }
	local dock = GENERAL_CHAT_DOCK and GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES
	if dock then
		for _, f in ipairs(dock) do if f == cf then list = dock break end end
	end
	local best, bestRight
	for _, f in ipairs(list) do
		local tab = f.GetName and _G[f:GetName() .. "Tab"]
		if tab and tab:IsShown() then
			local r = tab:GetRight()
			if r and (not bestRight or r > bestRight) then best, bestRight = tab, r end
		end
	end
	return cf, best or _G[cf:GetName() .. "Tab"]
end

local function ChatStripWidth()
	local cf, tab = ChatTarget()
	local r1, r0 = cf and cf:GetRight(), tab and tab:GetRight()
	if not r1 or not r0 then return 220 end
	return max(120, floor((r1 * cf:GetEffectiveScale() - r0 * tab:GetEffectiveScale()) / card:GetEffectiveScale() - 10))
end

---------------------------------------------------------------------------
-- Layout & theme
---------------------------------------------------------------------------
local BACKDROPS = {
	thin    = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 },
	tooltip = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	            tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } },
	none    = { bgFile = WHITE },
}

local function SetFont(fs, size)
	local f = FONT_BY_ID[db.font] or FONTS[1]
	if not fs:SetFont(f.path, size, "") then fs:SetFont(FONTS[1].path, size, "") end
end

local function ApplyTheme()
	local th = Theme()
	local chromeless = db.layout == "text" or db.layout == "chat" or db.layout == "radio"
	local style = db.border ~= "theme" and db.border or th.border or "thin"
	if chromeless then
		card:ClearBackdrop()
	else
		card:SetBackdrop(BACKDROPS[style] or BACKDROPS.thin)
		card:SetBackdropColor(th.bg[1], th.bg[2], th.bg[3], db.bgAlpha or th.bgAlpha or 0.9)
		if style ~= "none" then
			card:SetBackdropBorderColor(th.borderColor[1], th.borderColor[2], th.borderColor[3], style == "tooltip" and 1 or 0.9)
		end
	end
	local shadow = db.shadow and not th.noShadow
	for _, l in ipairs({ titleLine, artistLine, oneLine }) do
		local c = l == artistLine and th.artist or th.title
		l.fs:SetTextColor(c[1], c[2], c[3])
		l.fs:SetShadowColor(0, 0, 0, shadow and 0.9 or 0)
		l.fs:SetShadowOffset(1, -1)
	end
	timeText:SetTextColor(th.artist[1], th.artist[2], th.artist[3])
	progress:SetStatusBarColor(th.accent[1], th.accent[2], th.accent[3], 0.95)
	progress.bg:SetVertexColor(th.title[1], th.title[2], th.title[3], 0.15)
	for _, b in ipairs(eq.bars) do b.tex:SetVertexColor(th.accent[1], th.accent[2], th.accent[3]) end
	coverBg:SetColorTexture(th.accent[1] * 0.25, th.accent[2] * 0.25, th.accent[3] * 0.25, 0.9)
	coverNote:SetVertexColor(th.accent[1], th.accent[2], th.accent[3])
	for _, b in ipairs({ btnPrev, btnPlay, btnNext, btnShuffle, btnVolume }) do
		b.icon:SetVertexColor(th.title[1], th.title[2], th.title[3])
	end
	volumePopup:SetBackdropColor(th.bg[1], th.bg[2], th.bg[3], 0.95)
	volumePopup:SetBackdropBorderColor(th.borderColor[1], th.borderColor[2], th.borderColor[3], 0.9)
	volSlider.track:SetVertexColor(th.title[1], th.title[2], th.title[3], 0.3)
	volSlider.fill:SetVertexColor(th.accent[1], th.accent[2], th.accent[3], 0.9)
	volText:SetTextColor(th.title[1], th.title[2], th.title[3])
	volSlider:GetThumbTexture():SetVertexColor(th.accent[1], th.accent[2], th.accent[3])
	A:RefreshButtons()
end

local function SizeButton(b, s)
	b:SetSize(s, s)
end

local function ApplyLayout()
	local layout = db.layout
	local isChat = layout == "chat"
	card:SetScale(db.scale)
	if layout == "radio" then
		for _, e in ipairs({ cover, coverBg, coverNote, titleLine, artistLine, oneLine, progress, timeText, eq, buttons, msg }) do
			e:Hide()
		end
		volumePopup:Hide()
		local w, h = A.Radio:Size()
		card:SetSize(w, h)
		card.layoutWidth = w
		ApplyTheme()
		A.Radio:Apply(card)
		return
	end
	A.Radio:Hide()
	db.lastLayout = layout
	local w = isChat and ChatStripWidth() or db.width[layout] or 260
	local fs = db.fontSize
	local pad = (layout == "text" or isChat) and 0 or 6
	local h
	if layout == "card" then h = max(46, fs * 2 + 22)
	elseif layout == "bar" then h = max(22, fs + 10)
	else h = max(16, fs + 4) end
	card:SetSize(w, h)
	card.layoutWidth = w

	local left, right = pad, pad
	-- cover
	local coverSize = (layout == "card" and h - 2 * pad) or (layout == "bar" and h - 6) or 0
	local showCover = db.showCover and coverSize > 0
	cover:SetShown(showCover); coverBg:SetShown(showCover); coverNote:SetShown(false)
	if showCover then
		cover:ClearAllPoints(); cover:SetSize(coverSize, coverSize)
		cover:SetPoint("LEFT", card, "LEFT", layout == "bar" and 3 or pad, 0)
		coverBg:ClearAllPoints(); coverBg:SetAllPoints(cover)
		coverNote:ClearAllPoints(); coverNote:SetPoint("CENTER", cover); coverNote:SetSize(coverSize * 0.6, coverSize * 0.6)
		left = (layout == "bar" and 3 or pad) + coverSize + 7
	end

	-- buttons
	local main = layout == "card" and 18 or (isChat and 14 or 15)
	local small = layout == "card" and 13 or 12
	local showButtons = db.showButtons and layout ~= "text"
	buttons:SetShown(showButtons)
	buttons:SetAllPoints(card)
	for _, b in ipairs({ btnPrev, btnPlay, btnNext, btnShuffle, btnVolume }) do b:ClearAllPoints() end
	local extras = db.showExtras and showButtons
	btnShuffle:SetShown(extras); btnVolume:SetShown(extras)
	if showButtons then
		SizeButton(btnPrev, main - 3); SizeButton(btnPlay, main); SizeButton(btnNext, main - 3)
		SizeButton(btnShuffle, small); SizeButton(btnVolume, small)
		if isChat then
			btnPrev:SetPoint("LEFT", card, "LEFT", 0, 0)
			btnPlay:SetPoint("LEFT", btnPrev, "RIGHT", 1, 0)
			btnNext:SetPoint("LEFT", btnPlay, "RIGHT", 1, 0)
			left = (main - 3) * 2 + main + 8
			if extras then
				btnShuffle:SetPoint("LEFT", btnNext, "RIGHT", 4, 0)
				btnVolume:SetPoint("LEFT", btnShuffle, "RIGHT", 2, 0)
				left = left + small * 2 + 8
			end
		elseif layout == "card" then
			btnNext:SetPoint("RIGHT", card, "RIGHT", -pad, extras and 7 or 0)
			btnPlay:SetPoint("RIGHT", btnNext, "LEFT", -1, 0)
			btnPrev:SetPoint("RIGHT", btnPlay, "LEFT", -1, 0)
			if extras then
				btnVolume:SetPoint("TOPRIGHT", btnNext, "BOTTOMRIGHT", 0, -3)
				btnShuffle:SetPoint("RIGHT", btnVolume, "LEFT", -6, 0)
			end
			right = pad + (main - 3) * 2 + main + 6
		else
			if extras then
				btnVolume:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
				btnShuffle:SetPoint("RIGHT", btnVolume, "LEFT", -3, 0)
				btnNext:SetPoint("RIGHT", btnShuffle, "LEFT", -5, 0)
				right = pad + small * 2 + 8
			else
				btnNext:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
			end
			btnPlay:SetPoint("RIGHT", btnNext, "LEFT", -1, 0)
			btnPrev:SetPoint("RIGHT", btnPlay, "LEFT", -1, 0)
			right = right + (main - 3) * 2 + main + 4
		end
	end

	-- equalizer
	eq:ClearAllPoints()
	local showEq = db.showState and (layout ~= "card" or not showCover)
	eq:SetShown(showEq)
	if showEq then
		local es = layout == "card" and 16 or max(9, fs - 2)
		eq:SetSize(es, es)
		eq:SetPoint("LEFT", card, "LEFT", left, 0)
		for i, b in ipairs(eq.bars) do
			b.tex:ClearAllPoints()
			b.tex:SetWidth(es / 5)
			b.tex:SetPoint("BOTTOMLEFT", eq, "BOTTOMLEFT", (i - 1) * es / 4 + es / 40, 0)
		end
		left = left + es + 5
	end

	-- text
	local textW = max(40, w - left - right)
	titleLine:Hide(); artistLine:Hide(); oneLine:Hide()
	SetFont(titleLine.fs, fs); SetFont(artistLine.fs, max(8, fs - 1)); SetFont(oneLine.fs, fs)
	SetFont(timeText, max(8, fs - 3))
	progress:Hide(); timeText:Hide()
	if layout == "card" then
		titleLine:ClearAllPoints(); artistLine:ClearAllPoints()
		titleLine:SetSize(textW, fs + 3)
		local bottomSpace = db.showProgress and 8 or 0
		if db.showArtist then
			titleLine:SetPoint("TOPLEFT", card, "TOPLEFT", left, -(h - bottomSpace - (fs * 2 + 5)) / 2)
			artistLine:SetSize(textW, fs + 2)
			artistLine:SetPoint("TOPLEFT", titleLine, "BOTTOMLEFT", 0, -1)
			artistLine:Show()
		else
			titleLine:SetPoint("LEFT", card, "LEFT", left, bottomSpace / 2)
		end
		titleLine:Show()
		if db.showProgress then
			progress:ClearAllPoints()
			progress:SetHeight(3)
			progress:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", left, pad + 1)
			local tw = 0
			if db.showTime then
				timeText:ClearAllPoints()
				timeText:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, pad - 2)
				timeText:Show()
				tw = 64
			end
			progress:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -(pad + max(right - pad, tw)), pad + 1)
			progress:Show()
		end
	else
		oneLine:ClearAllPoints()
		oneLine:SetSize(textW, fs + 3)
		oneLine:SetPoint("LEFT", card, "LEFT", left, layout == "bar" and 1 or 0)
		oneLine:Show()
		if layout == "bar" and db.showProgress then
			progress:ClearAllPoints()
			progress:SetHeight(2)
			progress:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
			progress:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
			progress:Show()
		end
	end

	msg:ClearAllPoints()
	msg:SetPoint("LEFT", card, "LEFT", left, 0)
	msg:SetWidth(textW)
	ApplyTheme()
	A:UpdateTrack()
end
A.ApplyLayout = ApplyLayout

local function ApplyPosition()
	card:ClearAllPoints()
	if db.layout == "chat" then
		local _, tab = ChatTarget()
		chatTab = tab
		if tab then
			card:SetPoint("LEFT", tab, "RIGHT", 6, -1)
			return
		end
	end
	if db.point then
		card:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
	else
		card:SetPoint("TOP", UIParent, "TOP", 0, -140)
	end
end

local inCombat = false
local function UpdateVisibility()
	local idle = db.hideIdle and not (A.state and A.state.playing) and not card:IsMouseOver()
	card:SetShown(db.shown and not (db.hideCombat and inCombat) and not idle)
end
A.UpdateVisibility = UpdateVisibility

-- Car Radio on (true), off (false: back to the layout before) or switched (nil)
local function ToggleRadio(on)
	if on == nil then on = db.layout ~= "radio" end
	if on then
		if db.layout ~= "radio" then db.lastLayout = db.layout end
		db.layout = "radio"
	else
		db.layout = (db.lastLayout ~= "radio" and db.lastLayout) or "card"
	end
	ApplyLayout()
	ApplyPosition()
	UpdateVisibility()
	if A.optionsRefresh then A.optionsRefresh() end
end

function Azeradioth_Toggle()
	db.shown = not db.shown
	UpdateVisibility()
end

---------------------------------------------------------------------------
-- Showing what plays
---------------------------------------------------------------------------
function A:RefreshButtons()
	if not db then return end
	if db.layout == "radio" and A.Radio.frame then A.Radio:Indicators() end
	local st = A.state
	iconCoords(btnPlay.icon, st and st.playing and I.PAUSE or I.PLAY)
	btnShuffle.dim = (st and st.shuffle) and 1 or 0.4
	btnShuffle.icon:SetAlpha(btnShuffle.dim)
	local th = Theme()
	local c = (st and st.shuffle) and th.accent or th.title
	btnShuffle.icon:SetVertexColor(c[1], c[2], c[3])
end

local function SetLine(l, text)
	l.fs:SetText(text)
	l.offset, l.dir, l.pause = 0, -1, 2
	l.fs:ClearAllPoints()
	l.fs:SetPoint("LEFT", l, "LEFT", 0, 0)
end

function A:UpdateTrack()
	if not db then return end
	local st, tr = A.state, A.track
	local title, artist
	A.helperOK = helperOK
	if db.layout == "radio" then
		A.Radio:Update()
		return
	end
	if not helperOK then
		msg:SetText(T["Helper missing: |cffffffffclick here|r"])
	end
	if not st then
		title, artist = helperOK and T["Waiting for music..."] or "", ""
	elseif not st.appFound then
		title, artist = T["No music app found"], T["Start your music app"]
	elseif tr.title == "" then
		title, artist = T["Nothing playing"], ""
	else
		title, artist = tr.title, tr.artist
	end
	msg:SetShown(not helperOK)
	SetLine(titleLine, title)
	SetLine(artistLine, artist)
	SetLine(oneLine, artist ~= "" and (title .. "  |cff999999-|r  " .. artist) or title)
	if st and st.coverPath and db.showCover then
		cover:SetTexture(st.coverPath)
		coverNote:Hide()
	else
		cover:SetTexture(nil)
		coverNote:SetShown(cover:IsShown())
	end
	A:RefreshButtons()
end

-- chat announcement and /np
local function SongColorCode()
	local th = Theme()
	local c = db.songColor == "gold" and { 1, 0.82, 0 } or db.songColor == "theme" and th.title
		or db.songColor == "accent" and th.accent or { 1, 1, 1 }
	return ("|cff%02x%02x%02x"):format(floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255))
end

local function SongText()
	local tr = A.track
	if not tr or tr.title == "" then return nil end
	return tr.artist ~= "" and (tr.title .. " - " .. tr.artist) or tr.title
end

local function Announce(isTest)
	local song = SongText()
	if not song then return end
	local cf = _G["ChatFrame" .. (db.chatFrame or 1)] or DEFAULT_CHAT_FRAME
	local a = Theme().accent
	cf:AddMessage(("|cff%02x%02x%02x[Azeradioth]|r " .. T["Now playing:"] .. " %s%s|r%s"):format(
		floor(a[1] * 255), floor(a[2] * 255), floor(a[3] * 255), SongColorCode(), song,
		isTest and (" |cff888888(" .. T["test"] .. ")|r") or ""))
end

local function NowPlaying(channel)
	local song = SongText()
	if not song then Print(T["Nothing is playing."]) return end
	channel = (channel and channel ~= "" and channel:upper()) or db.npChannel
	if channel == "AUTO" or channel == "auto" then
		channel = IsInRaid() and "RAID" or IsInGroup() and "PARTY" or IsInGuild() and "GUILD" or nil
	end
	local text = T["Now playing:"] .. " " .. song
	if not channel then Print(text) return end
	SendChatMessage(text, channel)
end

local lastAnnounced
function A:OnLinkUpdate(trackChanged)
	if trackChanged and db.announce and A.state and A.state.playing then
		local key = SongText()
		if key and key ~= lastAnnounced then
			lastAnnounced = key
			Announce()
		end
	end
	A:UpdateTrack()
	UpdateVisibility()
	if A.optionsRefresh then A.optionsRefresh() end
end

---------------------------------------------------------------------------
-- Interaction & animation
---------------------------------------------------------------------------
local OpenSettings

card:SetScript("OnDragStart", function(self)
	if not db.locked and db.layout ~= "chat" then
		self.dragging = true
		self:StartMoving()
	end
end)
card:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local p, _, rp, x, y = self:GetPoint()
	db.point = { p, rp, x, y }
	C_Timer.After(0, function() self.dragging = false end)
end)
card:SetScript("OnMouseUp", function(self, button)
	if self.dragging then return end
	if button == "RightButton" then OpenSettings()
	elseif button == "LeftButton" and not A.state and A:HelperProblem() then A:HelperHelp()
	elseif button == "LeftButton" and db.textClick then A:Send(CMD.PLAY_PAUSE) end
end)
card:SetScript("OnMouseWheel", function(_, delta)
	if db.wheelSkip then A:Send(delta > 0 and CMD.NEXT or CMD.PREV) end
end)
card:SetScript("OnEnter", function(self)
	-- the radio shows everything on its display: no tooltip (except when the helper is missing)
	if db.layout == "radio" and not (not A.state and A:HelperProblem()) then return end
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	local song = SongText()
	GameTooltip:AddLine(song or "Azeradioth")
	if A.state and A.state.duration > 0 then
		GameTooltip:AddLine(fmtTime(A:Position()) .. " / " .. fmtTime(A.state.duration), 0.8, 0.8, 0.8)
	end
	if not A.state and A:HelperProblem() then
		GameTooltip:AddLine(T["Helper missing: click for the download"], 1, 0.82, 0)
	elseif db.textClick then GameTooltip:AddLine(T["Left-click: Play / Pause"], 1, 1, 1) end
	if db.wheelSkip then GameTooltip:AddLine(T["Mouse wheel: Next / Previous"], 1, 1, 1) end
	GameTooltip:AddLine(T["Right-click: Settings"], 1, 1, 1)
	if not db.locked and db.layout ~= "chat" then GameTooltip:AddLine(T["Drag to move"], 0.7, 0.7, 0.7) end
	GameTooltip:Show()
end)
card:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function ScrollLine(l, elapsed)
	if not l:IsShown() then return end
	local over = l.fs:GetStringWidth() - l:GetWidth()
	if not db.scroll or over <= 1 then
		if l.offset ~= 0 then l.offset = 0; l.fs:SetPoint("LEFT", l, "LEFT", 0, 0) end
		return
	end
	if l.pause > 0 then l.pause = l.pause - elapsed return end
	l.offset = l.offset + l.dir * 18 * elapsed
	if l.offset < -over then l.offset, l.dir, l.pause = -over, 1, 1.5
	elseif l.offset > 0 then l.offset, l.dir, l.pause = 0, -1, 2.5 end
	l.fs:SetPoint("LEFT", l, "LEFT", l.offset, 0)
end

local tick, curAlpha = 0, 1
card:SetScript("OnUpdate", function(self, elapsed)
	local radio = db.layout == "radio"    -- the radio draws itself (Radio.lua)
	if not radio then
		ScrollLine(titleLine, elapsed); ScrollLine(artistLine, elapsed); ScrollLine(oneLine, elapsed)
	end
	-- equalizer
	local playing = A.state and A.state.playing
	for _, b in ipairs(radio and {} or eq.bars) do
		if playing then
			if abs(b.h - b.target) < 0.05 then b.target = 0.25 + math.random() * 0.75 end
			b.h = b.h + (b.target - b.h) * min(1, elapsed * 9)
		else
			b.h = b.h + (0.18 - b.h) * min(1, elapsed * 6)
		end
		b.tex:SetHeight(max(1, eq:GetHeight() * b.h))
		b.tex:SetAlpha(playing and 1 or 0.5)
	end
	tick = tick + elapsed
	if tick < 0.05 then return end
	tick = 0
	-- progress
	if radio then
		-- nothing: the card's progress and time are hidden
	elseif A.state and A.state.duration > 0 then
		local p = A:Position()
		progress:SetValue(p / A.state.duration)
		timeText:SetText(fmtTime(p) .. " / " .. fmtTime(A.state.duration))
	else
		progress:SetValue(0)
		timeText:SetText("")
	end
	-- fading
	local over = self:IsMouseOver() or (volumePopup:IsShown() and volumePopup:IsMouseOver())
	local target = (db.idleFade and not over) and db.idleAlpha or 1
	if db.layout == "chat" and db.chatFade and chatTab and not over then
		target = min(target, max(chatTab:GetAlpha(), 0))
	end
	curAlpha = curAlpha + (target - curAlpha) * 0.35
	if abs(curAlpha - target) < 0.01 then curAlpha = target end
	self:SetAlpha(curAlpha)
	buttons:SetAlpha((db.buttonsOnHover and not over) and 0 or 1)
	if volumePopup:IsShown() and not over and not btnVolume:IsMouseOver() then
		volumePopup.idle = (volumePopup.idle or 0) + 0.05
		if volumePopup.idle > 1.5 then volumePopup:Hide(); volumePopup.idle = 0 end
	else
		volumePopup.idle = 0
	end
end)

-- keep the chat strip attached and the idle visibility fresh
local upkeep = CreateFrame("Frame")
local upkeepElapsed = 0
upkeep:SetScript("OnUpdate", function(_, elapsed)
	if not db then return end
	upkeepElapsed = upkeepElapsed + elapsed
	if upkeepElapsed < 0.5 then return end
	upkeepElapsed = 0
	if db.layout == "chat" then
		local _, tab = ChatTarget()
		if tab ~= chatTab or abs(ChatStripWidth() - (card.layoutWidth or 0)) > 2 then
			ApplyLayout()
			ApplyPosition()
		end
	end
	if db.hideIdle then UpdateVisibility() end
end)

---------------------------------------------------------------------------
-- Helper status
---------------------------------------------------------------------------
local function HelperState()
	local s = AzeradiothHelperStatus
	if type(s) ~= "table" or not s.heartbeat then return "missing" end
	if time() - s.heartbeat > 300 then return "stale", s end
	return "ok", s
end

local function HelperText()
	local state, s = HelperState()
	if state == "ok" and s.pools == false then
		return T["|cffffb050Helper is preparing its files.|r Type /reload in a moment."]
	elseif state == "ok" then
		local extra = A:NeedsReload() and ("  |cffffb050(" .. T["type /reload to refresh the connection"] .. ")|r") or ""
		local app = A.track and A.track.app ~= "" and ("  |cff999999- " .. T["music app: %s"]:format(A.track.app) .. "|r") or ""
		return "|cff7ecc96" .. T["Helper %s connected"]:format(s.version or "?") .. "|r" .. app .. extra
	elseif state == "stale" then
		return T["|cffffb050Helper not running.|r Start it once, then /reload."]
	end
	return T["|cffff6060Helper not found.|r Type |cffffffff/azr helper|r for the download."]
end

---------------------------------------------------------------------------
-- Helping people who got the addon without its helper (CurseForge can't ship it)
---------------------------------------------------------------------------
local DOWNLOAD = "https://github.com/Kohoutek1337/Azeradioth"
A.DOWNLOAD = DOWNLOAD

local function minor(v)
	local a, b = tostring(v or ""):match("(%d+)%.(%d+)")
	return a and tonumber(a) * 1000 + tonumber(b) or 0
end

-- nil when all is well, else "missing", "stopped" or "old"
function A:HelperProblem()
	local state, s = HelperState()
	if A.state or state == "ok" then
		if s and s.version and minor(s.version) < minor(VERSION) then return "old", s.version end
		if A.state then return nil end
		return nil
	end
	return state == "missing" and "missing" or "stopped"
end

local HELP = {
	missing = "|cffffd100" .. T["Azeradioth needs its free helper"] .. "|r\n\n" ..
		T["WoW addons can't talk to music apps by themselves. The small Azeradioth Helper for Windows does that part, and CurseForge isn't allowed to include programs."] .. "\n\n" ..
		T["1. Copy the link below (Ctrl+C) and open it in your browser."] .. "\n" ..
		T["2. Download the |cffffffffHelper|r at the top of the page and run |cffffffffAzeradiothHelper.exe|r once."] .. "\n" ..
		T["3. Come back and type |cffffffff/reload|r."] .. "\n\n" ..
		"|cff999999" .. T["Windows for now, Mac is planned."] .. "|r",
	stopped = "|cffffd100" .. T["The Azeradioth Helper isn't running"] .. "|r\n\n" ..
		T["It normally starts with Windows and shows an icon in the tray. If you quit it or turned that off, run |cffffffffAzeradiothHelper.exe|r again (from your download), then type |cffffffff/reload|r."] .. "\n\n" ..
		T["Don't have it yet? It's here:"],
	old = "|cffffd100" .. T["Your Azeradioth Helper (%s) is older than the addon (%s)"] .. "|r\n\n" ..
		T["Download the new version from the link below and run |cffffffffAzeradiothHelper.exe|r once: it replaces the old one. Then type |cffffffff/reload|r."],
}

-- (only a field of the game's table: writing the global StaticPopupDialogs itself would taint
-- Blizzard's UI and get its protected actions blocked)
StaticPopupDialogs.AZERADIOTH_HELPER = {
	text = "%s",
	button1 = OKAY or "OK",
	button2 = T["Don't remind me"],
	hasEditBox = true,
	editBoxWidth = 280,
	OnShow = function(self)
		local eb = self.editBox or self.EditBox
		if eb then eb:SetText(DOWNLOAD); eb:HighlightText(); eb:SetFocus() end
	end,
	EditBoxOnTextChanged = function(self)   -- the link stays as it is, always selected
		if self:GetText() ~= DOWNLOAD then self:SetText(DOWNLOAD) end
		self:HighlightText()
	end,
	EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
	EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
	OnCancel = function(_, _, reason)
		if reason == "clicked" and db then db.helperNagOff = A:HelperProblem() end
	end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- the window with the download link; force = also when everything works
function A:HelperHelp(force)
	local problem, ver = A:HelperProblem()
	local text = HELP[problem or "missing"]
	if problem == "old" then text = text:format(ver or "?", VERSION) end
	if not problem and not force then return end
	if not problem then
		text = "|cff7ecc96" .. T["The helper works."] .. "|r\n\n" .. T["Downloads, help and updates:"]
	end
	StaticPopup_Show("AZERADIOTH_HELPER", text)
end

-- at login: say so in the chat, and once (until T["Don't remind me"]) in a window
function A:CheckHelperSoon()
	C_Timer.After(12, function()
		local problem = A:HelperProblem()
		if not problem then return end
		Print(HelperText() .. (problem == "old" and ("  " .. T["Type |cffffffff/azr helper|r."]) or ""))
		if db.helperNagOff ~= problem and not InCombatLockdown() then A:HelperHelp() end
	end)
end

---------------------------------------------------------------------------
-- Macros
---------------------------------------------------------------------------
local MACROS = {
	{ name = "Azeradioth Play", icon = "INV_Misc_Drum_01", body = "/azr play",    label = T["Play / Pause"], tex = I.PLAY },
	{ name = "Azeradioth Prev", icon = "Misc_ArrowLeft",   body = "/azr prev",    label = T["Previous"],     tex = I.PREV },
	{ name = "Azeradioth Next", icon = "Misc_ArrowRight",  body = "/azr next",    label = T["Next"],         tex = I.NEXT },
	{ name = "Azeradioth Shuf", icon = "INV_Misc_Dice_01", body = "/azr shuffle", label = T["Shuffle"],      tex = I.SHUFFLE },
	{ name = "Azeradioth Show", icon = "INV_Misc_Note_01", body = "/azr",         label = T["Show / hide"],  tex = I.NOTE },
	{ name = "Azeradioth NP",   icon = "INV_Misc_Horn_01", body = "/azr np",      label = T["Share the song"], tex = I.SPEAKER },
	{ name = "Azeradioth Radio", icon = "INV_Misc_Gear_01", body = "/azr radio",  label = T["Car Radio on / off"], tex = I.REPEAT },
}

local function EnsureMacro(m)
	if GetMacroIndexByName(m.name) > 0 then return true end
	if InCombatLockdown() then Print(T["Macros can't be created in combat."]) return false end
	if GetNumMacros() >= (MAX_ACCOUNT_MACROS or 120) then Print(T["Your general macro list is full."]) return false end
	local ok = pcall(CreateMacro, m.name, m.icon, m.body, nil)
	if not ok or GetMacroIndexByName(m.name) == 0 then pcall(CreateMacro, m.name, "INV_MISC_QUESTIONMARK", m.body, nil) end
	return GetMacroIndexByName(m.name) > 0
end

local function CreateAllMacros()
	local n = 0
	for _, m in ipairs(MACROS) do if EnsureMacro(m) then n = n + 1 end end
	Print(T["%d macros ready (General macros). Drag them onto your action bars."]:format(n))
end

---------------------------------------------------------------------------
-- Settings panel
---------------------------------------------------------------------------
local panel = CreateFrame("Frame", "AzeradiothSettingsPanel")
panel.name = "Azeradioth"
local scroll = CreateFrame("ScrollFrame", nil, panel)
scroll:SetPoint("TOPLEFT", 0, -2)
scroll:SetPoint("BOTTOMRIGHT", -10, 2)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(640, 900)
scroll:SetScrollChild(content)
local thumb = panel:CreateTexture(nil, "OVERLAY")
thumb:SetColorTexture(1, 0.82, 0, 0.35)
thumb:SetWidth(3)
local function UpdateThumb()
	local viewH, total = scroll:GetHeight() or 1, content:GetHeight()
	local maxS = max(0, total - viewH)
	thumb:SetShown(maxS > 1)
	if maxS <= 1 then return end
	local th = max(20, viewH * viewH / total)
	thumb:SetHeight(th)
	thumb:ClearAllPoints()
	thumb:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -3, -2 - (viewH - th) * scroll:GetVerticalScroll() / maxS)
end
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
	local maxS = max(0, content:GetHeight() - self:GetHeight())
	self:SetVerticalScroll(min(maxS, max(0, self:GetVerticalScroll() - delta * 40)))
	UpdateThumb()
end)
scroll:SetScript("OnSizeChanged", function(_, w)
	if w and w > 0 then content:SetWidth(w) end
	UpdateThumb()
end)

local controls = {}
local settingsCategory

local function Refresh()
	for _, c in ipairs(controls) do c:Refresh() end
end
A.optionsRefresh = function() if panel:IsVisible() then Refresh() end end

local function Changed(layoutChange)
	if layoutChange then ApplyLayout(); ApplyPosition() else ApplyTheme() end
	UpdateVisibility()
	Refresh()
end

local function Header(text, x, y)
	local fs = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetText(text)
	local line = content:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.25)
	line:SetSize(270, 1)
	line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
end

local function Check(label, x, y, key, layoutChange)
	local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	cb:SetPoint("TOPLEFT", x - 3, y)
	local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	fs:SetText(label)
	cb:SetScript("OnClick", function(self)
		db[key] = self:GetChecked() and true or false
		Changed(layoutChange)
	end)
	cb.Refresh = function(self) self:SetChecked(db[key]) end
	controls[#controls + 1] = cb
end

local function Cycle(label, x, y, list, get, set, layoutChange)
	local f = CreateFrame("Frame", nil, content)
	f:SetSize(270, 40)
	f:SetPoint("TOPLEFT", x, y)
	local fs = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT")
	fs:SetText(label)
	local prev = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	prev:SetSize(24, 20); prev:SetPoint("TOPLEFT", 0, -15); prev:SetText("<")
	local nextB = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	nextB:SetSize(24, 20); nextB:SetPoint("TOPLEFT", 196, -15); nextB:SetText(">")
	local value = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	value:SetPoint("LEFT", prev, "RIGHT", 4, 0)
	value:SetPoint("RIGHT", nextB, "LEFT", -4, 0)
	local function items() return type(list) == "function" and list() or list end
	local function step(d)
		local l, cur, idx = items(), get(), 1
		for i, e in ipairs(l) do if e.id == cur then idx = i end end
		idx = (idx - 1 + d) % #l + 1
		set(l[idx].id)
		Changed(layoutChange)
	end
	prev:SetScript("OnClick", function() step(-1) end)
	nextB:SetScript("OnClick", function() step(1) end)
	f.Refresh = function()
		local cur = get()
		value:SetText("?")
		for _, e in ipairs(items()) do if e.id == cur then value:SetText(e.name) end end
	end
	controls[#controls + 1] = f
end

local function Slider(label, x, y, lo, hi, step, get, set, fmt, layoutChange)
	local f = CreateFrame("Frame", nil, content)
	f:SetSize(270, 40)
	f:SetPoint("TOPLEFT", x, y)
	local fs = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT")
	local s = CreateFrame("Slider", nil, f, "BackdropTemplate")
	s:SetOrientation("HORIZONTAL")
	s:SetSize(220, 16)
	s:SetPoint("TOPLEFT", 0, -16)
	s:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
		tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	local busy = false
	local function label_(v) fs:SetText(label .. ":  |cffffffff" .. fmt(v) .. "|r") end
	s:SetScript("OnValueChanged", function(_, v)
		v = floor(v / step + 0.5) * step
		label_(v)
		if busy then return end
		set(v)
		if layoutChange then ApplyLayout() else ApplyTheme() end
	end)
	f.Refresh = function()
		busy = true
		s:SetValue(get())
		busy = false
		label_(floor(get() / step + 0.5) * step)
	end
	controls[#controls + 1] = f
end

local function Button(label, x, y, w, fn)
	local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
	b:SetSize(w, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:SetText(label)
	b:SetScript("OnClick", fn)
	return b
end

local function pct(v) return ("%d%%"):format(floor(v * 100 + 0.5)) end

local function EnsureCustom()
	if db.theme ~= "custom" or not db.custom then
		local th = Theme()
		db.custom = { bg = CopyColor(th.bg), bgAlpha = th.bgAlpha, border = th.border, borderColor = CopyColor(th.borderColor),
			title = CopyColor(th.title), artist = CopyColor(th.artist), accent = CopyColor(th.accent) }
		db.theme = "custom"
	end
end

local function OpenColor(key)
	EnsureCustom()
	local c = db.custom[key]
	local old = { c[1], c[2], c[3] }
	local function apply(r, g, b) c[1], c[2], c[3] = r, g, b; Changed(false) end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({ r = c[1], g = c[2], b = c[3], hasOpacity = false,
			swatchFunc = function() apply(ColorPickerFrame:GetColorRGB()) end,
			cancelFunc = function() apply(old[1], old[2], old[3]) end })
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func = function() apply(ColorPickerFrame:GetColorRGB()) end
		ColorPickerFrame.cancelFunc = function() apply(old[1], old[2], old[3]) end
		ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
		ColorPickerFrame:Hide(); ColorPickerFrame:Show()
	end
	Changed(false)
end

local function Swatches(x, y)
	local f = CreateFrame("Frame", nil, content)
	f:SetSize(280, 40)
	f:SetPoint("TOPLEFT", x, y)
	local fs = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT")
	fs:SetText(T["Colors"] .. "  |cff999999(" .. T["click to customize"] .. ")|r")
	local keys = { { "bg", T["Background"] }, { "borderColor", T["Border"] }, { "title", T["Title"] }, { "artist", T["Artist"] }, { "accent", T["Accent"] } }
	local sw = {}
	for i, k in ipairs(keys) do
		local b = CreateFrame("Button", nil, f, "BackdropTemplate")
		b:SetSize(20, 20)
		b:SetPoint("TOPLEFT", (i - 1) * 46, -16)
		b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		b:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
		local l = b:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		l:SetPoint("LEFT", b, "RIGHT", 2, 0)
		l:SetText(k[2]:sub(1, 3))
		b:SetScript("OnClick", function() OpenColor(k[1]) end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(k[2]); GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		sw[i] = { b, k[1] }
	end
	f.Refresh = function()
		local th = Theme()
		for _, s in ipairs(sw) do local c = th[s[2]]; s[1]:SetBackdropColor(c[1], c[2], c[3], 1) end
	end
	controls[#controls + 1] = f
end

local function MacroIcons(x, y)
	for i, m in ipairs(MACROS) do
		local b = CreateFrame("Button", nil, content, "BackdropTemplate")
		b:SetSize(32, 32)
		b:SetPoint("TOPLEFT", x + (i - 1) * 38, y)
		b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		b:SetBackdropColor(0.1, 0.1, 0.12, 0.9)
		b:SetBackdropBorderColor(1, 0.82, 0, 0.6)
		local tx = b:CreateTexture(nil, "ARTWORK")
		tx:SetSize(20, 20)
		tx:SetPoint("CENTER")
		iconCoords(tx, m.tex)
		b:RegisterForDrag("LeftButton")
		local function pick() if EnsureMacro(m) then PickupMacro(m.name) end end
		b:SetScript("OnDragStart", pick)
		b:SetScript("OnClick", pick)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(m.label)
			GameTooltip:AddLine(T["Drag onto an action bar"], 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
end

local function BuildPanel()
	local logo = content:CreateTexture(nil, "ARTWORK")
	logo:SetSize(36, 36)
	logo:SetPoint("TOPLEFT", 16, -12)
	iconCoords(logo, I.NOTE)
	logo:SetVertexColor(0.45, 0.85, 1)
	local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 8, -2)
	title:SetText("Azeradioth |cff999999" .. VERSION .. "|r")
	local helperLine = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	helperLine:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	helperLine:SetWidth(560)
	helperLine:SetJustifyH("LEFT")
	controls[#controls + 1] = { Refresh = function() helperLine:SetText(HelperText()) end }
	Button(T["Helper: download & help"], 420, -16, 170, function() A:HelperHelp(true) end)

	local L, R = 16, 316
	local y = -64
	Header(T["Look"], L, y)
	Cycle(T["Layout"], L, y - 18, LAYOUTS, function() return db.layout end, function(v) db.layout = v end, true)
	Cycle(T["Theme"], L, y - 60, THEMES, function() return db.theme end, function(v)
		if v == "custom" then EnsureCustom() else db.theme = v end
	end, true)
	Cycle(T["Border"], L, y - 102, BORDERS, function() return db.border end, function(v) db.border = v end, true)
	Cycle(T["Font"], L, y - 144, FONTS, function() return db.font end, function(v) db.font = v end, true)
	Swatches(L, y - 186)
	Slider(T["Font size"], L, y - 228, 8, 18, 1, function() return db.fontSize end, function(v) db.fontSize = v end, tostring, true)
	Slider(T["Scale"], L, y - 270, 0.5, 2, 0.05, function() return db.scale end, function(v) db.scale = v end, pct, true)
	Slider(T["Width"], L, y - 312, 120, 520, 5, function() return db.width[db.layout] or card.layoutWidth or 240 end,
		function(v) if db.layout ~= "chat" then db.width[db.layout] = v end end, tostring, true)
	Slider(T["Background opacity"], L, y - 354, 0, 1, 0.05, function() return db.bgAlpha or Theme().bgAlpha or 0.9 end,
		function(v) db.bgAlpha = v end, pct, false)
	Slider(T["Idle opacity"], L, y - 396, 0.05, 1, 0.05, function() return db.idleAlpha end, function(v) db.idleAlpha = v end, pct, false)
	Button(T["Reset look"], L, y - 442, 100, function()
		db.layout, db.theme, db.border, db.font, db.fontSize, db.bgAlpha, db.scale = "card", "cozy", "theme", "friz", 12, nil, 1
		db.width = { card = 250, bar = 300, text = 280 }
		Changed(true)
	end)
	Button(T["Reset position"], L + 106, y - 442, 110, function() db.point = nil; ApplyPosition() end)

	local cy = y - 484
	Header(T["Chat"], L, cy)
	Check(T["Announce new songs in chat"], L, cy - 20, "announce", false)
	Check(T["Fade with the chat tabs (Chat tab bar)"], L, cy - 44, "chatFade", false)
	Cycle(T["Chat window"], L, cy - 72, function()
		local l = {}
		for i = 1, (NUM_CHAT_WINDOWS or 10) do
			local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
			if name and name ~= "" and (shown or docked or i == 1) then l[#l + 1] = { id = i, name = i .. ": " .. name } end
		end
		if #l == 0 then l[1] = { id = 1, name = "1" } end
		return l
	end, function() return db.chatFrame end, function(v) db.chatFrame = v end, true)
	Cycle(T["Song color in chat"], L, cy - 114, SONG_COLORS, function() return db.songColor end, function(v) db.songColor = v end, false)
	Cycle(T["/azr np sends to"], L, cy - 156, NP_CHANNELS, function() return db.npChannel end, function(v) db.npChannel = v end, false)
	Button(T["Test announcement"], L, cy - 202, 140, function()
		if SongText() then Announce(true) else Print(T["Nothing is playing yet."]) end
	end)

	local ry2 = cy - 244
	Header(T["Car Radio"], L, ry2)
	Button(T["Use the Car Radio"], L, ry2 - 22, 130, function() ToggleRadio(true) end)
	Button(T["Back to my layout"], L + 136, ry2 - 22, 120, function() ToggleRadio(false) end)
	Cycle(T["Body color"], L, ry2 - 50, function()
		local l = {}
		for i, b in ipairs(A.RadioData.bodies) do l[i] = { id = b.id, name = T[b.name] } end
		return l
	end, function() return db.radioBody end,
		function(v) db.radioBody = v end, true)
	Cycle(T["Display animation"], L, ry2 - 92, A.Radio.ANIMS, function() return db.radioAnim end,
		function(v) db.radioAnim = v end, false)
	Check(T["Station row (lights up where you are)"], L, ry2 - 136, "radioPresets", true)
	local radioHint = content:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	radioHint:SetPoint("TOPLEFT", L, ry2 - 162)
	radioHint:SetWidth(270)
	radioHint:SetJustifyH("LEFT")
	radioHint:SetText(T["Knob: scroll or drag for the volume. \"What you're doing\" shows a campfire while resting, a bobber while fishing, a dragon in combat and celebrates level ups."])
	local leftEnd = ry2 - 200

	Header(T["Show"], R, y)
	local ry = y - 20
	local function C(label, key, layoutChange) Check(label, R, ry, key, layoutChange); ry = ry - 24 end
	C(T["Cover"], "showCover", true)
	C(T["Artist (Card)"], "showArtist", true)
	C(T["Progress bar (click to jump)"], "showProgress", true)
	C(T["Time (Card)"], "showTime", true)
	C(T["Playing animation"], "showState", true)
	C(T["Buttons"], "showButtons", true)
	C(T["Shuffle and volume buttons"], "showExtras", true)
	C(T["Scroll long titles"], "scroll", false)
	C(T["Text shadow"], "shadow", false)
	ry = ry - 10
	Header(T["Behaviour"], R, ry)
	ry = ry - 20
	C(T["Buttons only on mouseover"], "buttonsOnHover", false)
	C(T["Fade out until mouseover"], "idleFade", false)
	C(T["Hide while nothing plays"], "hideIdle", false)
	C(T["Hide in combat"], "hideCombat", false)
	C(T["Left-click: Play / Pause"], "textClick", false)
	C(T["Mouse wheel: Next / Previous"], "wheelSkip", false)
	C(T["Lock position"], "locked", false)
	C(T["Show Azeradioth"], "shown", false)
	ry = ry - 10
	Header(T["Action bar macros"], R, ry)
	local hint = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", R, ry - 18)
	hint:SetText(T["Drag a button onto your action bars:"])
	MacroIcons(R, ry - 34)
	Button(T["Create all"], R, ry - 72, 90, CreateAllMacros)
	Button(T["Play / Pause"], R + 96, ry - 72, 90, function() A:Send(CMD.PLAY_PAUSE) end)
	Button(T["Next"], R + 192, ry - 72, 60, function() A:Send(CMD.NEXT) end)

	ry = ry - 110
	Header(T["Music app"], R, ry)
	Cycle(T["Follow"], R, ry - 18, function()
		local l = {}
		for i, name in ipairs(A.PLAYERS) do l[i] = { id = i - 1, name = T[name] } end
		return l
	end, function() return A.state and A.state.pref or 0 end, function(v)
		A:Send(CMD.PLAYER, v)
		if A.state then A.state.pref = v end
	end, false)
	local appLine = content:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	appLine:SetPoint("TOPLEFT", R, ry - 60)
	appLine:SetWidth(280)
	appLine:SetJustifyH("LEFT")
	controls[#controls + 1] = { Refresh = function()
		local app = A.track and A.track.app ~= "" and A.track.app
		appLine:SetText(app and T["Now following: %s"]:format("|cffffffff" .. app .. "|r") or
			T["Automatic follows the app that plays. Also in the helper's tray menu."])
	end }

	ry = ry - 84
	Header(T["TA: music down while the game talks"], R, ry)
	ry = ry - 20
	C(T["TA on (Spoken, text to speech, other addons)"], "duck", false)
	C(T["Also for talking heads"], "duckTalking", false)
	C(T["Also for cinematics"], "duckCinematic", false)
	Slider(T["Music level during TA"], R, ry - 4, 0, 80, 5, function() return db.duckLevel end,
		function(v) db.duckLevel = v end, function(v) return v .. "%" end, false)
	Button(T["Test TA (4 s)"], R, ry - 50, 110, function() A.TA:Test() end)
	ry = ry - 76

	content:SetHeight(max(-ry + 20, -leftEnd + 20))
end

panel:SetScript("OnShow", function() Refresh(); UpdateThumb() end)

function Azeradioth_OpenSettings()
	if Settings and Settings.OpenToCategory and settingsCategory then
		Settings.OpenToCategory(settingsCategory:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(panel)
		InterfaceOptionsFrame_OpenToCategory(panel)
	end
end
OpenSettings = Azeradioth_OpenSettings

local function RegisterPanel()
	BuildPanel()
	if Settings and Settings.RegisterCanvasLayoutCategory then
		settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, "Azeradioth")
		Settings.RegisterAddOnCategory(settingsCategory)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

---------------------------------------------------------------------------
-- Slash commands & bindings
---------------------------------------------------------------------------
SLASH_AZERADIOTH1 = "/azr"
SLASH_AZERADIOTH2 = "/azeradioth"
SlashCmdList.AZERADIOTH = function(text)
	local cmd, arg = (text or ""):match("^(%S*)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if cmd == "" or cmd == "toggle" then Azeradioth_Toggle()
	elseif cmd == "show" then db.shown = true; UpdateVisibility()
	elseif cmd == "hide" then db.shown = false; UpdateVisibility()
	elseif cmd == "config" or cmd == "settings" or cmd == "options" then OpenSettings()
	elseif cmd == "play" or cmd == "pause" then A:Send(CMD.PLAY_PAUSE)
	elseif cmd == "next" then A:Send(CMD.NEXT)
	elseif cmd == "prev" then A:Send(CMD.PREV)
	elseif cmd == "shuffle" then A:Send(CMD.SHUFFLE)
	elseif cmd == "repeat" then A:Send(CMD.REPEAT)
	elseif cmd == "vol" or cmd == "volume" then
		local v = tonumber(arg)
		if v then A:SetVolume(v, true) else Print(T["Usage:"] .. " /azr vol 0-100") end
	elseif cmd == "np" then NowPlaying(arg)
	elseif cmd == "lock" or cmd == "unlock" then
		db.locked = cmd == "lock"
		Print(db.locked and T["Locked."] or T["Unlocked, drag to move."])
	elseif cmd == "layout" and arg ~= "" then
		for _, l in ipairs(LAYOUTS) do if l.id == arg:lower() then db.layout = l.id end end
		ApplyLayout(); ApplyPosition()
	elseif cmd == "theme" and arg ~= "" then
		arg = arg:lower()
		if THEME_BY_ID[arg] and (arg ~= "custom" or db.custom) then db.theme = arg end
		ApplyLayout()
	elseif cmd == "scale" then
		local v = tonumber(arg)
		if v and v >= 0.5 and v <= 2 then db.scale = v; ApplyLayout() else Print(T["Usage:"] .. " /azr scale 0.5 - 2") end
	elseif cmd == "reset" then db.point = nil; ApplyPosition()
	elseif cmd == "macros" then CreateAllMacros()
	elseif cmd == "announce" then
		db.announce = not db.announce
		Print(db.announce and T["Chat announcements on."] or T["Chat announcements off."])
	elseif cmd == "radio" then ToggleRadio()
	elseif cmd == "body" or cmd == "color" then
		local found
		for _, b in ipairs(A.RadioData.bodies) do if b.id == arg:lower() then found = b.id end end
		if found then db.radioBody = found; ApplyLayout() else
			local names = {}
			for _, b in ipairs(A.RadioData.bodies) do names[#names + 1] = b.id end
			Print(T["Usage:"] .. " /azr body " .. table.concat(names, "|"))
		end
	elseif cmd == "anim" then
		local found
		for _, a in ipairs(A.Radio.ANIMS) do if a.id == arg:lower() then found = a.id end end
		if found then db.radioAnim = found else
			local names = {}
			for _, a in ipairs(A.Radio.ANIMS) do names[#names + 1] = a.id end
			Print(T["Usage:"] .. " /azr anim " .. table.concat(names, "|"))
		end
	elseif cmd == "player" or cmd == "app" then
		local want = arg:lower():gsub("%s", "")
		for i, name in ipairs(A.PLAYERS) do
			local n = name:lower():gsub("%s", "")
			if want ~= "" and (n == want or (want == "auto" and i == 1) or n:find(want, 1, true) == 1) then
				A:Send(CMD.PLAYER, i - 1)
				if A.state then A.state.pref = i - 1 end
				Print(T["Music app: %s"]:format(T[name]))
				return
			end
		end
		Print(T["Usage:"] .. " /azr player auto|spotify|apple|amazon|tidal|deezer|browser")
	elseif cmd == "ta" or cmd == "duck" then
		if arg == "test" then A.TA:Test()
		else
			db.duck = not db.duck
			Print(db.duck and T["TA on: music goes down while the game talks."] or T["TA off."])
		end
	elseif cmd == "status" then Print(HelperText())
	elseif cmd == "helper" or cmd == "download" then A:HelperHelp(true)
	elseif cmd == "debug" then
		local L = A.link
		Print(("nonce %d, frame %d, record %d, %s"):format(L.nonce, L.frame, L.record,
			A.state and ("state ok, playing " .. tostring(A.state.playing)) or "no state yet"))
	else
		Print("v" .. VERSION .. " - " .. T["right-click the player or open Options > AddOns > Azeradioth"])
		Print(T["/azr  show/hide  |  /azr config  |  /azr helper  download & help for the helper"])
		Print("/azr play | next | prev | shuffle | repeat | vol <0-100>")
		Print(T["/azr np [party|raid|guild|say]  share what you're listening to"])
		Print("/azr layout card|bar|text|chat|radio  |  /azr theme <name>  |  /azr macros")
		Print(T["/azr radio  Car Radio on/off  |  /azr body <color>  |  /azr anim <name>"])
		Print("/azr player auto|spotify|apple|amazon|tidal|deezer|browser  |  /azr ta [test]")
		Print("/azr announce | lock | unlock | reset | scale <0.5-2> | status | debug")
	end
end

BINDING_HEADER_AZERADIOTH = "Azeradioth"
BINDING_NAME_AZERADIOTH_PLAYPAUSE = T["Play / Pause"]
BINDING_NAME_AZERADIOTH_NEXT = T["Next track"]
BINDING_NAME_AZERADIOTH_PREV = T["Previous track"]
BINDING_NAME_AZERADIOTH_SHUFFLE = T["Shuffle on / off"]
BINDING_NAME_AZERADIOTH_VOLUP = T["Volume up"]
BINDING_NAME_AZERADIOTH_VOLDOWN = T["Volume down"]
BINDING_NAME_AZERADIOTH_TOGGLE = T["Show / hide player"]
BINDING_NAME_AZERADIOTH_RADIO = T["Car Radio on / off"]
function Azeradioth_ToggleRadio() ToggleRadio() end

function Azeradioth_Command(cmd) A:Send(cmd) end
function Azeradioth_Volume(delta)
	A:SetVolume((A:Volume() or 50) + delta, true)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
ev:RegisterEvent("UI_SCALE_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
		AzeradiothDB = AzeradiothDB or {}
		db = AzeradiothDB
		A.db = db
		for k, v in pairs(defaults) do
			if db[k] == nil then db[k] = type(v) == "table" and CopyTable(v) or v end
		end
		for k, v in pairs(defaults.width) do
			if type(db.width[k]) ~= "number" then db.width[k] = v end
		end
		if db.theme == "custom" and not db.custom then db.theme = "cozy" end
		if not THEME_BY_ID[db.theme] then db.theme = "cozy" end
		if not FONT_BY_ID[db.font] then db.font = "friz" end
		local okLayout = false
		for _, l in ipairs(LAYOUTS) do if l.id == db.layout then okLayout = true end end
		if not okLayout then db.layout = "card" end
		RegisterPanel()
	elseif event == "PLAYER_LOGIN" then
		local state, s = HelperState()
		helperOK = state == "ok"
		poolsOK = helperOK and s.pools ~= false
		A.helperOK = helperOK
		ApplyLayout()
		ApplyPosition()
		UpdateVisibility()
		A:StartLink()
		if helperOK and not poolsOK then Print(HelperText()) end
		A:CheckHelperSoon()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true; UpdateVisibility()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false; UpdateVisibility()
	else
		A:PlaceStrip()
	end
end)
