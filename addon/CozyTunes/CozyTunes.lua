-- CozyTunes 0.3.1
-- Spotify now-playing + controls for WoW Forever, driven by the CozyTunes Helper (Windows).
--
-- Helper -> addon: every second the helper writes Media\np_XX.tga (XX = unix second % 60).
--   The image is an atlas of WHITE text and icons, so the addon can color, crop and
--   arrange it freely (themes, layouts). Rows (1024x128):
--     0-36 title | 36-64 artist | 64-92 "title - artist" | 92-128 icons (36 px each:
--     play/pause action, then 4 animation frames of the state icon)
--   Size channel: the addon can't read pixels, but it can read an image's size.
--     ia_XX = (chat text width) x 16, ib_XX = (8 * (track serial % 20 + 1)) x 8
--     chat_NN = the song in the chat font, written once per track (NN = serial % 20).
-- Addon -> helper: a tiny, very dark 18x3 pixel mark in the bottom-left corner, shown
--   only for a moment after a press (see "Pixel mark" below).

local ADDON_NAME = ...
local VERSION = "0.3.1"

local SLOTS = 60
local SLOT_PATH = "Interface\\AddOns\\CozyTunes\\Media\\np_%02d.tga"
local ICONS = "Interface\\AddOns\\CozyTunes\\Media\\icons.tga"
local FADE = "Interface\\AddOns\\CozyTunes\\Media\\fade.tga"
local INFO_A = "Interface\\AddOns\\CozyTunes\\Media\\ia_%02d.tga"
local INFO_B = "Interface\\AddOns\\CozyTunes\\Media\\ib_%02d.tga"
local CHAT_PATH = "Interface\\AddOns\\CozyTunes\\Media\\chat_%02d.tga"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ATLAS_W, ATLAS_H = 1024, 128
local ROW = { title = { 0, 36 }, artist = { 36, 28 }, line = { 64, 28 } }
local ICON_ROW, ICON_PX = 92, 36

local CMD_PLAYPAUSE, CMD_NEXT, CMD_PREV = 1, 2, 3
local SIGNATURE = 5

local band, bxor, rshift = bit.band, bit.bxor, bit.rshift
local floor, min, max = math.floor, math.min, math.max

---------------------------------------------------------------------------
-- Themes
---------------------------------------------------------------------------
local function hex(s)
	return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 }
end

local THEMES = {
	{ id = "cozy",       name = "Cozy",             bg = hex("1f1b28"), bgAlpha = 0.92, border = "thin",    borderColor = hex("c4a062"), title = hex("f4eee4"), artist = hex("bab0cc"), accent = hex("c4a062") },
	{ id = "blizzard",   name = "Azeroth",          bg = hex("000000"), bgAlpha = 0.80, border = "tooltip", borderColor = hex("ffffff"), title = hex("ffd100"), artist = hex("e6e6e6"), accent = hex("ffd100") },
	{ id = "parchment",  name = "Parchment",        bg = hex("e3cfa3"), bgAlpha = 0.95, border = "tooltip", borderColor = hex("8a6a3a"), title = hex("3b2410"), artist = hex("6b4c24"), accent = hex("7a4f1c"), noShadow = true },
	{ id = "midnight",   name = "Midnight Glass",   bg = hex("0b0e16"), bgAlpha = 0.60, border = "none",    borderColor = hex("000000"), title = hex("ffffff"), artist = hex("9aa6bd"), accent = hex("6fb2ff") },
	{ id = "catppuccin", name = "Catppuccin Mocha", bg = hex("1e1e2e"), bgAlpha = 0.95, border = "thin",    borderColor = hex("cba6f7"), title = hex("cdd6f4"), artist = hex("a6adc8"), accent = hex("cba6f7") },
	{ id = "rosepine",   name = "Rose Pine",        bg = hex("191724"), bgAlpha = 0.95, border = "thin",    borderColor = hex("ebbcba"), title = hex("e0def4"), artist = hex("908caa"), accent = hex("ebbcba") },
	{ id = "tokyo",      name = "Tokyo Night",      bg = hex("1a1b26"), bgAlpha = 0.95, border = "thin",    borderColor = hex("7aa2f7"), title = hex("c0caf5"), artist = hex("9aa5ce"), accent = hex("7aa2f7") },
	{ id = "dracula",    name = "Dracula",          bg = hex("282a36"), bgAlpha = 0.95, border = "thin",    borderColor = hex("bd93f9"), title = hex("f8f8f2"), artist = hex("a4a9c8"), accent = hex("ff79c6") },
	{ id = "nord",       name = "Nord",             bg = hex("2e3440"), bgAlpha = 0.95, border = "thin",    borderColor = hex("88c0d0"), title = hex("eceff4"), artist = hex("a9b4c4"), accent = hex("88c0d0") },
	{ id = "forest",     name = "Elwynn",           bg = hex("17241b"), bgAlpha = 0.92, border = "thin",    borderColor = hex("7fae6e"), title = hex("eef3e2"), artist = hex("a9c3a0"), accent = hex("9ccf7f") },
	{ id = "minimal",    name = "Minimal",          bg = hex("000000"), bgAlpha = 0.00, border = "none",    borderColor = hex("000000"), title = hex("ffffff"), artist = hex("d0d0d0"), accent = hex("ffffff") },
	{ id = "custom",     name = "Custom" },
}
local THEME_BY_ID = {}
for _, t in ipairs(THEMES) do THEME_BY_ID[t.id] = t end

local LAYOUTS = {
	{ id = "card", name = "Card" },
	{ id = "bar",  name = "Bar" },
	{ id = "text", name = "Text only" },
	{ id = "chat", name = "Chat tab bar" },
}
local BORDERS = {
	{ id = "theme",   name = "Theme default" },
	{ id = "thin",    name = "Thin line" },
	{ id = "tooltip", name = "WoW tooltip" },
	{ id = "none",    name = "None" },
}
local FONTS = {
	{ id = "segoe",       name = "Segoe UI" },
	{ id = "bahnschrift", name = "Bahnschrift" },
	{ id = "georgia",     name = "Georgia" },
	{ id = "palatino",    name = "Palatino" },
	{ id = "trebuchet",   name = "Trebuchet" },
	{ id = "consolas",    name = "Consolas" },
	{ id = "chat",        name = "WoW chat (Arial Narrow)" },
}
local SONG_COLORS = {
	{ id = "white",  name = "White" },
	{ id = "gold",   name = "Gold" },
	{ id = "theme",  name = "Theme title" },
	{ id = "accent", name = "Theme accent" },
}

