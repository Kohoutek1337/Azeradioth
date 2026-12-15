-- Azeradioth TA ("traffic announcement"): turn the music down while the game talks to you:
-- Spoken voice lines, text to speech, talking heads, cinematics. The helper fades the music app's
-- volume and puts it back afterwards (by itself, too, if the game stops asking).
--
-- Other addons can ask for it:  Azeradioth:Duck("MyAddon", true) ... Azeradioth:Duck("MyAddon", false)

local _, A = ...
local T = A.T
local Duck = { sources = {}, active = false }
A.TA = Duck

local RENEW = 4          -- the helper lets go after 12 s without a renewal
local SETTLE = 1.0       -- wait this long after the last voice before the music comes back
local MAX_HOLD = 90      -- a source that never says "done" is dropped after this

local function db() return A.db end

function Duck:Enabled()
	return db() and db().duck or false
end

function Duck:Active()
	return self.active
end

local function allowed(source)
	local d = db()
	if not d or not d.duck then return false end
	if source == "talkinghead" then return d.duckTalking end
	if source == "cinematic" then return d.duckCinematic end
	return true
end

-- source: any name; on: true while it speaks
function Duck:Set(source, on)
	if on and allowed(source) then
		self.sources[source] = GetTime()
	else
		self.sources[source] = nil
	end
	self.changedAt = GetTime()
end

function Duck:Test()
	if not self:Enabled() then A.Print(T["TA is off (Options > Azeradioth)."]) return end
	self:Set("test", true)
	C_Timer.After(4, function() Duck:Set("test", false) end)
end

function A:Duck(source, on)
	Duck:Set(tostring(source or "api"), on and true or false)
end

local nextSend, releaseAt = 0, nil
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function()
	if not A.linkStarted then return end
	local now = GetTime()
	local any = false
	for s, since in pairs(Duck.sources) do
		if now - since > MAX_HOLD then Duck.sources[s] = nil else any = true end
	end
	if any then
		releaseAt = nil
		if not Duck.active or now >= nextSend then
			Duck.active = true
			nextSend = now + RENEW
			A:Send(A.CMD.DUCK, db().duckLevel or 30)
		end
	elseif Duck.active then
		releaseAt = releaseAt or now + SETTLE
		if now >= releaseAt then
			Duck.active, releaseAt = false, nil
			A:Send(A.CMD.DUCK, 100)
			A:Send(A.CMD.DUCK, 100)    -- said twice: a lost message would leave the music down for 12 s
		end
	end
end)

---------------------------------------------------------------------------
-- What speaks
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local EVENTS = {
	VOICE_CHAT_TTS_PLAYBACK_STARTED = { "tts", true },
	VOICE_CHAT_TTS_PLAYBACK_FINISHED = { "tts", false },
	VOICE_CHAT_TTS_PLAYBACK_FAILED = { "tts", false },
	TALKINGHEAD_REQUESTED = { "talkinghead", true },
	TALKINGHEAD_CLOSE = { "talkinghead", false },
	CINEMATIC_START = { "cinematic", true },
	CINEMATIC_STOP = { "cinematic", false },
	PLAY_MOVIE = { "cinematic", true },
	STOP_MOVIE = { "cinematic", false },
}
for e in pairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end   -- not every client has every event
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		Duck:HookSpoken()
		return
	end
	local e = EVENTS[event]
	if e then Duck:Set(e[1], e[2]) end
end)

-- Spoken (voiced quests, zones and books) has a public API with callbacks.
function Duck:HookSpoken()
	local S = _G.Spoken
	if self.spokenHooked or type(S) ~= "table" or type(S.IsCompatible) ~= "function" then return end
	local ok, compatible = pcall(S.IsCompatible, S, 1)
	if not ok or not compatible or type(S.RegisterCallback) ~= "function" then return end
	pcall(S.RegisterCallback, S, "CLIP_STARTED", function() Duck:Set("spoken", true) end)
	pcall(S.RegisterCallback, S, "QUEUE_EMPTY", function() Duck:Set("spoken", false) end)
	self.spokenHooked = true
	-- and in case a callback is missed: ask now and then while a line is said to play
	local poll = CreateFrame("Frame")
	local acc = 0
	poll:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + elapsed
		if acc < 1 then return end
		acc = 0
		if Duck.sources.spoken and type(S.IsPlaying) == "function" then
			local ok2, playing = pcall(S.IsPlaying, S)
			if ok2 and playing then Duck.sources.spoken = GetTime()       -- a long story: still going
			elseif ok2 then Duck:Set("spoken", false) end
		end
	end)
end
