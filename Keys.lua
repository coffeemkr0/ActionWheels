-- Keys: key bindings for single slots and for whole wheels.
--   * wheel.key  opens that wheel (a click on the wheel's secure opener button, ActionWheelsOpen<k>)
--   * slot.key   uses that slot with the wheel closed (a click on the slice's secure button,
--                ActionWheelsP<k>S<i>); on a sub-wheel slot it opens the sub-wheel instead
-- The game's Key Bindings list is fixed, so keys are chosen in the editor ("Key" buttons) and applied
-- as override bindings, which can only change out of combat (ApplyLayout runs then, and after combat).
ActionWheels = ActionWheels or {}
local AW = ActionWheels

local MODIFIERS = {
	SHIFT = true, LSHIFT = true, RSHIFT = true, CTRL = true, LCTRL = true, RCTRL = true,
	ALT = true, LALT = true, RALT = true, META = true, LMETA = true, RMETA = true, UNKNOWN = true,
}

-- "ALT-CTRL-SHIFT-X" -> "X" (the key without its modifier prefixes)
local function baseKey(key)
	local rest = key
	while true do
		local m, r = string.match(rest, "^(%u+)%-(.+)$")
		if m == "ALT" or m == "CTRL" or m == "SHIFT" then rest = r else break end
	end
	return rest
end

function AW.ValidKey(key)
	if type(key) ~= "string" or key == "" or string.len(key) > 40 then return false end
	if string.find(key, "[%c%s|]") then return false end
	local b = baseKey(key)
	if b == "" or MODIFIERS[b] or b == "ESCAPE" then return false end
	return true
end

-- The binding string for a key press plus the modifier keys held (the game's order: ALT-CTRL-SHIFT).
-- Returns nil for a bare modifier key.
function AW.KeyCombo(key, shift, ctrl, alt)
	if type(key) ~= "string" or MODIFIERS[key] then return nil end
	local prefix = ""
	if alt then prefix = prefix .. "ALT-" end
	if ctrl then prefix = prefix .. "CTRL-" end
	if shift then prefix = prefix .. "SHIFT-" end
	return prefix .. key
end

---------------------------------------------------------------------------
-- Assigning
---------------------------------------------------------------------------
-- Carry a slot's extras (key, border colour, cooldown-strip tick) over when its contents are replaced.
function AW.KeepSlotExtras(old, new)
	if old and new then
		new.key, new.color, new.track = old.key, old.color, old.track
	end
	return new
end

-- Who currently uses a key: returns a description, or nil.
function AW.KeyOwner(p, key)
	for _, id in ipairs(p.order) do
		local w = p.wheels[id]
		if w.key == key then return "wheel '" .. w.name .. "'" end
		for i = 1, w.slots do
			if w.items[i] and w.items[i].key == key then return "slot " .. i .. " of '" .. w.name .. "'" end
		end
	end
end

-- Give a key to a wheel (idx nil) or to one of its slots. key "" or nil clears it.
-- One key, one target: the key is taken away from whatever had it.
function AW.AssignKey(wheelId, idx, key)
	local p = AW.P()
	local w = p.wheels[wheelId]
	if not w then return false end
	if key == "" then key = nil end
	if key and not AW.ValidKey(key) then AW.Print("That isn't a key ActionWheels can bind.") return false end
	if idx and not w.items[idx] then AW.Print("Put something in the slot first, then give it a key.") return false end
	if key then
		local was = AW.KeyOwner(p, key)
		for _, ww in pairs(p.wheels) do
			if ww.key == key then ww.key = nil end
			for _, s in pairs(ww.items) do if s.key == key then s.key = nil end end
		end
		if was then AW.Print(key .. " moved here from " .. was .. ".") end
		-- a key the game already uses: ours takes priority while ActionWheels is active
		local base = GetBindingAction and GetBindingAction(key)
		if type(base) == "string" and base ~= "" and not string.find(base, "ActionWheels", 1, true) then
			AW.Print(key .. " was bound to " .. base .. " in the game; ActionWheels' binding takes priority.")
		end
	end
	if idx then w.items[idx].key = key else w.key = key end
	AW.ApplyLayout()
	if AW.RefreshConfig then AW.RefreshConfig() end
	return true
end

---------------------------------------------------------------------------
-- Applying (out of combat)
---------------------------------------------------------------------------
local owner
AW.appliedBinds = {} -- key -> button name, for /aw binds and the tests

function AW.ApplyKeyBindings()
	if not (ActionWheelsDB and ActionWheelsDB.profile) then return end
	if AW.InCombat() then AW.pendingApply = true return end
	if not owner then owner = CreateFrame("Frame", "ActionWheelsKeyOwner", UIParent) end
	ClearOverrideBindings(owner)
	AW.appliedBinds = {}
	local p = AW.P()
	local pageOf = {}
	for k, id in ipairs(p.order) do pageOf[id] = k end
	local function bind(key, button)
		if key and AW.ValidKey(key) and not AW.appliedBinds[key] then
			SetOverrideBindingClick(owner, true, key, button, "LeftButton")
			AW.appliedBinds[key] = button
		end
	end
	for k, id in ipairs(p.order) do
		local w = p.wheels[id]
		bind(w.key, "ActionWheelsOpen" .. k)
		for i = 1, w.slots do
			local slot = w.items[i]
			if slot and slot.key then
				if slot.type == "wheel" then
					local target = pageOf[slot.wheel]
					if target then bind(slot.key, "ActionWheelsOpen" .. target) end -- a sub-wheel slot opens that wheel
				else
					bind(slot.key, "ActionWheelsP" .. k .. "S" .. i)
				end
			end
		end
	end
end

-- All assigned keys, for /aw binds: { { key, what }, ... }
function AW.ListKeys()
	local p, out = AW.P(), {}
	for _, id in ipairs(p.order) do
		local w = p.wheels[id]
		if w.key then out[#out + 1] = { w.key, "opens wheel '" .. w.name .. "'" } end
		for i = 1, w.slots do
			local s = w.items[i]
			if s and s.key then out[#out + 1] = { s.key, "slot " .. i .. " (" .. AW.DescribeSlot(s) .. ") of '" .. w.name .. "'" } end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- "Press a key" popup used by the editor's Key buttons
---------------------------------------------------------------------------
local cap
local function Finish(combo)
	if not cap then return end
	local cb = cap.onDone
	cap.onDone = nil
	cap:Hide()
	if cb then cb(combo) end
end

-- Called for every key press while the popup is open (also used by the tests).
function AW.HandleCaptureKey(key)
	if not (cap and cap.onDone) then return end
	if key == "ESCAPE" then cap.onDone = nil; cap:Hide() return end -- cancel
	if key == "BACKSPACE" or key == "DELETE" then Finish("") return end -- clear the key
	local combo = AW.KeyCombo(key, IsShiftKeyDown(), IsControlKeyDown(), IsAltKeyDown())
	if not combo then return end -- a modifier on its own: wait for the real key
	Finish(combo)
end

local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

function AW.CaptureKey(title, onDone)
	if AW.InCombat() then AW.Print("Key bindings can't be changed during combat.") return end
	if not cap then
		cap = CreateFrame("Frame", "ActionWheelsKeyCapture", UIParent)
		cap:SetWidth(360)
		cap:SetHeight(104)
		cap:SetFrameStrata("FULLSCREEN_DIALOG")
		cap:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
		cap:EnableKeyboard(true)
		cap:EnableMouse(true)
		if cap.SetPropagateKeyboardInput then cap:SetPropagateKeyboardInput(false) end
		cap.bg = cap:CreateTexture(nil, "BACKGROUND")
		cap.bg:SetAllPoints(cap)
		cap.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
		cap.bg:SetVertexColor(0.05, 0.05, 0.09, 1)
		cap.border = AW.SquareBorder(cap, "BORDER", 2)
		cap.border:SetVertexColor(0.28, 0.56, 1, 1)
		cap.title = AW.UI.Text(cap, "", 16, AW.UI.c.gold, 330, "CENTER")
		cap.title:SetPoint("TOP", cap, "TOP", 0, -14)
		cap.help = AW.UI.Text(cap, "Press the key (with Shift / Ctrl / Alt if you like).\nEsc cancels, Backspace clears the key.", 13, AW.UI.c.text, 330, "CENTER")
		cap.help:SetPoint("TOP", cap, "TOP", 0, -42)
		cap:SetScript("OnKeyDown", function(_, key) AW.HandleCaptureKey(key) end)
		cap:SetScript("OnMouseDown", function(_, button)
			local k = MOUSE_KEYS[button]
			if k then AW.HandleCaptureKey(k) end
		end)
		cap:Hide()
	end
	cap.onDone = onDone
	cap.title:SetText("Key for " .. (title or "this"))
	cap:Show()
end

function AW.CancelCapture()
	if cap and cap:IsShown() then cap.onDone = nil; cap:Hide() end
end