local defaults = {
	shown = true, locked = false, scale = 1, point = nil,
	layout = "card", theme = "cozy", border = "theme", font = "segoe",
	width = { card = 230, bar = 290, text = 260 },
	bgAlpha = nil,                 -- nil = theme default
	showArtist = true, showButtons = true, buttonsOnHover = false, showState = true,
	shadow = true, fadeText = true,
	idleFade = false, idleAlpha = 0.35,
	hideCombat = false, textClick = true, wheelSkip = true,
	announce = false, chatFrame = 1, chatFade = true, songColor = "white",
	custom = nil,
}

local db
local helperOK = false

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffc9a45cCozyTunes|r: " .. msg)
end

local function CopyColor(c) return { c[1], c[2], c[3] } end

local function Theme()
	if db.theme == "custom" and db.custom then return db.custom end
	return THEME_BY_ID[db.theme] or THEME_BY_ID.cozy
end

---------------------------------------------------------------------------
-- Pixel mark (addon -> helper)
---------------------------------------------------------------------------
local marker = CreateFrame("Frame", "CozyTunesMarker") -- parentless: survives Alt+Z
marker:SetFrameStrata("TOOLTIP")
marker:SetToplevel(true)
marker:SetFrameLevel(9000)
marker:EnableMouse(false)

-- 6 cells of 3x3 physical pixels, very dark, only visible for a moment after a press:
-- [low ref][high ref][command][sequence high][sequence low][checksum], 1 bit per channel.
local MARK_LOW, MARK_HIGH = 10 / 255, 34 / 255
local MARK_CELLS, MARK_PX = 6, 3
local cells = {}
for i = 0, MARK_CELLS - 1 do
	local t = marker:CreateTexture(nil, "OVERLAY")
	t:SetColorTexture(MARK_LOW, MARK_LOW, MARK_LOW, 1)
	cells[i] = t
end
marker:Hide()

local function SetCell(i, v)
	cells[i]:SetColorTexture(
		band(rshift(v, 2), 1) == 1 and MARK_HIGH or MARK_LOW,
		band(rshift(v, 1), 1) == 1 and MARK_HIGH or MARK_LOW,
		band(v, 1) == 1 and MARK_HIGH or MARK_LOW, 1)
end

-- Always the exact bottom-left corner of the game image, in physical pixels,
-- whatever the resolution, UI scale or window size.
local function UpdateMarkerGeometry()
	local _, physH = GetPhysicalScreenSize()
	if not physH or physH <= 0 then return end
	local screenUnits = WorldFrame:GetHeight() * WorldFrame:GetEffectiveScale()
	local px = screenUnits / physH / marker:GetEffectiveScale()
	marker:ClearAllPoints()
	marker:SetPoint("BOTTOMLEFT", WorldFrame, "BOTTOMLEFT", 0, 0)
	marker:SetSize(MARK_CELLS * MARK_PX * px, MARK_PX * px)
	for i = 0, MARK_CELLS - 1 do
		cells[i]:ClearAllPoints()
		cells[i]:SetPoint("BOTTOMLEFT", marker, "BOTTOMLEFT", MARK_PX * i * px, 0)
		cells[i]:SetSize(MARK_PX * px, MARK_PX * px)
		if cells[i].SetSnapToPixelGrid then
			cells[i]:SetSnapToPixelGrid(true)
			cells[i]:SetTexelSnappingBias(0)
		end
	end
end

local seq = math.random(0, 63)
local queue = {}
local lastChange = 0

local function ShowMark(cmd)
	local sh, sl = floor(seq / 8), seq % 8
	SetCell(0, 0)
	SetCell(1, 7)
	SetCell(2, cmd)
	SetCell(3, sh)
	SetCell(4, sl)
	SetCell(5, band(bxor(bxor(bxor(cmd, sh), sl), SIGNATURE), 7))
	marker:Show()
end

local driver = CreateFrame("Frame")       -- runs while the mark itself is hidden
driver:SetScript("OnUpdate", function()
	local now = GetTime()
	if #queue > 0 and now - lastChange >= 0.15 then
		seq = (seq + 1) % 64
		ShowMark(table.remove(queue, 1))
		lastChange = now
	elseif #queue == 0 and marker:IsShown() and now - lastChange > 0.35 then
		marker:Hide()
	end
end)

function CozyTunes_Command(cmd)
	if #queue < 4 then table.insert(queue, cmd) end
end

---------------------------------------------------------------------------
-- Double-buffered slot layers (helper image regions)
---------------------------------------------------------------------------
local slotLayers = {}

