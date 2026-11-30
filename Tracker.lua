-- Tracker: a small on-screen strip of cooldown icons, visible with the wheel closed, so you can
-- see when a long cooldown is ready again. It is NOT clickable (plain frames), so it is not subject
-- to the combat restrictions on the wheel itself.
--   * a spell slot with "On cooldown strip" ticked is always shown (dim while cooling down)
--   * with "automatic" on, any spell on a wheel whose cooldown is at least `threshold` seconds is
--     shown while it cools down, and for a few seconds after it is ready
--   * a flash (and optionally a sound) when a tracked spell comes off cooldown
ActionWheels = ActionWheels or {}
local AW = ActionWheels

local WHITE = "Interface\\Buttons\\WHITE8X8"
local READY_SHOW = 6 -- seconds an automatically tracked icon stays visible after it is ready
local MIN_COOLDOWN = 2.0 -- a "cooldown" shorter than this is not announced as ready (global cooldowns, blips)
local DEAD_GRACE = 4    -- seconds after coming back to life before ready alerts resume
local HOLD_TICKS = 3     -- how many updates (0.2 s each) a vanished cooldown must stay gone before we believe it
local frame
local icons = {}
AW.trackerList = {}

local function T() return ActionWheelsDB and ActionWheelsDB.tracker end

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end

