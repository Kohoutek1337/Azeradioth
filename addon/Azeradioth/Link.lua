-- Azeradioth link: talking to the Azeradioth Helper (see docs/PROTOCOL.md in the repository).
--
-- Helper -> addon: one-shot files in Live\. WoW reads every file once and keeps it until
-- /reload, so each file is used once per session. Numbers travel as picture sizes: a texture
-- with one anchor and no size takes the size of its file.
-- Addon -> helper: a short row of very dark 3x3 pixel cells in the bottom-left corner.

local _, A = ...

local LIVE = "Interface\\AddOns\\Azeradioth\\Live\\"
local SENTINEL = "Interface\\AddOns\\Azeradioth\\Media\\sentinel.tga"
local FRAMES, RECORDS, RECORD_FIELDS, CHARS, COVERS = 12000, 800, 9, 12000, 300
local SLOW, FAST, FAST_FOR = 1.5, 0.4, 4
local HEARTBEAT = 20
local READ_TIMEOUT = 3

local band, bor, bxor, lshift, rshift = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift
local floor, min, max = math.floor, math.min, math.max

A.CMD = { PLAY_PAUSE = 1, NEXT = 2, PREV = 3, SEEK = 4, SHUFFLE = 5, VOLUME = 6, REPEAT = 7, PLAYER = 8, DUCK = 9 }
A.FLAG = { PLAYING = 1, SHUFFLE = 2, APP_FOUND = 4, HAS_TRACK = 8, REPEAT_TRACK = 16, REPEAT_LIST = 32, HAS_COVER = 64,
	DUCKED = 1024 }   -- bits 7-9 (128, 256, 512): the chosen player
-- The player choices (helper/src/players.rs KINDS)
A.PLAYERS = { "Automatic", "Spotify", "Apple Music", "Amazon Music", "TIDAL", "Deezer", "Browser" }