-- Two textures per layer: the new image loads on top while the old one stays visible.
local function NewSlotLayer(holder, sub, ox, oy)
	local o = { t = {}, front = 1, sub = sub, tc = { 0, 1, 0, 1 } }
	for i = 1, 2 do
		local tx = holder:CreateTexture(nil, "ARTWORK", nil, sub)
		tx:SetPoint("TOPLEFT", holder, "TOPLEFT", ox or 0, oy or 0)
		tx:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", ox or 0, oy or 0)
		o.t[i] = tx
	end
	slotLayers[#slotLayers + 1] = o
	return o
end

local function LayerTexCoord(o, l, r, t, b)
	o.tc[1], o.tc[2], o.tc[3], o.tc[4] = l, r, t, b
	o.t[1]:SetTexCoord(l, r, t, b)
	o.t[2]:SetTexCoord(l, r, t, b)
end

local function LayerColor(o, c, a)
	o.t[1]:SetVertexColor(c[1], c[2], c[3], a or 1)
	o.t[2]:SetVertexColor(c[1], c[2], c[3], a or 1)
end

local function LayerShown(o, shown)
	o.t[1]:SetShown(shown)
	o.t[2]:SetShown(shown)
end

local function LayerMask(o, mask, on)
	if (o.masked or false) == on then return end
	for i = 1, 2 do
		if on then o.t[i]:AddMaskTexture(mask) else o.t[i]:RemoveMaskTexture(mask) end
	end
	o.masked = on
end

local function UpdateSlots(path)
	for _, o in ipairs(slotLayers) do
		local back = 3 - o.front
		o.t[o.front]:SetDrawLayer("ARTWORK", o.sub)
		o.t[back]:SetDrawLayer("ARTWORK", o.sub + 1)
		o.t[back]:SetTexture(path)
		o.t[back]:SetTexCoord(o.tc[1], o.tc[2], o.tc[3], o.tc[4])
		o.front = back
	end
end

---------------------------------------------------------------------------
-- Card
---------------------------------------------------------------------------
local card = CreateFrame("Frame", "CozyTunesFrame", UIParent, "BackdropTemplate")
card:SetClampedToScreen(true)
card:SetMovable(true)
card:EnableMouse(true)
card:EnableMouseWheel(true)
card:RegisterForDrag("LeftButton")
card:SetFrameStrata("MEDIUM")

-- Text block: title / artist / single line, each with shadow + fade mask
local function NewTextBox(rowKey)
	local box = CreateFrame("Frame", nil, card)
	box.row = ROW[rowKey]
	box.shadow = NewSlotLayer(box, -4, 1, -1)
	box.main = NewSlotLayer(box, 2, 0, 0)
	if box.CreateMaskTexture then
		box.mask = box:CreateMaskTexture()
		box.mask:SetTexture(FADE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		box.mask:SetAllPoints(box)
	end
	return box
end

local titleBox = NewTextBox("title")
local artistBox = NewTextBox("artist")
local lineBox = NewTextBox("line")

-- Crop the atlas row so the text keeps its proportions inside the box.
local function FitTextBox(box)
	local w, h = box:GetSize()
	if not w or not h or h <= 0 then return end
	local rowTop, rowH = box.row[1], box.row[2]
	local right = min(1, (w * rowH / h) / ATLAS_W)
	local t, b = rowTop / ATLAS_H, (rowTop + rowH) / ATLAS_H
	LayerTexCoord(box.main, 0, right, t, b)
	LayerTexCoord(box.shadow, 0, right, t, b)
end

-- State icon (animated by cycling 4 frames the helper draws)
local stateBox = CreateFrame("Frame", nil, card)
stateBox.layer = NewSlotLayer(stateBox, 2, 0, 0)
stateBox.static = stateBox:CreateTexture(nil, "ARTWORK", nil, 0)
stateBox.static:SetAllPoints()
stateBox.static:SetTexture(ICONS)
stateBox.static:SetTexCoord(4 * 64 / 512, 5 * 64 / 512, 0, 1)   -- note
local stateFrame, stateElapsed = 0, 0

local function SetStateFrame(f)
	local l = ICON_PX * (f + 1) / ATLAS_W
	LayerTexCoord(stateBox.layer, l, l + ICON_PX / ATLAS_W, ICON_ROW / ATLAS_H, 1)
end
SetStateFrame(0)

-- Buttons
local buttons = CreateFrame("Frame", nil, card)
buttons:SetFrameLevel(card:GetFrameLevel() + 5)

local function MakeButton(cmd, label, iconIndex)
	local b = CreateFrame("Button", nil, buttons)
	b:RegisterForClicks("LeftButtonUp")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("CENTER")
	b.icon:SetTexture(ICONS)
	b.icon:SetTexCoord(iconIndex * 64 / 512, (iconIndex + 1) * 64 / 512, 0, 1)
	b:SetScript("OnClick", function() CozyTunes_Command(cmd) end)
	b:SetScript("OnEnter", function(self)
		self.icon:SetAlpha(1)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(label)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(self)
		self.icon:SetAlpha(0.85)
		GameTooltip:Hide()
	end)
	b.icon:SetAlpha(0.85)
	return b
end

local btnPrev = MakeButton(CMD_PREV, "Previous", 0)
local btnPlay = MakeButton(CMD_PLAYPAUSE, "Play / Pause", 1)
local btnNext = MakeButton(CMD_NEXT, "Next", 3)
-- Dynamic play/pause glyph from the helper (shows pause while playing)
btnPlay.dyn = NewSlotLayer(btnPlay, 2, 0, 0)
LayerTexCoord(btnPlay.dyn, 0, ICON_PX / ATLAS_W, ICON_ROW / ATLAS_H, 1)
for i = 1, 2 do
	btnPlay.dyn.t[i]:ClearAllPoints()
	btnPlay.dyn.t[i]:SetPoint("CENTER")
end

-- Message when the helper is missing
local msg = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
msg:SetJustifyH("LEFT")
msg:SetWordWrap(false)
msg:SetText("Helper not running  |cff888888/ctunes status|r")

---------------------------------------------------------------------------
-- Chat tab bar anchor
---------------------------------------------------------------------------
local chatTab

local function ChatTarget()
	local cf = _G["ChatFrame" .. (db.chatFrame or 1)] or ChatFrame1
	local list = { cf }
	local dock = GENERAL_CHAT_DOCK and GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES
	if dock then
		for _, f in ipairs(dock) do
			if f == cf then list = dock break end
		end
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
	local w = (r1 * cf:GetEffectiveScale() - r0 * tab:GetEffectiveScale()) / card:GetEffectiveScale() - 10
	return max(120, floor(w))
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

local function SizeButton(b, size, iconSize)
	b:SetSize(size, size)
	b.icon:SetSize(iconSize, iconSize)
	if b.dyn then
		for i = 1, 2 do b.dyn.t[i]:SetSize(iconSize * 1.15, iconSize * 1.15) end
	end
end

local function ApplyTheme()
	local th = Theme()
	local layout = db.layout
	local style = db.border ~= "theme" and db.border or th.border or "thin"
	local bgA = db.bgAlpha or th.bgAlpha or 0.9
	if layout == "text" or layout == "chat" then
		card:ClearBackdrop()
	else
		card:SetBackdrop(BACKDROPS[style] or BACKDROPS.thin)
		card:SetBackdropColor(th.bg[1], th.bg[2], th.bg[3], bgA)
		if style ~= "none" then
			card:SetBackdropBorderColor(th.borderColor[1], th.borderColor[2], th.borderColor[3], style == "tooltip" and 1 or 0.9)
		end
	end

	local shadow = db.shadow and not th.noShadow
	for _, box in ipairs({ titleBox, artistBox, lineBox }) do
		LayerColor(box.main, box == artistBox and th.artist or th.title)
		LayerColor(box.shadow, { 0, 0, 0 }, 0.85)
		LayerShown(box.shadow, shadow)
		if box.mask then
			LayerMask(box.main, box.mask, db.fadeText)
			LayerMask(box.shadow, box.mask, db.fadeText)
		end
	end
	LayerColor(stateBox.layer, th.accent)
	stateBox.static:SetVertexColor(th.accent[1], th.accent[2], th.accent[3])
	for _, b in ipairs({ btnPrev, btnPlay, btnNext }) do
		b.icon:SetVertexColor(th.title[1], th.title[2], th.title[3])
	end
	LayerColor(btnPlay.dyn, th.title)
end

local function ApplyLayout()
	local layout = db.layout
	local isChat = layout == "chat"
	card:SetScale(db.scale)
	local w = isChat and ChatStripWidth() or db.width[layout] or 240
	local pad = (layout == "text" or isChat) and 0 or 7
	local h, stateSize, btn
	if layout == "card" then
		h, stateSize, btn = 44, 16, { 16, 20, 10, 13 }
	elseif layout == "bar" then
		h, stateSize, btn = 22, 13, { 14, 16, 8, 10 }
	elseif isChat then
		h, stateSize, btn = 18, 11, { 14, 16, 9, 11 }
	else
		h, stateSize, btn = 16, 12, nil
	end
	card:SetSize(w, h)
	card.layoutWidth = w

	local left, right = pad, pad
	local showButtons = btn and db.showButtons
	buttons:SetShown(showButtons and true or false)
	if showButtons then
		SizeButton(btnPrev, btn[1], btn[3])
		SizeButton(btnPlay, btn[2], btn[4])
		SizeButton(btnNext, btn[1], btn[3])
		btnPrev:ClearAllPoints()
		btnPlay:ClearAllPoints()
		btnNext:ClearAllPoints()
		if isChat then          -- chat: buttons first, like part of the tab bar
			btnPrev:SetPoint("LEFT", card, "LEFT", 0, 0)
			btnPlay:SetPoint("LEFT", btnPrev, "RIGHT", 0, 0)
			btnNext:SetPoint("LEFT", btnPlay, "RIGHT", 0, 0)
			left = btn[1] * 2 + btn[2] + 6
		else
			btnNext:SetPoint("RIGHT", card, "RIGHT", -pad + 2, 0)
			btnPlay:SetPoint("RIGHT", btnNext, "LEFT", 0, 0)
			btnPrev:SetPoint("RIGHT", btnPlay, "LEFT", 0, 0)
			right = pad + btn[1] * 2 + btn[2] + 4
		end
		buttons:SetAllPoints(card)
		btnPlay.icon:SetShown(not helperOK)
		LayerShown(btnPlay.dyn, helperOK)
	end

	-- state icon
	stateBox:ClearAllPoints()
	stateBox:SetShown(db.showState)
	if db.showState then
		stateBox:SetSize(stateSize, stateSize)
		stateBox:SetPoint("LEFT", card, "LEFT", left, 0)
		left = left + stateSize + ((layout == "text" or isChat) and 4 or 6)
	end
	stateBox.static:SetShown(not helperOK)
	LayerShown(stateBox.layer, helperOK)

	-- text
	local textW = max(40, w - left - right)
	titleBox:Hide(); artistBox:Hide(); lineBox:Hide()
	if layout == "card" then
		titleBox:ClearAllPoints()
		titleBox:Show()
		if db.showArtist then
			titleBox:SetSize(textW, 14)
			titleBox:SetPoint("TOPLEFT", card, "TOPLEFT", left, -7)
			artistBox:ClearAllPoints()
			artistBox:SetSize(textW, 11)
			artistBox:SetPoint("TOPLEFT", titleBox, "BOTTOMLEFT", 0, -3)
			artistBox:Show()
		else
			titleBox:SetSize(textW, 15)
			titleBox:SetPoint("LEFT", card, "LEFT", left, 0)
		end
	else
		lineBox:ClearAllPoints()
		lineBox:SetSize(textW, (layout == "bar" or isChat) and 12 or 13)
		lineBox:SetPoint("LEFT", card, "LEFT", left, 0)
		lineBox:Show()
	end
	FitTextBox(titleBox); FitTextBox(artistBox); FitTextBox(lineBox)

	msg:ClearAllPoints()
	msg:SetPoint("LEFT", card, "LEFT", left, 0)
	msg:SetWidth(textW)
	msg:SetShown(not helperOK)
	titleBox:SetAlpha(helperOK and 1 or 0)
	artistBox:SetAlpha(helperOK and 1 or 0)
	lineBox:SetAlpha(helperOK and 1 or 0)

	ApplyTheme()
end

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
	card:SetShown(db.shown and not (db.hideCombat and inCombat))
end

local function ApplyAll()
	ApplyLayout()
	ApplyPosition()
	UpdateVisibility()
end

function CozyTunes_Toggle()
	db.shown = not db.shown
	UpdateVisibility()
end

---------------------------------------------------------------------------
-- Card interaction
---------------------------------------------------------------------------
local OpenSettings -- defined below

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
	if button == "RightButton" then
		OpenSettings()
	elseif button == "LeftButton" and db.textClick then
		CozyTunes_Command(CMD_PLAYPAUSE)
	end
end)
card:SetScript("OnMouseWheel", function(_, delta)
	if db.wheelSkip then CozyTunes_Command(delta > 0 and CMD_NEXT or CMD_PREV) end
end)
card:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:AddLine("CozyTunes")
	if db.textClick then GameTooltip:AddLine("Left-click: Play / Pause", 1, 1, 1) end
	if db.wheelSkip then GameTooltip:AddLine("Mouse wheel: Next / Previous", 1, 1, 1) end
	GameTooltip:AddLine("Right-click: Settings", 1, 1, 1)
	if not db.locked and db.layout ~= "chat" then GameTooltip:AddLine("Drag to move", 0.7, 0.7, 0.7) end
	GameTooltip:Show()
end)
card:SetScript("OnLeave", function() GameTooltip:Hide() end)