-- The spell a slot stands for (a macro with #showtooltip counts as the spell it points at).
local function slotSpell(slot)
	if AW.IsEmpty(slot) then return nil end
	if slot.type == "spell" then return slot.spell end
	if slot.type == "macro" then
		local v = AW.MacroTooltipSlot(slot.macrotext)
		if v and v.type == "spell" then return v.spell end
	end
end
AW.TrackerSlotSpell = slotSpell

-- How long the spell's cooldown is, in seconds (0 when unknown). Uses the game's base cooldown,
-- else what we saw it do out of combat.
local function baseCooldown(name)
	local id = AW.SpellIdOf and AW.SpellIdOf(name)
	if id and GetSpellBaseCooldown then
		local ok, ms = pcall(GetSpellBaseCooldown, id)
		if ok and type(ms) == "number" and not secret(ms) and ms > 0 then return ms / 1000 end
	end
	local cfg = T()
	return (cfg and cfg.learned and cfg.learned[name]) or 0
end
AW.TrackerBaseCooldown = baseCooldown

-- The spells to show, in wheel order: { { name, manual }, ... }
function AW.TrackerCollect()
	local cfg, p = T(), AW.P()
	local out, seen = {}, {}
	if not cfg then return out end
	for _, id in ipairs(p.order) do
		local w = p.wheels[id]
		for i = 1, w.slots do
			local slot = w.items[i]
			local name = slotSpell(slot)
			if name then
				local manual = slot.track and true or false
				if seen[name] then
					if manual then seen[name].manual = true end
				else
					local auto = cfg.auto and baseCooldown(name) >= cfg.threshold
					if manual or auto then
						local e = { name = name, manual = manual }
						seen[name] = e
						out[#out + 1] = e
					end
				end
			end
		end
	end
	return out
end

-- Is this entry on screen right now? Manual ones always are; automatic ones while cooling down and
-- for READY_SHOW seconds afterwards.
function AW.TrackerVisible(entry, running, now)
	if entry.manual then return true end
	if running then entry.lastRunning = now return true end
	return entry.lastRunning ~= nil and (now - entry.lastRunning) < READY_SHOW
end

-- Tracks running -> not running. Returns true exactly once when a cooldown has just finished, and only if
-- it had been running for at least MIN_COOLDOWN seconds: anything shorter is the global cooldown or a
-- flicker in what the game reports, not a spell becoming ready.
function AW.TrackerTransition(entry, running, now)
	now = now or GetTime()
	local was = entry.wasRunning
	if running and was ~= true then entry.runStart = now end
	entry.wasRunning = running
	if was == true and running == false then
		local lasted = entry.runStart and (now - entry.runStart) or 0
		entry.runStart = nil
		entry.lastRunLength = lasted
		AW.Log(string.format("strip: %s cooldown END after %.1fs%s -> %s", tostring(entry.name), lasted,
			entry.expiry and string.format(" (expected %.1fs left)", entry.expiry - now) or "",
			lasted >= MIN_COOLDOWN and "READY announced" or "ignored (too short)"))
		if AW.debug then
			AW.Print(string.format("cooldown strip: %s was on cooldown for %.1f s -> %s", tostring(entry.name), lasted,
				lasted >= MIN_COOLDOWN and "ready" or "ignored (too short to be a real cooldown)"))
		end
		return lasted >= MIN_COOLDOWN
	end
	return false
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
-- Dragging: any icon (or the blue box while unlocked) moves the whole strip. Shift + drag always
-- works; a plain drag works while the strip is unlocked.
function AW.TrackerDragStart()
	local cfg = T()
	if not (frame and cfg) then return false end
	if cfg.locked and not IsShiftKeyDown() then return false end
	frame.moving = true
	frame:StartMoving()
	return true
end

function AW.TrackerDragStop()
	if not (frame and frame.moving) then return end
	frame.moving = false
	frame:StopMovingOrSizing()
	local cfg = T()
	cfg.x, cfg.y = frame:GetLeft(), frame:GetTop()
	AW.TrackerPlace()
end

local function BuildIcon(i)
	local ic = CreateFrame("Frame", "ActionWheelsTrackerIcon" .. i, frame)
	ic:SetWidth(36)
	ic:SetHeight(36)
	ic.bg = ic:CreateTexture(nil, "BACKGROUND")
	ic.bg:SetAllPoints(ic)
	ic.bg:SetTexture(WHITE)
	ic.bg:SetVertexColor(0.05, 0.05, 0.09, 0.9)
	ic.tex = ic:CreateTexture(nil, "ARTWORK")
	ic.tex:SetPoint("CENTER", ic, "CENTER", 0, 0)
	ic.cd = CreateFrame("Cooldown", nil, ic, "CooldownFrameTemplate")
	ic.cd:SetPoint("CENTER", ic, "CENTER", 0, 0)
	ic.cd:EnableMouse(false)
	if ic.cd.SetHideCountdownNumbers then ic.cd:SetHideCountdownNumbers(false) end -- the countdown text
	ic.border = AW.SquareBorder(ic, "BORDER", 2)
	ic.flash = ic:CreateTexture(nil, "OVERLAY")
	ic.flash:SetAllPoints(ic)
	ic.flash:SetTexture(WHITE)
	ic.flash:SetBlendMode("ADD")
	ic.flash:Hide()
	ic:Hide()
	ic.cdStart, ic.cdDur, ic.flashT, ic.texNow = false, false, false, false
	ic:EnableMouse(true)
	ic:RegisterForDrag("LeftButton")
	ic:SetScript("OnDragStart", function() AW.TrackerDragStart() end)
	ic:SetScript("OnDragStop", function() AW.TrackerDragStop() end)
	ic:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local id = self.entry and AW.SpellIdOf and AW.SpellIdOf(self.entry.name)
		local shown = false
		if id and pcall(GameTooltip.SetSpellByID, GameTooltip, id) then
			local n = GameTooltip:NumLines()
			shown = type(n) == "number" and n > 0
		end
		if not shown then
			GameTooltip:ClearLines()
			GameTooltip:AddLine(self.entry and self.entry.name or "Cooldown", 1, 0.82, 0)
		end
		GameTooltip:AddLine("Shift + drag to move the cooldown strip", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	ic:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ic.entry = false
	ic.cdOwner = false -- the spell whose cooldown this swirl is showing
	ic.cd:SetScript("OnCooldownDone", function()
		-- only the spell that actually owns this swirl: an icon handed to another spell must not
		-- announce that spell as ready because the previous spell's cooldown finished
		if ic.entry and ic.cdOwner and ic.cdOwner == ic.entry.name and AW.TrackerTransition(ic.entry, false) then
			AW.TrackerReady(ic)
		end
	end)
	icons[i] = ic
	return ic
end

-- The "ready" sounds you can pick: short sounds made for ActionWheels (Sounds folder), each at five volumes.
local SOUND_DIR = "Interface\\AddOns\\ActionWheels\\Sounds\\"
AW.SOUND_LEVELS = { 20, 40, 60, 80, 100 } -- volume steps: one pre-made file per step (the game can't change a file's volume)
AW.READY_SOUNDS = {
	{ key = "chime", label = "Chime", file = "Chime" },
	{ key = "gentle", label = "Gentle chime (soft)", file = "GentleChime" },
	{ key = "rising", label = "Rising chime", file = "RisingChime" },
	{ key = "ding", label = "Ding", file = "Ding" },
	{ key = "pings", label = "Double ping", file = "Pings" },
	{ key = "sparkle", label = "Sparkle", file = "Sparkle" },
	{ key = "softsparkle", label = "Soft sparkle (soft)", file = "SoftSparkle" },
	{ key = "harp", label = "Harp", file = "Harp" },
	{ key = "pop", label = "Pop", file = "Pop" },
	{ key = "tick", label = "Tick (quiet)", file = "Tick" },
	{ key = "alert", label = "Alert beeps", file = "Alert" },
}
AW.DEFAULT_READY_SOUND = "chime"

-- The volume step (20, 40, 60, 80 or 100) closest to a value.
function AW.SoundLevel(v)
	v = tonumber(v) or 100
	local best = AW.SOUND_LEVELS[#AW.SOUND_LEVELS]
	local gap = math.huge
	for _, lv in ipairs(AW.SOUND_LEVELS) do
		if math.abs(lv - v) < gap then best, gap = lv, math.abs(lv - v) end
	end
	return best
end

-- Is this one of the sounds? (Saved settings can name one that no longer exists.)
function AW.ReadySoundKnown(key)
	for _, s in ipairs(AW.READY_SOUNDS) do if s.key == key then return true end end
	return false
end

-- Play one of them (the Master channel, so it is heard even with sound effects turned down).
-- volume: 20 to 100, snapped to the nearest step.
function AW.PlayReadySound(key, volume)
	local def = AW.READY_SOUNDS[1]
	for _, s in ipairs(AW.READY_SOUNDS) do if s.key == key then def = s end end
	if PlaySoundFile then
		pcall(PlaySoundFile, SOUND_DIR .. def.file .. "_" .. AW.SoundLevel(volume) .. ".ogg", "Master")
	end
	return def
end

function AW.TrackerReady(ic)
	local cfg = T()
	if not cfg then return end
	if cfg.flash then
		ic.flashT = GetTime()
		ic.flash:SetVertexColor(1, 0.9, 0.3)
		ic.flash:SetAlpha(0.8)
		ic.flash:Show()
	end
	if cfg.sound then AW.PlayReadySound(cfg.soundName, cfg.soundVolume) end
end

local function Place()
	local cfg = T()
	if not (frame and cfg) then return end
	frame:ClearAllPoints()
	if cfg.x and cfg.y then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cfg.x, cfg.y)
	else frame:SetPoint("CENTER", UIParent, "CENTER", 0, -260) end
end

AW.TrackerPlace = Place
local ANCHORS = { right = "TOPLEFT", down = "TOPLEFT", left = "TOPRIGHT", up = "BOTTOMLEFT" }

-- Called every 0.2s (and on demand): refresh cooldowns, decide who is visible, lay the row out.
function AW.TrackerUpdate()
	local cfg = T()
	if not (frame and cfg and ActionWheelsDB.profile) then return end
	if cfg.hide then frame:Hide() return end
	local now = GetTime()
	-- While you are dead or a ghost (and for a few seconds after), the game's cooldown numbers can't be
	-- trusted, and "a spell is ready" is no use to you: keep tracking quietly but announce nothing.
	local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") and true or false
	if dead ~= (AW.trackerWasDead or false) then
		AW.trackerWasDead = dead
		AW.Log("strip: player is now " .. (dead and "dead / a ghost: ready alerts paused" or "alive: ready alerts resume in a few seconds"))
	end
	if dead then AW.trackerDeadAt = now end
	local quiet = dead or (AW.trackerDeadAt ~= nil and now - AW.trackerDeadAt < DEAD_GRACE)
	local size = cfg.size or 36
	local gap = 4
	local step = size + gap
	local shown = 0
	local dir = cfg.dir or "right"
	frame:SetWidth(size)
	frame:SetHeight(size)
	for i, e in ipairs(AW.trackerList) do
		local ic = icons[i] or BuildIcon(i)
		if ic.entry and ic.entry.name ~= e.name then
			-- this icon now belongs to a different spell: drop the old one's swirl and flash
			ic.cd:SetCooldown(0, 0)
			ic.cdStart, ic.cdDur, ic.cdOwner, ic.flashT, ic.texNow = false, false, false, false, false
			ic.flash:Hide()
			AW.Log("strip: icon " .. i .. " changed from " .. tostring(ic.entry.name) .. " to " .. e.name)
		end
		ic.entry = e
		local spec = { type = "spell", spell = e.name }
		local st = AW.SlotState(spec)
		local running
		if st.cdSecret then
			if st.cdObject and ic.cd.SetCooldownFromDurationObject then
				ic.cd:SetCooldownFromDurationObject(st.cdObject, true)
			else
				pcall(ic.cd.SetCooldown, ic.cd, st.cdStart, st.cdDur)
			end
			ic.cdStart = false
			ic.cdOwner = e.name
			running = ic.cd:IsShown() and true or false
		elseif st.cdStart and st.cdDur and st.cdDur > 0 then
			if ic.cdStart ~= st.cdStart or ic.cdDur ~= st.cdDur then
				ic.cd:SetCooldown(st.cdStart, st.cdDur)
				ic.cdStart, ic.cdDur = st.cdStart, st.cdDur
			end
			ic.cdOwner = e.name
			e.expiry = st.cdStart + st.cdDur
			e.missTicks = 0
			running = true
			-- remember how long this spell's cooldown really is (for spells the game won't report)
			if cfg.learned and st.cdDur >= 10 and (cfg.learned[e.name] or 0) < st.cdDur then
				cfg.learned[e.name] = st.cdDur
			end
		else
			-- The game says "no cooldown". If we know this cooldown should still have a long way to run,
			-- don't believe a single update (the game can briefly report nothing): hold the old state
			-- for a few updates. A cooldown that really was reset stays gone and is accepted then.
			if e.wasRunning and e.expiry and now < e.expiry - 1.5 and (e.missTicks or 0) < HOLD_TICKS then
				e.missTicks = (e.missTicks or 0) + 1
				AW.Log(string.format("strip: %s reported no cooldown but %.1fs should remain: holding (%d/%d)", e.name, e.expiry - now, e.missTicks, HOLD_TICKS))
				running = true
			else
				if ic.cdStart then ic.cd:SetCooldown(0, 0); ic.cdStart = false end
				e.expiry = nil
				running = false
			end
		end
		if running ~= e.logRunning then
			e.logRunning = running
			if running then
				local g = AW.GcdState()
				AW.Log(string.format("strip: %s cooldown START %s | global cooldown %s", e.name,
					st.cdSecret and ("(numbers hidden; swirl shown=" .. tostring(ic.cd:IsShown()) .. ")")
						or (st.cdStart and string.format("start=%.2f dur=%.2f", st.cdStart, st.cdDur) or "(held)"),
					g.secret and "(hidden)" or (g.start and string.format("start=%.2f dur=%.2f", g.start, g.dur) or "none")))
			end
		end
		if AW.TrackerTransition(e, running, now) then
			if quiet then
				AW.Log("strip: " .. e.name .. " finished while dead (or just after): no alert")
			else
				AW.TrackerReady(ic)
			end
		end
		if AW.TrackerVisible(e, running, now) then
			shown = shown + 1
			ic:SetWidth(size)
			ic:SetHeight(size)
			ic.tex:SetWidth(size - 4)
			ic.tex:SetHeight(size - 4)
			ic.cd:SetWidth(size - 4)
			ic.cd:SetHeight(size - 4)
			local tex = AW.SlotIcon(spec)
			if tex ~= nil and not secret(tex) and ic.texNow ~= tex then ic.tex:SetTexture(tex); ic.texNow = tex end
			if ic.tex.SetDesaturated then ic.tex:SetDesaturated(running) end
			ic.tex:SetVertexColor(1, 1, 1)
			if running then ic.border:SetVertexColor(0.4, 0.45, 0.55, 1) else ic.border:SetVertexColor(0.3, 1, 0.45, 1) end -- ready: green
			local off = (shown - 1) * step
			ic:ClearAllPoints()
			if dir == "right" then ic:SetPoint("TOPLEFT", frame, "TOPLEFT", off, 0)
			elseif dir == "down" then ic:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -off)
			elseif dir == "left" then ic:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -off, 0)
			else ic:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, off) end
			ic:Show()
		else
			ic:Hide()
		end
		-- the ready flash fades out
		if ic.flashT then
			local a = 1 - (now - ic.flashT) / 1.2
			if a <= 0 then ic.flash:Hide(); ic.flashT = false else ic.flash:SetAlpha(a * 0.8) end
		end
	end
	for i = #AW.trackerList + 1, #icons do icons[i]:Hide() end
	if cfg.locked then frame.mover:Hide() else frame.mover:Show() end
	frame:EnableMouse(not cfg.locked)
	frame:Show()