---------------------------------------------------------------------------
-- Numbers as picture sizes (must match helper/src/proto.rs)
---------------------------------------------------------------------------
local VALUE_OF = {}
do
	local list = {}
	for w = 1, 128 do
		for h = 1, 64 do
			if w ~= 6 and h ~= 6 and w * h ~= 6 and not (w == 1 and h == 1) and not (w == 1 and h == 2) then
				list[#list + 1] = { w, h, w * h }
			end
		end
	end
	table.sort(list, function(a, b)
		if a[3] ~= b[3] then return a[3] < b[3] end
		if a[2] ~= b[2] then return a[2] < b[2] end
		return a[1] < b[1]
	end)
	for v = 0, 4095 do
		local s = list[v + 1]
		VALUE_OF[s[1] * 1000 + s[2]] = v
	end
end
A.VALUE_OF = VALUE_OF

local EXTRA = { 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x2022,
	0x2122, 0x266A, 0x2605, 0x20AC, 0x2032, 0x2033, 0x2665, 0x2192 }

local function utf8(cp)
	if cp < 0x80 then return string.char(cp) end
	if cp < 0x800 then return string.char(0xC0 + floor(cp / 64), 0x80 + cp % 64) end
	return string.char(0xE0 + floor(cp / 4096), 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64)
end

local function charOf(v)
	if v >= 1 and v <= 95 then return string.char(v + 31) end
	if v >= 100 and v <= 3999 then return utf8(v - 100) end
	if v >= 4000 and v <= 4015 then return utf8(EXTRA[v - 3999]) end
	return "?"
end
A.CharOf = charOf

local function checksum(f, nonce)
	local s = nonce * 7
	for i = 1, 8 do s = s + f[i] * (i + 2) end
	return s % 4096
end
A.Checksum = checksum

---------------------------------------------------------------------------
-- Reading sizes
---------------------------------------------------------------------------
local readerFrame = CreateFrame("Frame")          -- parentless and shown: textures must be shown to load
readerFrame:SetFrameStrata("BACKGROUND")
readerFrame:SetSize(1, 1)
readerFrame:SetPoint("BOTTOMLEFT", WorldFrame, "BOTTOMLEFT", 0, 0)
readerFrame:SetAlpha(0)

local readers, queue = {}, {}
for i = 1, 24 do
	local t = readerFrame:CreateTexture(nil, "BACKGROUND")
	t:SetPoint("BOTTOMLEFT")
	t:SetTexture(SENTINEL)
	readers[i] = { tex = t, state = "reset", since = GetTime() }
end

local function sizeKey(t)
	local w, h = t:GetSize()
	if not w or not h then return nil end
	return floor(w + 0.5) * 1000 + floor(h + 0.5)
end
local SENTINEL_KEY = 1002

-- Read one number file; cb(value) with nil for "not written" or unreadable.
local function ReadNumber(path, cb)
	queue[#queue + 1] = { path = path, cb = cb }
end
A.ReadNumber = ReadNumber

local function pumpReaders(now)
	for _, r in ipairs(readers) do
		local key = sizeKey(r.tex)
		if r.state == "reset" then
			if key == SENTINEL_KEY then r.state = "idle"
			elseif now - r.since > READ_TIMEOUT then r.tex:SetTexture(SENTINEL); r.since = now end
		elseif r.state == "busy" then
			if key and key ~= SENTINEL_KEY then
				local job = r.job
				r.job, r.state, r.since = nil, "reset", now
				r.tex:SetTexture(SENTINEL)
				job.cb(VALUE_OF[key])           -- 1x1 placeholder -> nil
			elseif now - r.since > READ_TIMEOUT then
				local job = r.job
				r.job, r.state, r.since = nil, "reset", now
				r.tex:SetTexture(SENTINEL)
				job.cb(nil)
			end
		end
		if r.state == "idle" and #queue > 0 then
			r.job = table.remove(queue, 1)
			r.state, r.since = "busy", now
			r.tex:SetTexture(r.job.path)
		end
	end
end

-- Read many numbers; cb(values) once all are in.
local function ReadMany(paths, cb)
	local out, left = {}, #paths
	if left == 0 then cb(out) return end
	for i, p in ipairs(paths) do
		ReadNumber(p, function(v)
			out[i] = v
			left = left - 1
			if left == 0 then cb(out) end
		end)
	end
end

---------------------------------------------------------------------------
-- Session state
---------------------------------------------------------------------------
local L = {
	nonce = (floor(GetTime() * 1000) + time()) % 4095 + 1,
	frame = 0, record = 0, busy = false, nextRead = 0, fastUntil = 0,
	lastHeartbeat = 0, textKey = nil,
}
A.link = L
A.state = nil        -- newest valid state from the helper
A.track = { title = "", artist = "", app = "" }

local function exhausted()
	return L.frame >= FRAMES or L.record >= RECORDS
end
function A:NeedsReload() return exhausted() end

local function applyRecord(f)
	local st = {
		flags = f[1], volume = f[2] ~= 4095 and f[2] or nil, position = f[3], duration = f[4],
		ts = f[5], textStart = f[6] + floor(f[7] / 256) * 4096, textLen = f[7] % 256,
		cover = f[8] ~= 4095 and f[8] or nil, received = time(),
	}
	st.playing = band(st.flags, A.FLAG.PLAYING) ~= 0
	st.shuffle = band(st.flags, A.FLAG.SHUFFLE) ~= 0
	st.appFound = band(st.flags, A.FLAG.APP_FOUND) ~= 0
	st.repeatMode = band(st.flags, A.FLAG.REPEAT_TRACK) ~= 0 and 1 or band(st.flags, A.FLAG.REPEAT_LIST) ~= 0 and 2 or 0
	st.pref = floor(st.flags / 128) % 8
	st.ducked = band(st.flags, A.FLAG.DUCKED) ~= 0
	st.coverPath = st.cover and (LIVE .. ("cv%03d.tga"):format(st.cover)) or nil
	local key = st.textStart * 1000 + st.textLen
	if key ~= L.textKey then
		L.textKey = key
		if st.textLen == 0 then
			A.track = { title = "", artist = "", app = "" }
			A.state = st
			A:OnLinkUpdate(true)
			return
		end
		local paths = {}
		for i = 0, st.textLen - 1 do
			local n = st.textStart + i
			if n < CHARS then paths[#paths + 1] = LIVE .. ("c%05d.tga"):format(n) end
		end
		L.busy = true
		ReadMany(paths, function(vals)
			local parts, cur = {}, {}
			for _, v in ipairs(vals) do
				if v == 0 then parts[#parts + 1] = table.concat(cur); cur = {}
				elseif v then cur[#cur + 1] = charOf(v) end
			end
			parts[#parts + 1] = table.concat(cur)
			A.track = { title = parts[1] or "", artist = parts[2] or "", app = parts[3] or "" }
			A.state = st
			L.busy = false
			A:OnLinkUpdate(true)
		end)
	else
		A.state = st
		A:OnLinkUpdate(false)
	end
end

-- Only the newest record matters; older ones are skipped (their files are never read).
local function readRecords(from, count)
	L.busy = true
	local idx = min(from + count, RECORDS) - 1
	local function try()
		if idx < from then L.busy = false return end
		local paths = {}
		for f = 0, RECORD_FIELDS - 1 do paths[#paths + 1] = LIVE .. ("r%03d_%d.tga"):format(idx, f) end
		ReadMany(paths, function(v)
			for k = 1, RECORD_FIELDS do
				if v[k] == nil then idx = idx - 1; try() return end
			end
			if checksum(v, L.nonce) == v[9] then
				L.busy = false
				applyRecord(v)
			else
				idx = idx - 1
				try()
			end
		end)
	end
	try()
end

local function readFrame()
	if L.frame >= FRAMES then return end
	local idx = L.frame
	L.frame = L.frame + 1
	L.busy = true
	ReadNumber(LIVE .. ("f%05d.tga"):format(idx), function(v)
		L.busy = false
		if not v or floor(v / 64) ~= L.nonce % 64 then return end
		local pending = (v % 64 - L.record % 64) % 64
		if pending > 0 then
			local from = L.record
			L.record = L.record + pending
			readRecords(from, pending)
		end
	end)
end

---------------------------------------------------------------------------
-- Pixel strip (addon -> helper)
---------------------------------------------------------------------------
local LOW, HIGH = 10 / 255, 34 / 255
local CELL, MAXCELLS = 3, 64
local strip = CreateFrame("Frame", "AzeradiothStrip")   -- parentless: ignores UI scale and Alt+Z
strip:SetFrameStrata("TOOLTIP")
strip:SetToplevel(true)
strip:SetFrameLevel(9000)
strip:EnableMouse(false)
strip:Hide()
local cells = {}
for i = 1, MAXCELLS do
	local t = strip:CreateTexture(nil, "OVERLAY")
	t:SetColorTexture(LOW, LOW, LOW, 1)
	cells[i] = t
end

function A:PlaceStrip()
	local _, physH = GetPhysicalScreenSize()
	if not physH or physH <= 0 then return end
	local px = WorldFrame:GetHeight() * WorldFrame:GetEffectiveScale() / physH / strip:GetEffectiveScale()
	strip:ClearAllPoints()
	strip:SetPoint("BOTTOMLEFT", WorldFrame, "BOTTOMLEFT", 0, 0)
	strip:SetSize(MAXCELLS * CELL * px, CELL * px)
	for i, t in ipairs(cells) do
		t:ClearAllPoints()
		t:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", (i - 1) * CELL * px, 0)
		t:SetSize(CELL * px, CELL * px)
		if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true); t:SetTexelSnappingBias(0) end
	end
end

local function crc8(bytes)
	local crc = 0
	for _, b in ipairs(bytes) do
		crc = bxor(crc, b)
		for _ = 1, 8 do
			if band(crc, 0x80) ~= 0 then crc = band(bxor(lshift(crc, 1), 0x07), 0xff)
			else crc = band(lshift(crc, 1), 0xff) end
		end
	end
	return crc
end
A.Crc8 = crc8

local function toCells(bytes)
	local out, acc, nbits = {}, 0, 0
	for _, b in ipairs(bytes) do
		acc = bor(lshift(acc, 8), b)
		nbits = nbits + 8
		while nbits >= 3 do
			nbits = nbits - 3
			out[#out + 1] = band(rshift(acc, nbits), 7)
		end
		acc = band(acc, lshift(1, nbits) - 1)
	end
	if nbits > 0 then out[#out + 1] = band(lshift(acc, 3 - nbits), 7) end
	return out
end
A.ToCells = toCells

local outbox, showingSince, seq = {}, nil, 0

local function shade(bit) return bit ~= 0 and HIGH or LOW end

local function show(payload)
	seq = (seq + 1) % 256
	local bytes = { #payload, seq }
	for _, b in ipairs(payload) do bytes[#bytes + 1] = b end
	bytes[#bytes + 1] = crc8(bytes)
	local data = toCells(bytes)
	cells[1]:SetColorTexture(LOW, LOW, LOW, 1)
	cells[2]:SetColorTexture(HIGH, HIGH, HIGH, 1)
	for i = 3, MAXCELLS do
		local v = data[i - 2]
		if v then
			cells[i]:SetColorTexture(shade(band(v, 4)), shade(band(v, 2)), shade(band(v, 1)), 1)
			cells[i]:Show()
		else
			cells[i]:Hide()
		end
	end
	strip:Show()
	A.lastStrip = data
end

local function cursorBytes(t)
	local function u16(v) t[#t + 1] = floor(v / 256) % 256; t[#t + 1] = v % 256 end
	u16(L.nonce); u16(L.frame); u16(L.record)
	return t
end

function A:Hello()
	outbox[#outbox + 1] = cursorBytes({ 1 })
	L.lastHeartbeat = GetTime()
end

function A:Send(cmd, arg)
	arg = floor(arg or 0)
	local t = cursorBytes({ 2 })
	t[#t + 1] = cmd
	t[#t + 1] = floor(arg / 256) % 256
	t[#t + 1] = arg % 256
	if #outbox < 6 then outbox[#outbox + 1] = t end
	L.fastUntil = GetTime() + FAST_FOR
	L.lastHeartbeat = GetTime()
end

---------------------------------------------------------------------------
-- Driver
---------------------------------------------------------------------------
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function()
	local now = GetTime()
	-- strip: one message at a time, 0.2 s each
	if showingSince then
		if now - showingSince > 0.2 then strip:Hide(); showingSince = nil end
	elseif #outbox > 0 and (not A.lastStripEnd or now - A.lastStripEnd > 0.05) then
		show(table.remove(outbox, 1))
		showingSince = now
		A.lastStripEnd = now + 0.2
	end
	if not A.linkStarted then return end
	if now - L.lastHeartbeat > HEARTBEAT then A:Hello() end
	pumpReaders(now)
	if not L.busy and now >= L.nextRead and not exhausted() then
		readFrame()
		L.nextRead = now + ((now < L.fastUntil) and FAST or SLOW)
	end
end)

function A:StartLink()
	A:PlaceStrip()
	A:Hello()
	A.linkStarted = true
	L.nextRead = GetTime() + 1.5     -- give the helper a moment to answer the hello
end

-- Position now, extrapolated from the newest record.
function A:Position()
	local st = A.state
	if not st then return 0 end
	if not st.playing then return st.position end
	local age = (time() % 4096 - st.ts) % 4096
	if age > 3600 then age = 0 end
	local p = st.position + age
	if st.duration > 0 then p = min(p, st.duration) end
	return p
end