local lastSecond, hoverElapsed, curAlpha = nil, 0, 1
card:SetScript("OnUpdate", function(self, elapsed)
	local t = time()
	if t ~= lastSecond then
		lastSecond = t
		UpdateSlots(SLOT_PATH:format(t % SLOTS))
	end
	stateElapsed = stateElapsed + elapsed
	if stateElapsed > 0.17 then
		stateElapsed = 0
		stateFrame = (stateFrame + 1) % 4
		SetStateFrame(stateFrame)
	end
	hoverElapsed = hoverElapsed + elapsed
	if hoverElapsed > 0.05 then
		hoverElapsed = 0
		local over = self:IsMouseOver()
		local target = (db.idleFade and not over) and db.idleAlpha or 1
		if db.layout == "chat" and db.chatFade and chatTab and not over then
			target = min(target, max(chatTab:GetAlpha(), 0))
		end
		curAlpha = curAlpha + (target - curAlpha) * 0.35
		if math.abs(curAlpha - target) < 0.01 then curAlpha = target end
		self:SetAlpha(curAlpha)
		if db.buttonsOnHover then
			buttons:SetAlpha(over and 1 or 0)
		else
			buttons:SetAlpha(1)
		end
	end
end)

---------------------------------------------------------------------------
-- Helper status
---------------------------------------------------------------------------
local function HelperState()
	local s = CozyTunesHelperStatus
	if type(s) ~= "table" or not s.heartbeat then return "missing" end
	if time() - s.heartbeat > 300 then return "stale", s end
	return "ok", s