end

-- Rebuild the list of tracked spells (after slots, wheels or tracker settings change).
function AW.TrackerRefresh()
	if not frame then return end
	local old = {}
	for _, e in ipairs(AW.trackerList) do old[e.name] = e end
	AW.trackerList = AW.TrackerCollect()
	for _, e in ipairs(AW.trackerList) do -- keep the running / ready memory of spells that stay on the list
		local o = old[e.name]
		if o then -- a refresh must not forget a cooldown that is in progress (or it could not be announced later)
			e.wasRunning, e.lastRunning = o.wasRunning, o.lastRunning
			e.runStart, e.expiry, e.missTicks, e.logRunning, e.lastRunLength = o.runStart, o.expiry, o.missTicks, o.logRunning, o.lastRunLength
		end
	end
	local names = {}
	for _, e in ipairs(AW.trackerList) do names[#names + 1] = e.name .. (e.manual and "*" or "") end
	local list = table.concat(names, ", ")
	if list ~= AW.lastTrackedLog then
		AW.lastTrackedLog = list
		AW.Log("strip: tracking [" .. list .. "]   (* = ticked)")
	end
	Place()
	AW.TrackerUpdate()
end

function AW.BuildTracker()
	if frame then return end
	frame = CreateFrame("Frame", "ActionWheelsTracker", UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetWidth(36)
	frame:SetHeight(36)
	-- the box you drag while the strip is unlocked (shown even when nothing is on cooldown)
	frame.mover = CreateFrame("Frame", nil, frame)
	frame.mover:SetAllPoints(frame)
	frame.mover.bg = frame.mover:CreateTexture(nil, "BACKGROUND")
	frame.mover.bg:SetAllPoints(frame.mover)
	frame.mover.bg:SetTexture(WHITE)
	frame.mover.bg:SetVertexColor(0.2, 0.55, 1, 0.35)
	frame.mover.text = frame.mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.mover.text:SetPoint("CENTER", frame.mover, "CENTER", 0, 0)
	frame.mover.text:SetText("drag")
	frame.mover:Hide()
	frame:SetScript("OnDragStart", function() AW.TrackerDragStart() end)
	frame:SetScript("OnDragStop", function() AW.TrackerDragStop() end)
	local acc = 0
	frame:SetScript("OnUpdate", function(_, dt)
		acc = acc + (dt or 0)
		if acc >= 0.2 then acc = 0; AW.TrackerUpdate() end
	end)
	AW.trackerList = AW.TrackerCollect()
	Place()
	AW.TrackerUpdate()
end

function AW.TrackerResetPosition()
	local cfg = T()
	if not cfg then return end
	cfg.x, cfg.y = nil, nil
	Place()
end