end

local function HelperText()
	local state, s = HelperState()
	if state == "ok" then
		return ("|cff7ecc96Helper %s connected|r"):format(s.version or "?")
	elseif state == "stale" then
		return "|cffffb050Helper not running.|r Start it once, then /reload."
	end
	return "|cffff6060Helper not found.|r Run Interface\\AddOns\\CozyTunes\\Helper\\CozyTunesHelper.exe once, then /reload."
end

---------------------------------------------------------------------------
-- Size probes, chat announcements, chat strip upkeep
---------------------------------------------------------------------------
local probe = CreateFrame("Frame")          -- parentless, always running
probe:SetFrameStrata("BACKGROUND")
probe:SetSize(1, 1)
probe:SetPoint("BOTTOMLEFT", WorldFrame, "BOTTOMLEFT", 0, 0)
local probeA = probe:CreateTexture(nil, "BACKGROUND")
probeA:SetPoint("BOTTOMLEFT")
local probeB = probe:CreateTexture(nil, "BACKGROUND")
probeB:SetPoint("BOTTOMLEFT")

local info = { serial = nil, width = nil, candidate = nil, seen = 0, raw = "" }

local function SongColor()
	local th = Theme()
	local c = db.songColor == "gold" and { 1, 0.82, 0 } or db.songColor == "theme" and th.title
		or db.songColor == "accent" and th.accent or { 1, 1, 1 }
	return floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5)
end

local function Announce(n, w, isTest)
	local cf = _G["ChatFrame" .. (db.chatFrame or 1)] or DEFAULT_CHAT_FRAME
	local _, size = cf:GetFont()
	size = size or 14
	local h = floor(size * 32 / 22 + 0.5)
	local iw = max(1, floor(h * w / 32 + 0.5))
	local r, g, b = SongColor()
	local a = Theme().accent
	local song = ("|T" .. CHAT_PATH .. ":%d:%d:0:-1:1024:32:0:%d:0:32:%d:%d:%d|t"):format(n, h, iw, w, r, g, b)
	cf:AddMessage(("|cff%02x%02x%02x[CozyTunes]|r Now playing: %s%s"):format(
		floor(a[1] * 255), floor(a[2] * 255), floor(a[3] * 255), song, isTest and " |cff888888(test)|r" or ""))
end

local function ReadProbes()
	local wa, ha = probeA:GetSize()
	local wb, hb = probeB:GetSize()
	info.raw = ("A %.1fx%.1f  B %.1fx%.1f"):format(wa or 0, ha or 0, wb or 0, hb or 0)
	if not wa or not ha or not wb or not hb or ha <= 0 or hb <= 0 or wa <= 0 or wb <= 0 then return end
	local width = floor(16 * wa / ha + 0.5)
	local serial = floor(wb / hb + 0.5) - 1
	if serial < 0 or serial > 19 then return end
	local key = serial * 10000 + width
	if info.candidate ~= key then        -- wait until both images agree for a moment
		info.candidate, info.seen = key, 0
		return
	end
	info.seen = info.seen + 1
	if info.seen ~= 3 then return end
	local changed = info.serial ~= nil and (serial ~= info.serial or (info.width <= 20 and width > 20))
	local firstReal = info.serial == nil and width > 20
	info.serial, info.width = serial, width
	if (changed or firstReal) and width > 20 and db.announce and helperOK then
		Announce(serial, width)
	end
end

local probeSecond, probeElapsed, chatElapsed = nil, 0, 0
probe:SetScript("OnUpdate", function(_, elapsed)
	if not db then return end
	local t = time()
	if t ~= probeSecond then
		probeSecond = t
		local slot = t % SLOTS
		probeA:SetTexture(INFO_A:format(slot))
		probeB:SetTexture(INFO_B:format(slot))
	end
	probeElapsed = probeElapsed + elapsed
	if probeElapsed > 0.1 then
		probeElapsed = 0
		ReadProbes()
	end
	chatElapsed = chatElapsed + elapsed
	if chatElapsed > 0.5 and db.layout == "chat" then
		chatElapsed = 0
		local _, tab = ChatTarget()
		if tab ~= chatTab or math.abs(ChatStripWidth() - (card.layoutWidth or 0)) > 2 then
			ApplyLayout()
			ApplyPosition()
		end
	end
end)

---------------------------------------------------------------------------
-- Macros
---------------------------------------------------------------------------
local MACROS = {
	{ name = "CozyTunes Play", icon = "INV_Misc_Drum_01",  body = "/ctunes play", label = "Play / Pause", tex = 1 },
	{ name = "CozyTunes Prev", icon = "Misc_ArrowLeft",    body = "/ctunes prev", label = "Previous",     tex = 0 },
	{ name = "CozyTunes Next", icon = "Misc_ArrowRight",   body = "/ctunes next", label = "Next",         tex = 3 },
	{ name = "CozyTunes Card", icon = "INV_Misc_Note_01",  body = "/ctunes",      label = "Show / hide",  tex = 4 },
}

local function EnsureMacro(m)
	if GetMacroIndexByName(m.name) > 0 then return true end
	if InCombatLockdown() then
		Print("Macros can't be created in combat.")
		return false
	end
	local numAccount = GetNumMacros()
	if numAccount >= (MAX_ACCOUNT_MACROS or 120) then
		Print("Your general macro list is full.")
		return false
	end
	local ok = pcall(CreateMacro, m.name, m.icon, m.body, nil)
	if not ok or GetMacroIndexByName(m.name) == 0 then
		ok = pcall(CreateMacro, m.name, "INV_MISC_QUESTIONMARK", m.body, nil)
	end
	return GetMacroIndexByName(m.name) > 0
end

local function CreateAllMacros()
	local n = 0
	for _, m in ipairs(MACROS) do
		if EnsureMacro(m) then n = n + 1 end
	end
	Print(("%d macros ready (General macros). Drag them from the settings or the macro window onto your action bars."):format(n))
end

---------------------------------------------------------------------------
-- Settings panel
---------------------------------------------------------------------------
local panel = CreateFrame("Frame", "CozyTunesSettingsPanel")
panel.name = "CozyTunes"
local scroll = CreateFrame("ScrollFrame", nil, panel)
scroll:SetPoint("TOPLEFT", 0, -2)
scroll:SetPoint("BOTTOMRIGHT", -10, 2)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(640, 760)
scroll:SetScrollChild(content)
local thumb = panel:CreateTexture(nil, "OVERLAY")
thumb:SetColorTexture(1, 0.82, 0, 0.35)
thumb:SetWidth(3)
local function UpdateThumb()
	local viewH, total = scroll:GetHeight() or 1, content:GetHeight()
	local maxS = max(0, total - viewH)
	thumb:SetShown(maxS > 1)
	if maxS <= 1 then return end
	local h = max(20, viewH * viewH / total)
	thumb:SetHeight(h)
	thumb:ClearAllPoints()
	thumb:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -3, -2 - (viewH - h) * scroll:GetVerticalScroll() / maxS)
end
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
	local maxS = max(0, content:GetHeight() - self:GetHeight())
	self:SetVerticalScroll(min(maxS, max(0, self:GetVerticalScroll() - delta * 40)))
	UpdateThumb()
end)
scroll:SetScript("OnSizeChanged", function(self, w)
	if w and w > 0 then content:SetWidth(w) end
	UpdateThumb()
end)
local controls = {}
local settingsCategory

local function Refresh()
	for _, c in ipairs(controls) do c:Refresh() end
end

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
	return fs
end

local function Check(label, x, y, get, set, layoutChange)
	local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	cb:SetPoint("TOPLEFT", x - 3, y)
	local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	fs:SetText(label)
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		Changed(layoutChange)
	end)
	cb.Refresh = function(self) self:SetChecked(get()) end
	controls[#controls + 1] = cb
	return cb
end

local function Cycle(label, x, y, list, get, set, layoutChange)
	local f = CreateFrame("Frame", nil, content)
	f:SetSize(270, 40)
	f:SetPoint("TOPLEFT", x, y)
	local fs = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT")
	fs:SetText(label)
	local prev = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	prev:SetSize(24, 20)
	prev:SetPoint("TOPLEFT", 0, -15)
	prev:SetText("<")
	local nextB = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	nextB:SetSize(24, 20)
	nextB:SetPoint("TOPLEFT", 196, -15)
	nextB:SetText(">")
	local value = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	value:SetPoint("LEFT", prev, "RIGHT", 4, 0)
	value:SetPoint("RIGHT", nextB, "LEFT", -4, 0)
	local function items() return type(list) == "function" and list() or list end
	local function step(d)
		local l = items()
		local cur = get()
		local idx = 1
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
	return f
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
	s:SetScript("OnValueChanged", function(_, v)
		v = floor(v / step + 0.5) * step
		fs:SetText(label .. ":  |cffffffff" .. fmt(v) .. "|r")
		if busy then return end
		set(v)
		if layoutChange then ApplyLayout() else ApplyTheme() end
	end)
	f.Refresh = function()
		busy = true
		s:SetValue(get())
		busy = false
		local v = floor(get() / step + 0.5) * step
		fs:SetText(label .. ":  |cffffffff" .. fmt(v) .. "|r")
	end
	controls[#controls + 1] = f
	return f
end

local function Button(label, x, y, w, fn)
	local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
	b:SetSize(w, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:SetText(label)
	b:SetScript("OnClick", fn)
	return b
end

local function EnsureCustom()
	if db.theme ~= "custom" or not db.custom then
		local th = Theme()
		db.custom = {
			name = "Custom", bg = CopyColor(th.bg), bgAlpha = th.bgAlpha, border = th.border,
			borderColor = CopyColor(th.borderColor), title = CopyColor(th.title),
			artist = CopyColor(th.artist), accent = CopyColor(th.accent),
		}
		db.theme = "custom"
	end
end

local function OpenColor(key)
	EnsureCustom()
	local c = db.custom[key]
	local old = { c[1], c[2], c[3] }
	local function apply(r, g, b)
		c[1], c[2], c[3] = r, g, b
		Changed(false)
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({
			r = c[1], g = c[2], b = c[3], hasOpacity = false,
			swatchFunc = function() apply(ColorPickerFrame:GetColorRGB()) end,
			cancelFunc = function() apply(old[1], old[2], old[3]) end,
		})
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func = function() apply(ColorPickerFrame:GetColorRGB()) end
		ColorPickerFrame.cancelFunc = function() apply(old[1], old[2], old[3]) end
		ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
	Changed(false)
end

local function Swatches(x, y)
	local f = CreateFrame("Frame", nil, content)
	f:SetSize(280, 40)
	f:SetPoint("TOPLEFT", x, y)
	local fs = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT")
	fs:SetText("Colors  |cff999999(click to customize)|r")
	local keys = { { "bg", "Background" }, { "borderColor", "Border" }, { "title", "Title" }, { "artist", "Artist" }, { "accent", "Accent" } }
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
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(k[2])
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		sw[i] = { b, k[1] }
	end
	f.Refresh = function()
		local th = Theme()
		for _, s in ipairs(sw) do
			local c = th[s[2]]
			s[1]:SetBackdropColor(c[1], c[2], c[3], 1)
		end
	end
	controls[#controls + 1] = f
end

local function MacroIcons(x, y)
	local f = CreateFrame("Frame", nil, content)
	f:SetSize(280, 44)
	f:SetPoint("TOPLEFT", x, y)
	for i, m in ipairs(MACROS) do
		local b = CreateFrame("Button", nil, f, "BackdropTemplate")
		b:SetSize(32, 32)
		b:SetPoint("TOPLEFT", (i - 1) * 40, 0)
		b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		b:SetBackdropColor(0.1, 0.1, 0.12, 0.9)
		b:SetBackdropBorderColor(1, 0.82, 0, 0.6)
		local tx = b:CreateTexture(nil, "ARTWORK")
		tx:SetSize(20, 20)
		tx:SetPoint("CENTER")
		tx:SetTexture(ICONS)
		tx:SetTexCoord(m.tex * 64 / 512, (m.tex + 1) * 64 / 512, 0, 1)
		b:RegisterForDrag("LeftButton")
		local function pick()
			if EnsureMacro(m) then PickupMacro(m.name) end
		end
		b:SetScript("OnDragStart", pick)
		b:SetScript("OnClick", pick)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(m.label)
			GameTooltip:AddLine("Drag onto an action bar", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
end

local function BuildPanel()
	local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("CozyTunes |cff999999" .. VERSION .. "|r")
	local helperLine = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	helperLine:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	helperLine:SetWidth(580)
	helperLine:SetJustifyH("LEFT")
	controls[#controls + 1] = { Refresh = function() helperLine:SetText(HelperText()) end }

	local L, R = 16, 316
	local y = -64
	Header("Look", L, y)
	Cycle("Layout", L, y - 18, LAYOUTS, function() return db.layout end, function(v) db.layout = v end, true)
	Cycle("Theme", L, y - 60, THEMES, function() return db.theme end, function(v)
		if v == "custom" then EnsureCustom() else db.theme = v end
	end, true)
	Cycle("Border", L, y - 102, BORDERS, function() return db.border end, function(v) db.border = v end, true)
	Cycle("Font  |cff999999(applies after /reload)|r", L, y - 144, FONTS, function() return db.font end, function(v) db.font = v end, false)
	Button("Reload UI", L + 226, y - 159, 60, ReloadUI)
	Swatches(L, y - 186)
	Slider("Scale", L, y - 228, 0.5, 2, 0.05, function() return db.scale end, function(v) db.scale = v end,
		function(v) return ("%d%%"):format(floor(v * 100 + 0.5)) end, true)
	Slider("Width", L, y - 270, 120, 520, 5, function() return db.width[db.layout] or card.layoutWidth or 240 end,
		function(v) if db.layout ~= "chat" then db.width[db.layout] = v end end,
		function(v) return tostring(v) end, true)
	Slider("Background opacity", L, y - 312, 0, 1, 0.05, function() return db.bgAlpha or Theme().bgAlpha or 0.9 end,
		function(v) db.bgAlpha = v end, function(v) return ("%d%%"):format(floor(v * 100 + 0.5)) end, false)
	Slider("Idle opacity", L, y - 354, 0.05, 1, 0.05, function() return db.idleAlpha end, function(v) db.idleAlpha = v end,
		function(v) return ("%d%%"):format(floor(v * 100 + 0.5)) end, false)
	Button("Reset look", L, y - 400, 100, function()
		db.layout, db.theme, db.border, db.bgAlpha, db.scale = "card", "cozy", "theme", nil, 1
		db.width = { card = 230, bar = 290, text = 260 }
		Changed(true)
	end)
	Button("Reset position", L + 106, y - 400, 110, function()
		db.point = nil
		ApplyPosition()
	end)

	local cyL = y - 440
	Header("Chat", L, cyL)
	Check("Announce new songs in chat", L, cyL - 20, function() return db.announce end, function(v) db.announce = v end, false)
	Check("Fade with the chat tabs (Chat tab bar layout)", L, cyL - 44, function() return db.chatFade end, function(v) db.chatFade = v end, false)
	Cycle("Chat window", L, cyL - 72, function()
		local l = {}
		for i = 1, (NUM_CHAT_WINDOWS or 10) do
			local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
			if name and name ~= "" and (shown or docked or i == 1) then l[#l + 1] = { id = i, name = i .. ": " .. name } end
		end
		if #l == 0 then l[1] = { id = 1, name = "1" } end
		return l
	end, function() return db.chatFrame end, function(v) db.chatFrame = v end, true)
	Cycle("Song color in chat", L, cyL - 114, SONG_COLORS, function() return db.songColor end, function(v) db.songColor = v end, false)
	Button("Test announcement", L, cyL - 160, 140, function()
		if info.serial and info.width and info.width > 20 then
			Announce(info.serial, info.width, true)
		else
			Print("No song info from the Helper yet. Try /ctunes debug.")
		end
	end)

	Header("Behaviour", R, y)
	local cy = y - 20
	local function C(label, key, layoutChange)
		Check(label, R, cy, function() return db[key] end, function(v) db[key] = v end, layoutChange)
		cy = cy - 24
	end
	C("Show artist (Card)", "showArtist", true)
	C("Show buttons", "showButtons", true)
	C("Buttons only on mouseover", "buttonsOnHover", false)
	C("Show playing icon", "showState", true)
	C("Text shadow", "shadow", false)
	C("Fade out long titles", "fadeText", false)
	C("Fade out until mouseover", "idleFade", false)
	C("Hide in combat", "hideCombat", false)
	C("Left-click toggles Play / Pause", "textClick", false)
	C("Mouse wheel skips tracks", "wheelSkip", false)
	C("Lock position", "locked", false)
	Check("Show CozyTunes", R, cy, function() return db.shown end, function(v) db.shown = v end, false)
	cy = cy - 34

	Header("Action bar macros", R, cy)
	local hint = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", R, cy - 18)
	hint:SetText("Drag a button onto your action bars:")
	MacroIcons(R, cy - 34)
	Button("Create all", R + 170, cy - 38, 90, CreateAllMacros)
	cy = cy - 82
	Header("Test", R, cy)
	Button("Play / Pause", R, cy - 20, 100, function() CozyTunes_Command(CMD_PLAYPAUSE) end)
	Button("Next", R + 106, cy - 20, 60, function() CozyTunes_Command(CMD_NEXT) end)
end

panel:SetScript("OnShow", function() Refresh(); UpdateThumb() end)

function CozyTunes_OpenSettings()
	if Settings and Settings.OpenToCategory and settingsCategory then
		Settings.OpenToCategory(settingsCategory:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(panel)
		InterfaceOptionsFrame_OpenToCategory(panel)
	end
end
OpenSettings = CozyTunes_OpenSettings

local function RegisterPanel()
	BuildPanel()
	if Settings and Settings.RegisterCanvasLayoutCategory then
		settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, "CozyTunes")
		Settings.RegisterAddOnCategory(settingsCategory)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

---------------------------------------------------------------------------
-- Slash commands & bindings
---------------------------------------------------------------------------
SLASH_COZYTUNES1 = "/ctunes"
SLASH_COZYTUNES2 = "/cozytunes"
SlashCmdList.COZYTUNES = function(text)
	local cmd, arg = (text or ""):lower():match("^(%S*)%s*(.-)$")
	if cmd == "" or cmd == "toggle" then
		CozyTunes_Toggle()
	elseif cmd == "show" then
		db.shown = true; UpdateVisibility()
	elseif cmd == "hide" then
		db.shown = false; UpdateVisibility()
	elseif cmd == "config" or cmd == "settings" or cmd == "options" then
		OpenSettings()
	elseif cmd == "lock" or cmd == "unlock" then
		db.locked = cmd == "lock"
		Print(db.locked and "Locked." or "Unlocked, drag to move.")
	elseif cmd == "layout" and arg ~= "" then
		for _, l in ipairs(LAYOUTS) do if l.id == arg then db.layout = arg end end
		ApplyLayout()
	elseif cmd == "theme" and arg ~= "" then
		if THEME_BY_ID[arg] and (arg ~= "custom" or db.custom) then db.theme = arg end
		ApplyLayout()
	elseif cmd == "scale" then
		local v = tonumber(arg)
		if v and v >= 0.5 and v <= 2 then db.scale = v; ApplyLayout() else Print("Usage: /ctunes scale 0.5 - 2") end
	elseif cmd == "reset" then
		db.point = nil; ApplyPosition()
	elseif cmd == "play" or cmd == "pause" then
		CozyTunes_Command(CMD_PLAYPAUSE)
	elseif cmd == "next" then
		CozyTunes_Command(CMD_NEXT)
	elseif cmd == "prev" then
		CozyTunes_Command(CMD_PREV)
	elseif cmd == "macros" then
		CreateAllMacros()
	elseif cmd == "status" then
		Print(HelperText())
	elseif cmd == "debug" then
		Print(("probes %s -> serial %s, width %s"):format(info.raw, tostring(info.serial), tostring(info.width)))
	elseif cmd == "announce" then
		db.announce = not db.announce
		Print("Chat announcements " .. (db.announce and "on" or "off") .. ".")
	else
		Print("v" .. VERSION .. " - right-click the player or open Options > AddOns > CozyTunes")
		Print("/ctunes  show/hide  |  /ctunes config")
		Print("/ctunes play | next | prev  |  /ctunes macros")
		Print("/ctunes layout card|bar|text|chat  |  /ctunes theme <name>")
		Print("/ctunes announce  (songs in chat on/off)  |  /ctunes debug")
		Print("/ctunes lock | unlock | reset | scale <0.5-2> | status")
	end
end

BINDING_HEADER_COZYTUNES = "CozyTunes"
BINDING_NAME_COZYTUNES_PLAYPAUSE = "Play / Pause"
BINDING_NAME_COZYTUNES_NEXT = "Next track"
BINDING_NAME_COZYTUNES_PREV = "Previous track"
BINDING_NAME_COZYTUNES_TOGGLE = "Show / hide player"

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
		CozyTunesDB = CozyTunesDB or {}
		db = CozyTunesDB
		for k, v in pairs(defaults) do
			if db[k] == nil then
				db[k] = type(v) == "table" and CopyTable(v) or v
			end
		end
		for k, v in pairs(defaults.width) do
			if type(db.width[k]) ~= "number" then db.width[k] = v end
		end
		if db.theme == "custom" and not db.custom then db.theme = "cozy" end
		if not THEME_BY_ID[db.theme] then db.theme = "cozy" end
		RegisterPanel()
	elseif event == "PLAYER_LOGIN" then
		helperOK = HelperState() == "ok"
		ApplyAll()
		UpdateMarkerGeometry()
		if not helperOK then Print(HelperText()) end
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
		UpdateVisibility()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		UpdateVisibility()
	else
		UpdateMarkerGeometry()
	end
end)
