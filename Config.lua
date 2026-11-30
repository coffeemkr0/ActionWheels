-- Config: the settings window. Wheels (a three-pane editor), Settings, Look, Tracker, Share.
-- Built on the UI toolkit (UI.lua): flat widgets placed by stacks, so nothing overlaps. Editing is
-- locked in combat.
ActionWheels = ActionWheels or {}
local AW = ActionWheels
local UI = AW.UI

local WIN_W, WIN_H = 820, 580
local TAB_X, TAB_Y, TAB_W, TAB_H = 14, 76, 792, 490
local WHITE = "Interface\\Buttons\\WHITE8X8"

local frame
local tabs, tabButtons = {}, {}
local sel = 1           -- selected slot in the wheel editor
local formKind = "spell"
local pendingImport

local function S() return AW.P().settings end
local viewId -- in combat the wheel list can still be browsed: the wheel being looked at (p.current is untouched)

local function Locked()
	if AW.InCombat() then AW.LockedMessage() return true end
	return false
end
local function Cur()
	local p = AW.P()
	local id = (viewId and p.wheels[viewId]) and viewId or p.current
	return p, id, p.wheels[id]
end
local function EscapeNewlines(s) return (string.gsub(s or "", "\n", "\\n")) end
local function UnescapeNewlines(s) return (string.gsub(s or "", "\\n", "\n")) end
local function Short(k)
	return (string.gsub(string.gsub(string.gsub(k, "SHIFT%-", "S-"), "CTRL%-", "C-"), "ALT%-", "A-"))
end

local KINDS = {
	{ "spell", "Spell", "Spell name, e.g. Aimed Shot. Or drag one from your spellbook onto a slot in the ring." },
	{ "item", "Item", "Item name, e.g. Hearthstone. Or drag an item from your bags onto a slot." },
	{ "macro", "Macro", "Macro text; type \\n for a new line. Start with #showtooltip Spell to borrow its icon and cooldown." },
	{ "pet", "Pet", "attack, follow, stay, passive, defensive, aggressive or assist" },
	{ "wheel", "Wheel", "Name or number of the wheel this slot opens." },
}

local RING_R, RING_BTN = 118, 50
local RING_TOP = 68 -- top of the preview area inside the centre pane
local ringButtons = {}
local RefreshWheels, RefreshLookPreview

---------------------------------------------------------------------------
-- Wheels tab: wheel list | wheel preview | slot editor
---------------------------------------------------------------------------
local function LoadForm()
	local _, _, def = Cur()
	local slot = def.items[sel]
	frame.slotTitle:SetText("Slot " .. sel .. ": " .. AW.DescribeSlot(slot))
	formKind = (slot and slot.type) or formKind
	local value = ""
	if slot then
		if slot.type == "macro" then value = EscapeNewlines(slot.macrotext)
		elseif slot.type == "pet" then value = slot.pet or ""
		elseif slot.type == "wheel" then
			local w = AW.P().wheels[slot.wheel]
			value = w and w.name or ""
		else value = slot[slot.type] or "" end
	end
	frame.valueBox:SetText(value)
	frame.labelBox:SetText((slot and slot.label) or "")
	frame.iconBox:SetText(slot and slot.icon and tostring(slot.icon) or "")
	for i, k in ipairs(KINDS) do
		frame.kindButtons[i]:SetSelected(k[1] == formKind)
		if k[1] == formKind then
			frame.hint:SetText(k[3])
			local reserved = UI.EstimateLines(string.rep("x", 112), 11, 216)
			local needed = UI.EstimateLines(k[3], 11, 216)
			frame.rightStack:ShiftFrom("afterHint", -(reserved - needed) * 14) -- close the gap under a short hint
		end
	end
end

RefreshWheels = function()
	local p, id, def = Cur()
	if sel > def.slots then sel = def.slots end
	-- the wheel list
	for i, row in ipairs(frame.wheelRows) do
		local wid = p.order[i]
		if wid then
			local w = p.wheels[wid]
			row:SetText(i .. "   " .. w.name .. (w.key and ("   [" .. Short(w.key) .. "]") or ""))
			row:SetSelected(wid == id)
			row:Show()
		else
			row:Hide()
		end
	end
	-- the sections below the list follow the number of wheels (the list has room for 8)
	frame.leftStack:ShiftFrom("below", -(AW.MAXWHEELS - #p.order) * 25) -- one row = 22 + 3
	-- this wheel
	frame.wheelName:SetText(def.name)
	frame.autoBox:SetText(def.auto or "")
	frame.slotCount:SetText(def.slots .. " slots")
	frame.hubName:SetText(def.name)
	frame.hubSub:SetText(AW.DescribeSlot(def.items[sel]))
	-- the ring preview
	local n = def.slots
	local step = 2 * math.pi / n
	for i = 1, AW.MAXSLOTS do
		local b = ringButtons[i]
		if i <= n then
			local a = (i - 1) * step
			b:ClearAllPoints()
			b:SetPoint("CENTER", frame.ring, "CENTER", math.sin(a) * RING_R, math.cos(a) * RING_R)
			local slot = def.items[i]
			local icon = AW.SlotIcon(slot)
			if icon then b.icon:SetTexture(icon); b.icon:Show(); b.plus:SetText("")
			else b.icon:Hide(); b.plus:SetText("+") end
			local cr, cg, cb = AW.SlotColor(slot)
			if i == sel then b.border:SetVertexColor(UI.c.accent[1], UI.c.accent[2], UI.c.accent[3], 1)
			elseif cr then b.border:SetVertexColor(cr, cg, cb, 1)
			else b.border:SetVertexColor(UI.c.line[1], UI.c.line[2], UI.c.line[3], 1) end
			b.selectedMark = (i == sel)
			b:Show()
		else
			b:Hide()
		end
	end
	LoadForm()
	-- the key buttons show the current key (left-click sets, right-click clears)
	local sl = def.items[sel]
	frame.slotKeyBtn:SetText((sl and sl.key) and Short(sl.key) or "Set key")
	frame.wheelKeyBtn:SetText(def.key and ("Key: " .. Short(def.key)) or "Key: none")
	UI.Refresh() -- checkboxes, cycles and sliders re-read their values
	RefreshLookPreview()
end

local function SelectSlot(i)
	sel = i
	RefreshWheels()
end

local function SaveForm()
	if Locked() then return end
	local p, _, def = Cur()
	local value = frame.valueBox:GetText()
	if formKind == "macro" then value = UnescapeNewlines(value) end
	local slot, err = AW.MakeSlot(formKind, value)
	if not slot then frame.status:SetText("|cffff6060" .. err .. "|r") return end
	if slot.type == "wheel" then
		local wid = AW.FindWheel(p, slot.wheel)
		if not wid then frame.status:SetText("|cffff6060No wheel called '" .. slot.wheel .. "'.|r") return end
		if wid == p.current then frame.status:SetText("|cffff6060A wheel can't open itself.|r") return end
		slot.wheel = wid
	end
	local label = frame.labelBox:GetText()
	if label ~= "" then slot.label = string.sub(label, 1, 24) end
	local icon = frame.iconBox:GetText()
	if icon ~= "" then
		if tonumber(icon) then slot.icon = tonumber(icon)
		elseif string.find(icon, "[\\/]") then slot.icon = icon
		else slot.icon = "Interface\\Icons\\" .. icon end
	end
	AW.KeepSlotExtras(def.items[sel], slot)
	def.items[sel] = slot
	frame.status:SetText("|cff60ff60Saved.|r")
	AW.ApplyLayout()
	RefreshWheels()
end

-- t is the centre pane (336 wide); the preview ring sits in the middle of the area below its header
local function BuildRing(t)
	frame.ring = CreateFrame("Frame", nil, t)
	frame.ring:SetWidth(10)
	frame.ring:SetHeight(10)
	frame.ring:SetPoint("TOPLEFT", t, "TOPLEFT", 163, -(RING_TOP + 165))
	-- a faint disc behind the slots, as a guide to the wheel shape
	frame.guide = t:CreateTexture(nil, "BACKGROUND")
	frame.guide:SetTexture("Interface\\AddOns\\ActionWheels\\Textures\\Circle")
	frame.guide:SetWidth(2 * RING_R + 14)
	frame.guide:SetHeight(2 * RING_R + 14)
	frame.guide:SetPoint("CENTER", frame.ring, "CENTER", 0, 0)
	frame.guide:SetVertexColor(0.15, 0.16, 0.22, 0.55)
	-- the hub in the middle of the preview: the wheel's name, and what the selected slot is
	frame.hubName = UI.Text(t, "", 16, UI.c.gold, 130, "CENTER")
	frame.hubName:SetPoint("CENTER", frame.ring, "CENTER", 0, 8)
	frame.hubSub = UI.Text(t, "", 11, UI.c.muted, 130, "CENTER")
	frame.hubSub:SetPoint("CENTER", frame.ring, "CENTER", 0, -10)
	for i = 1, AW.MAXSLOTS do
		local b = CreateFrame("Button", nil, t)
		b:SetWidth(RING_BTN)
		b:SetHeight(RING_BTN)
		b:RegisterForClicks("LeftButtonUp")
		b.selectedMark = false
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints(b)
		b.bg:SetTexture(WHITE)
		b.bg:SetVertexColor(UI.c.field[1], UI.c.field[2], UI.c.field[3], 1)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetWidth(RING_BTN - 6)
		b.icon:SetHeight(RING_BTN - 6)
		b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.border = AW.SquareBorder(b, "OVERLAY", 2)
		b.plus = UI.Text(b, "", 20, UI.c.muted, RING_BTN, "CENTER")
		b.plus:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.hl = b:CreateTexture(nil, "HIGHLIGHT")
		b.hl:SetAllPoints(b)
		b.hl:SetTexture(WHITE)
		b.hl:SetVertexColor(UI.c.accent[1], UI.c.accent[2], UI.c.accent[3], 0.25)
		local function onDrop()
			if GetCursorInfo and GetCursorInfo() then
				local _, id = Cur()
				if AW.DropOnSlot(id, i) then sel = i; RefreshWheels() end
				return true
			end
		end
		b:SetScript("OnReceiveDrag", onDrop)
		b:SetScript("OnClick", function() if not onDrop() then SelectSlot(i) end end)
		ringButtons[i] = b
	end
end

local function BuildWheelsTab(t)
	local C = UI.c
	-- pane backgrounds
	local left = UI.Panel(t, 196, TAB_H)
	left:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
	local centre = UI.Panel(t, 336, TAB_H)
	centre:SetPoint("TOPLEFT", t, "TOPLEFT", 208, 0)
	local right = UI.Panel(t, 236, TAB_H)
	right:SetPoint("TOPLEFT", t, "TOPLEFT", 556, 0)

	-- left: the wheels
	local L = UI.Stack(left, "wheels-left", 10, 10, 176, 196, TAB_H)
	L:Header("Wheels")
	L.gap = 3
	frame.wheelRows = {}
	for i = 1, AW.MAXWHEELS do
		frame.wheelRows[i] = L:Button("", function()
			local p = AW.P()
			local id = p.order[i]
			if not id then return end
			if AW.InCombat() then -- view-only: look at the wheel without changing which one is selected
				viewId = id
				sel = 1
				RefreshWheels()
				return
			end
			viewId = nil
			p.current = id
			AW.ApplyLayout()
			sel = 1
			RefreshWheels()
		end, 22, "row")
	end
	L.gap = 8
	L:Mark("below") -- everything from here on moves up when there are fewer than 8 wheels
	frame.leftStack = L
	local del
	local row = L:Buttons({
		{ "New", function()
			if Locked() then return end
			local p = AW.P()
			local id, err = AW.NewWheel(p, "")
			if not id then AW.Print(err) return end
			p.current = id
			AW.ApplyLayout(); sel = 1; RefreshWheels()
		end, nil, "success" },
		{ "Copy", function()
			if Locked() then return end
			local p = AW.P()
			local id, err = AW.DuplicateWheel(p, p.current)
			if not id then AW.Print(err) return end
			p.current = id
			AW.ApplyLayout(); sel = 1; RefreshWheels()
		end },
		{ "Delete", function()
			if Locked() then return end
			if not del.armed then
				del.armed = true
				del:SetText("Sure?")
				AW.After(3, function() del.armed = false; del:SetText("Delete") end)
				return
			end
			del.armed = false
			del:SetText("Delete")
			local p = AW.P()
			local ok, err = AW.DeleteWheel(p, p.current)
			if not ok then AW.Print(err) return end
			AW.ApplyLayout(); sel = 1; RefreshWheels()
		end, nil, "danger" },
	}, 24)
	del = row[3]
	del.armed = false
	L:Buttons({
		{ "Move up", function()
			if Locked() then return end
			local p = AW.P()
			if AW.MoveWheel(p, p.current, -1) then AW.ApplyLayout(); RefreshWheels() end
		end },
		{ "Move down", function()
			if Locked() then return end
			local p = AW.P()
			if AW.MoveWheel(p, p.current, 1) then AW.ApplyLayout(); RefreshWheels() end
		end },
	}, 24)
	L:Space(4)
	L:Header("This wheel")
	frame.wheelName = L:Edit("Name", function(txt)
		if Locked() or txt == "" then return end
		local _, _, def = Cur()
		def.name = string.sub(txt, 1, 40)
		AW.ApplyLayout(); RefreshWheels()
	end, function() RefreshWheels() end)
	frame.autoBox = L:Edit("Opens first when (e.g. [mounted])", function(txt)
		if Locked() then return end
		local _, _, def = Cur()
		if txt == "" then def.auto = nil
		elseif AW.ValidCondition(txt) then def.auto = txt
		else AW.Print("Use macro conditions in brackets, e.g. [mounted] or [stance:1,combat]") end
		AW.ApplyLayout(); RefreshWheels()
	end, function() RefreshWheels() end)
	L:Check("Movable on-screen button",
		function() local _, _, def = Cur(); return def.launcher and def.launcher.show and true or false end,
		function(v)
			if Locked() then return false end
			local _, _, def = Cur()
			def.launcher = def.launcher or {}
			def.launcher.show = v
			AW.PlaceLaunchers()
		end)
	local kb = L:Buttons({
		{ "Key: none", function(_, mb)
			if Locked() then return end
			local _, id = Cur()
			if mb == "RightButton" then AW.AssignKey(id, nil, "") return end
			AW.CaptureKey("opening this wheel", function(k) AW.AssignKey(id, nil, k) end)
		end, nil, "key" },
		{ "To action bar", function()
			if Locked() then return end
			local _, id = Cur()
			AW.MakeActionBarMacro(id)
		end, nil, "info" },
	}, 24)
	frame.wheelKeyBtn = kb[1]

	-- centre: the wheel preview
	local M = UI.Stack(centre, "wheels-centre", 10, 10, 316, 336, TAB_H)
	M:Header("Preview")
	local sc = M:Buttons({
		{ "-", function()
			if Locked() then return end
			local _, _, def = Cur()
			def.slots = math.max(AW.MINSLOTS, def.slots - 1)
			AW.ApplyLayout(); RefreshWheels()
		end, 40 },
		{ "", nil, nil, "flat" },
		{ "+", function()
			if Locked() then return end
			local _, _, def = Cur()
			def.slots = math.min(AW.MAXSLOTS, def.slots + 1)
			AW.ApplyLayout(); RefreshWheels()
		end, 40 },
	}, 24)
	frame.slotCount = sc[2]
	UI.Record("wheels-centre", "ring area", 10, RING_TOP, 316, 330, 336, TAB_H)
	BuildRing(centre)
	local hint = UI.Text(centre, "Click a slot to edit it, or drop a spell, item or macro on it. Right-click a slice on the real wheel for a quick menu.", 11, C.muted, 316, "LEFT")
	hint:SetPoint("TOPLEFT", centre, "TOPLEFT", 10, -(RING_TOP + 340))
	UI.Record("wheels-centre", "preview hint", 10, RING_TOP + 340, 316, 42, 336, TAB_H)

	-- right: the slot
	local R = UI.Stack(right, "wheels-right", 10, 10, 216, 236, TAB_H)
	frame.rightStack = R
	frame.slotTitle = R:Title("Slot 1")
	local specs = {}
	for i, k in ipairs(KINDS) do
		specs[i] = { k[2], function() formKind = k[1]; LoadForm() end }
	end
	frame.kindButtons = R:Buttons(specs, 24)
	frame.valueBox = R:Edit("Value")
	frame.valueBox:SetMaxLetters(255)
	R.gap = 4
	frame.hint = R:Note(string.rep("x", 112), 11) -- room for 4 lines; the controls below move up for shorter hints
	frame.hint:SetText("")
	R.gap = 8
	R:Mark("afterHint")
	R:Space(4)
	frame.labelBox = R:Edit("Label (optional)")
	frame.labelBox:SetMaxLetters(24)
	R:Caption("Icon (optional)")
	R:Cols(24, {
		{ name = "icon box", build = function(parent, w)
			frame.iconBox = UI.Edit(parent, w, 24)
			return frame.iconBox
		end },
		{ name = "icon picker", w = 56, build = function(parent, w)
			return UI.Button(parent, "Pick...", w, 24, function()
				if Locked() then return end
				UI.OpenIconPicker(function(v) frame.iconBox:SetText(tostring(v)) end)
			end)
		end },
	})
	local colorOptions = { { "none", "None" } }
	for _, nm in ipairs(AW.COLOR_ORDER) do colorOptions[#colorOptions + 1] = { nm, string.upper(string.sub(nm, 1, 1)) .. string.sub(nm, 2) } end
	R:Cycle("Border colour", colorOptions,
		function()
			local _, _, def = Cur()
			local sl = def.items[sel]
			return (sl and sl.color) or "none"
		end,
		function(v)
			if Locked() then return false end
			local _, _, def = Cur()
			local sl = def.items[sel]
			if not sl then return false end
			sl.color = (v ~= "none") and v or nil
			AW.ApplyLayout()
			RefreshWheels()
		end)
	R:Check("On the cooldown strip",
		function() local _, _, def = Cur(); local sl = def.items[sel]; return sl and sl.track and true or false end,
		function(v)
			if Locked() then return false end
			local _, _, def = Cur()
			local sl = def.items[sel]
			if not sl then return false end
			sl.track = v and true or nil
			AW.TrackerRefresh()
		end)
	frame.slotKeyBtn = R:Button("Set key", function(_, mb)
		if Locked() then return end
		local _, id, def = Cur()
		if not def.items[sel] then AW.Print("Put something in the slot first, then give it a key.") return end
		if mb == "RightButton" then AW.AssignKey(id, sel, "") return end
		AW.CaptureKey("slot " .. sel, function(k) AW.AssignKey(id, sel, k) end)
	end, 24, "key")
	R:Space(6)
	-- the actions: Save is the main one (filled), Clear is destructive (red)
	R:Buttons({
		{ "Save slot", SaveForm, nil, "primary" },
		{ "Clear slot", function()
			if Locked() then return end
			local _, _, def = Cur()
			def.items[sel] = nil
			frame.status:SetText("")
			AW.ApplyLayout(); RefreshWheels()
		end, nil, "danger" },
	}, 26)
	R:Buttons({
		{ "Swap <", function()
			if Locked() then return end
			local _, id, def = Cur()
			local other = (sel - 2) % def.slots + 1
			if AW.SwapSlots(AW.P(), id, sel, other) then sel = other; AW.ApplyLayout(); RefreshWheels() end
		end },
		{ "Swap >", function()
			if Locked() then return end
			local _, id, def = Cur()
			local other = sel % def.slots + 1
			if AW.SwapSlots(AW.P(), id, sel, other) then sel = other; AW.ApplyLayout(); RefreshWheels() end
		end },
	}, 24)
	frame.status = R:Note("Saved.", 11)
	frame.status:SetText("")
end

-- Open the editor on a given slot (the wheel's right-click menu uses this).
function AW.EditSlot(wheelId, idx)
	local p = AW.P()
	if not p.wheels[wheelId] then return end
	if AW.InCombat() then
		viewId = wheelId -- view-only in combat
	else
		viewId = nil
		p.current = wheelId
		AW.ApplyLayout()
	end
	if not frame then AW.BuildConfig() end
	sel = idx
	RefreshWheels()
	AW.SelectConfigTab(1)
	frame:Show()
end

---------------------------------------------------------------------------
-- Settings tab
---------------------------------------------------------------------------
local function BuildSettingsTab(t)
	local A = UI.Stack(t, "settings", 0, 0, 380, TAB_W, TAB_H)
	A:Header("Opening the wheel")
	A:Cycle("Key behaviour", { { "toggle", "Press to open / close" }, { "hold", "Hold to show" }, { "auto", "Auto: hold in combat, press out of combat" } },
		function() return S().openMode end, function(v) if Locked() then return false end S().openMode = v; AW.ApplyLayout() end)
	A:Cycle("Opens at", { { "cursor", "The mouse cursor" }, { "center", "The screen centre" } },
		function() return S().openAt end, function(v) if Locked() then return false end S().openAt = v; AW.ApplyLayout() end)
	A:Cycle("Action bar buttons open", { { "center", "At the screen centre" }, { "cursor", "At the mouse cursor" } },
		function() return S().barOpenAt end, function(v) if Locked() then return false end S().barOpenAt = v; AW.ApplyLayout() end)
	A:Cycle("The key opens", { { "last", "The last wheel I used" }, { "selected", "The wheel I'm editing" } },
		function() return S().openFirst end, function(v) if Locked() then return false end S().openFirst = v; AW.ApplyLayout() end)
	A:Space(6)
	A:Header("Clicking and scrolling")
	A:Cycle("After clicking a spell", { { "success", "Close when it casts" }, { "click", "Close right away" }, { "never", "Stay open" } },
		function() return S().closeMode end, function(v) if Locked() then return false end S().closeMode = v; AW.ApplyLayout() end)
	A:Check("Mouse wheel switches wheels",
		function() return S().wheelScroll end, function(v) if Locked() then return false end S().wheelScroll = v; AW.ApplyLayout() end)
	A:Check("Reverse the mouse wheel direction",
		function() return S().wheelReverse end, function(v) if Locked() then return false end S().wheelReverse = v; AW.ApplyLayout() end)

	local B = UI.Stack(t, "settings", 412, 0, 380, TAB_W, TAB_H)
	B:Header("Buttons and profiles")
	B:Check("Show the minimap button",
		function() return not ActionWheelsDB.minimap.hide end,
		function(v) ActionWheelsDB.minimap.hide = not v; AW.UpdateMinimap() end)
	B:Check("Separate wheels for this character",
		function() return AW.UsingCharProfile() end,
		function(v)
			if Locked() then return false end
			AW.SetCharProfile(v)
			AW.ApplyLayout()
			sel = 1
			RefreshWheels()
		end)
	B:Check("Show a 'last wheel' button on screen",
		function() return not ActionWheelsDB.launcher.hide end,
		function(v)
			if Locked() then return false end
			ActionWheelsDB.launcher.hide = not v
			AW.PlaceLaunchers()
		end)
	B:Check("Lock the on-screen buttons (Shift + drag moves them)",
		function() return ActionWheelsDB.launcher.locked end,
		function(v) ActionWheelsDB.launcher.locked = v end)
	B:Space(4)
	B:Buttons({
		{ "Key bindings...", function() AW.OpenKeyBindings() end },
		{ "Last wheel -> action bar", function()
			if Locked() then return end
			AW.MakeActionBarMacro("last")
		end, nil, "info" },
	}, 26)
	B:Space(8)
	B:Header("Troubleshooting")
	B:Check("Keep a debug log (it records by itself)",
		function() return ActionWheelsDB.logOn == true end,
		function(v) ActionWheelsDB.logOn = v end)
	B:Button("Open the log (copy it to share)", function() AW.ShowLog() end, 26, "info")
	B:Space(8)
	B:Header("Reset")
	local reset
	reset = B:Button("Restore the starter wheel", function()
		if Locked() then return end
		if not reset.armed then
			reset.armed = true
			reset:SetText("Click again to confirm")
			AW.After(3, function() reset.armed = false; reset:SetText("Restore the starter wheel") end)
			return
		end
		reset.armed = false
		reset:SetText("Restore the starter wheel")
		AW.ResetProfile()
		AW.ApplyLayout()
		sel = 1
		RefreshWheels()
	end, 26, "danger")
	reset.armed = false
	B:Note("Wheels are edited in the Wheels tab. The key to open the wheel is set under Esc > Key Bindings > AddOns > ActionWheels.", 11)
end

---------------------------------------------------------------------------
-- Look tab preview: a live, scaled copy of the wheel that follows the sliders. It uses the same
-- formulas as the real wheel (Wheel.lua, LayoutPage), so the proportions match.
---------------------------------------------------------------------------
local PV_AREA = 270 -- the square the preview must fit in
local pv

RefreshLookPreview = function()
	if not pv then return end
	local S = AW.P().settings
	local _, id, def = Cur()
	local btn, hs, fs, scale = S.buttonSize or 56, S.hubScale or 1, S.fontScale or 1, S.scale or 1
	local n = def.slots
	-- the real wheel's ring radius (see LayoutPage)
	local minR = math.max(48 * hs + btn / 2 + 8, 1.15 * btn / (2 * math.sin(math.pi / n)))
	local radius = math.max(S.radius or 105, minR)
	local diameter = (2 * (radius + btn / 2)) * scale
	local k = math.min(1, PV_AREA / diameter) -- shrink to fit when the real wheel would be bigger
	local f = scale * k                        -- the factor applied to every real size
	local FONT = "Fonts\\ARIALN.TTF"
	local function font(fsx, size) fsx:SetFont(FONT, math.max(6, size)) end

	-- the hub
	pv.hub:SetWidth(96 * hs * f)
	pv.hub:SetHeight(96 * hs * f)
	font(pv.name, 12 * fs * f)
	pv.name:SetWidth(84 * hs * f)
	pv.name:SetText(def.name)
	pv.name:ClearAllPoints()
	pv.name:SetPoint("CENTER", pv.center, "CENTER", 0, 16 * hs * f)
	font(pv.num, 10 * fs * f)
	pv.num:SetText("1/" .. #AW.P().order)
	pv.num:ClearAllPoints()
	pv.num:SetPoint("CENTER", pv.center, "CENTER", 0, -10 * hs * f)
	for i, side in ipairs({ -1, 1 }) do
		local a = pv.arrows[i]
		a:SetWidth(22 * hs * f)
		a:SetHeight(18 * hs * f)
		a:ClearAllPoints()
		a:SetPoint("CENTER", pv.center, "CENTER", side * 26 * hs * f, -10 * hs * f)
		font(a.t, 12 * fs * f)
	end
	-- the slots
	local step = 2 * math.pi / n
	for i = 1, AW.MAXSLOTS do
		local b = pv.slots[i]
		if i <= n then
			local a = (i - 1) * step
			b:SetWidth(btn * f)
			b:SetHeight(btn * f)
			b:ClearAllPoints()
			b:SetPoint("CENTER", pv.center, "CENTER", math.sin(a) * radius * f, math.cos(a) * radius * f)
			b.icon:SetWidth(math.max(2, (btn - 6) * f))
			b.icon:SetHeight(math.max(2, (btn - 6) * f))
			local slot = def.items[i]
			local tex = AW.SlotIcon(slot)
			if tex then b.icon:SetTexture(tex); b.icon:Show() else b.icon:Hide() end
			local cr, cg, cb = AW.SlotColor(slot)
			if cr then b.border:SetVertexColor(cr, cg, cb, 1) else b.border:SetVertexColor(0.4, 0.45, 0.55, 1) end
			font(b.count, 14 * fs * f)
			-- a sample item count shows the text size; on two opposite slots, so the ring looks balanced
			local sample = (i == 1) or (n % 2 == 0 and i == n / 2 + 1)
			b.count:SetText(sample and "3" or "")
			b:Show()
		else
			b:Hide()
		end
	end
	pv.state = { radius = radius, diameter = diameter, k = k, f = f, n = n }
	pv.note:SetText(k < 1 and string.format("Shown at %d%% of its real size to fit.", math.floor(k * 100 + 0.5))
		or "Shown at its real size.")
end

AW.LookPreview = function() return pv end

local function BuildLookPreview(t, x, y, w, h)
	local C = UI.c
	local panel = UI.Panel(t, w, h)
	panel:SetPoint("TOPLEFT", t, "TOPLEFT", x, -y)
	UI.Record("look", "wheel preview", x, y, w, h, TAB_W, TAB_H)
	local P = UI.Stack(panel, "look-preview", 10, 10, w - 20, w, h)
	P:Header("Preview")
	pv = { slots = {}, arrows = {} }
	pv.center = CreateFrame("Frame", nil, panel)
	pv.center:SetWidth(1)
	pv.center:SetHeight(1)
	pv.center:SetPoint("TOPLEFT", panel, "TOPLEFT", w / 2, -(34 + PV_AREA / 2))
	pv.hub = pv.center:CreateTexture(nil, "BACKGROUND")
	pv.hub:SetTexture("Interface\\AddOns\\ActionWheels\\Textures\\Circle")
	pv.hub:SetVertexColor(0.04, 0.04, 0.08, 0.95)
	pv.hub:SetPoint("CENTER", pv.center, "CENTER", 0, 0)
	-- the hub's text lives on the same frame as the hub disc, drawn above it (text on the panel would
	-- sit underneath the disc, because the disc belongs to a child frame)
	pv.name = UI.Text(pv.center, "", 12, C.gold, nil, "CENTER")
	pv.num = UI.Text(pv.center, "", 10, C.muted, nil, "CENTER")
	for i = 1, 2 do
		local a = CreateFrame("Frame", nil, panel)
		a.bg = a:CreateTexture(nil, "BACKGROUND")
		a.bg:SetAllPoints(a)
		a.bg:SetTexture(WHITE)
		a.bg:SetVertexColor(0.19, 0.21, 0.29, 1)
		a.t = UI.Text(a, i == 1 and "<" or ">", 12, C.text, nil, "CENTER")
		a.t:SetPoint("CENTER", a, "CENTER", 0, 0)
		pv.arrows[i] = a
	end
	for i = 1, AW.MAXSLOTS do
		local b = CreateFrame("Frame", nil, panel)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints(b)
		b.bg:SetTexture(WHITE)
		b.bg:SetVertexColor(0.05, 0.05, 0.09, 0.92)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.border = AW.SquareBorder(b, "OVERLAY", 2)
		b.count = UI.Text(b, "", 14, { 1, 1, 1 }, nil, "RIGHT")
		b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
		pv.slots[i] = b
	end
	pv.note = UI.Text(panel, "", 11, C.muted, w - 20, "LEFT")
	pv.note:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 10, 10)
	UI.Record("look-preview", "preview note", 10, h - 24, w - 20, 14, w, h)
	UI.Record("look-preview", "preview area", 50, 34, PV_AREA, PV_AREA, w, h)
end

---------------------------------------------------------------------------
-- Look tab
---------------------------------------------------------------------------
local function BuildLookTab(t)
	-- a size setting: refused in combat, applied to the real wheel, and shown in the preview
	local function size(field)
		return function(v)
			if Locked() then return false end
			S()[field] = v
			AW.ApplyLayout()
			RefreshLookPreview()
		end
	end
	local A = UI.Stack(t, "look", 0, 0, 380, TAB_W, TAB_H)
	A:Header("Size")
	A:Slider("Button size", 40, 110, 1, function() return S().buttonSize end, size("buttonSize"))
	A:Slider("Minimum ring radius", 70, 200, 1, function() return S().radius end, size("radius"))
	A:Slider("Whole wheel scale", 0.6, 2, 0.05, function() return S().scale end, size("scale"), "%.2f")
	A:Slider("Text size", 0.7, 2.5, 0.1, function() return S().fontScale end, size("fontScale"), "%.1f")
	A:Slider("Centre controls size", 0.8, 2.5, 0.1, function() return S().hubScale end, size("hubScale"), "%.1f")
	local winSize = A:Slider("Settings window size", 0.8, 1.5, 0.05, function() return ActionWheelsDB.uiScale or 1 end,
		function(v) ActionWheelsDB.uiScale = v; if frame then frame:SetScale(v) end end, "%.2f")
	winSize.allowCombat = true -- only changes this window, so it stays adjustable in combat
	A:Note("Click a slider's bar to jump there, or use the - and + buttons to step. The ring grows by itself when the buttons need more room.", 11)

	local B = UI.Stack(t, "look", 412, 0, 380, TAB_W, TAB_H)
	B:Header("On the wheel")
	B:Check("Show tooltips when hovering a slot",
		function() return S().tooltips ~= false end, function(v) if Locked() then return false end S().tooltips = v end)
	B:Check("Show the global cooldown on spell slots",
		function() return S().showGcd ~= false end, function(v) if Locked() then return false end S().showGcd = v end)
	B:Check("Play sounds (a soft tick between slots, a click on use)",
		function() return S().sounds end, function(v) if Locked() then return false end S().sounds = v end)
	BuildLookPreview(t, 412, B.cur + 6, 380, TAB_H - B.cur - 6)
end

---------------------------------------------------------------------------
-- Tracker tab: the on-screen cooldown strip
---------------------------------------------------------------------------
local function TR() return ActionWheelsDB.tracker end

local function BuildTrackerTab(t)
	local A = UI.Stack(t, "tracker", 0, 0, 380, TAB_W, TAB_H)
	A:Header("Cooldown strip")
	A:Note("A small row of icons on screen, even with the wheel closed, that shows when your spells are ready again.", 11)
	A:Check("Show the cooldown strip", function() return not TR().hide end, function(v) TR().hide = not v; AW.TrackerRefresh() end)
	A:Check("Add spells with long cooldowns automatically", function() return TR().auto end, function(v) TR().auto = v; AW.TrackerRefresh() end)
	A:Slider("Long means at least (seconds)", 10, 300, 5, function() return TR().threshold end, function(v) TR().threshold = v end)
	A:Slider("Icon size", 24, 64, 1, function() return TR().size end, function(v) TR().size = v end)
	A:Cycle("Grows to the", { { "right", "Right" }, { "down", "Down" }, { "left", "Left" }, { "up", "Up" } },
		function() return TR().dir end, function(v) TR().dir = v; AW.TrackerRefresh() end)

	local B = UI.Stack(t, "tracker", 412, 0, 380, TAB_W, TAB_H)
	B:Header("Alerts and position")
	B:Check("Flash an icon when it is ready", function() return TR().flash end, function(v) TR().flash = v end)
	B:Check("Play a sound when it is ready", function() return TR().sound end, function(v) TR().sound = v end)
	local soundOptions = {}
	for _, s in ipairs(AW.READY_SOUNDS) do soundOptions[#soundOptions + 1] = { s.key, s.label } end
	B:Cycle("Ready sound (click to change, right-click goes back)", soundOptions,
		function() return TR().soundName end,
		function(v) TR().soundName = v; AW.PlayReadySound(v, TR().soundVolume) end)
	local vol = B:Slider("Sound volume (our own sounds)", 20, 100, 20,
		function() return TR().soundVolume end,
		function(v) TR().soundVolume = AW.SoundLevel(v) end, "%d%%")
	B:Button("Test the sound", function() AW.PlayReadySound(TR().soundName, TR().soundVolume) end, 24, "info")
	B:Check("Unlock to move (shows a blue box to drag)", function() return not TR().locked end, function(v) TR().locked = not v; AW.TrackerRefresh() end)
	B:Button("Reset position", function() if Locked() then return end AW.TrackerResetPosition() end, 26, "warn")
	B:Note("Shift + drag any icon moves it even when locked.", 11)
	B:Space(6)
	B:Note("To always show a spell, tick \"On the cooldown strip\" on its slot in the Wheels tab. Spells with long cooldowns also appear while they cool down and for a few seconds after. Items are not tracked yet.", 11)
end

---------------------------------------------------------------------------
-- Share tab (import / export)
---------------------------------------------------------------------------
local function BuildShareTab(t)
	local A = UI.Stack(t, "share", 0, 0, 780, TAB_W, TAB_H)
	A:Header("Share wheels")
	A:Note("Export gives you text to paste to a friend (or another character). To import, paste it into the box and press Import. Links between wheels, keys and on-screen buttons are not shared.", 12)
	frame.shareBox = UI.Edit(t, 780, 26)
	frame.shareBox:SetMaxLetters(0)
	frame.shareBox:SetScript("OnTextChanged", function() pendingImport = nil end)
	frame.shareBox:ClearAllPoints()
	frame.shareBox:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -A.cur)
	UI.Record("share", "share box", 0, A.cur, 780, 26, TAB_W, TAB_H)
	A.cur = A.cur + 32
	local function status(msg) frame.shareStatus:SetText(msg or "") end
	A:Buttons({
		{ "Export this wheel", function()
			local _, id = Cur()
			frame.shareBox:SetText(AW.ExportWheels({ id }))
			frame.shareBox:HighlightText()
			frame.shareBox:SetFocus()
			status("Wheel exported. Press Ctrl+C to copy it.")
		end, 180, "info" },
		{ "Export all wheels", function()
			frame.shareBox:SetText(AW.ExportWheels())
			frame.shareBox:HighlightText()
			frame.shareBox:SetFocus()
			status("All wheels exported. Press Ctrl+C to copy it.")
		end, 180, "info" },
		{ "Import", function()
			if Locked() then return end
			local text = frame.shareBox:GetText()
			local result, err = AW.PreviewImport(text)
			if not result then status("|cffff6060" .. err .. "|r") pendingImport = nil return end
			if #result.macros > 0 and pendingImport ~= text then
				-- macros run as if you wrote them: make the player look first
				pendingImport = text
				status("|cffffb030This import contains macros that run when you click them:|r\n" ..
					table.concat(result.macros, "\n", 1, math.min(#result.macros, 6)) ..
					"\nPress Import again to accept.")
				return
			end
			local ids = AW.CommitImport(result)
			pendingImport = nil
			if #ids > 0 then AW.P().current = ids[1] end
			AW.ApplyLayout()
			sel = 1
			RefreshWheels()
			status("|cff60ff60Imported " .. #ids .. " wheel(s)." .. (#ids < #result.wheels and " (Wheel limit reached.)" or "") .. "|r")
		end, 180, "primary" },
	}, 26)
	frame.shareStatus = A:Note(string.rep("x", 400), 12)
	frame.shareStatus:SetText("")
end

---------------------------------------------------------------------------
-- The window and its tabs
---------------------------------------------------------------------------
local function SelectTab(i)
	for k, t in ipairs(tabs) do
		if k == i then t:Show() else t:Hide() end
	end
	for k, b in ipairs(tabButtons) do b:SetSelected(k == i) end
end

local function Build()
	frame = CreateFrame("Frame", "ActionWheelsConfig", UIParent)
	frame:SetWidth(WIN_W)
	frame:SetHeight(WIN_H)
	frame:SetFrameStrata("DIALOG")
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function() frame:StartMoving() end)
	frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
	frame:SetScale((ActionWheelsDB and ActionWheelsDB.uiScale) or 1)
	frame.bg = frame:CreateTexture(nil, "BACKGROUND")
	frame.bg:SetAllPoints(frame)
	frame.bg:SetTexture(WHITE)
	frame.bg:SetVertexColor(UI.c.bg[1], UI.c.bg[2], UI.c.bg[3], UI.c.bg[4])
	frame.border = AW.SquareBorder(frame, "BORDER", 1)
	frame.border:SetVertexColor(UI.c.line[1], UI.c.line[2], UI.c.line[3], 1)

	local title = UI.Text(frame, "ActionWheels", 18, UI.c.text, nil, "LEFT")
	title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -11)
	UI.Record("window", "title", 16, 11, 130, 22, WIN_W, WIN_H)
	local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local ver = meta and meta("ActionWheels", "Version")
	local verText = UI.Text(frame, type(ver) == "string" and ("v" .. ver) or "", 11, UI.c.muted, nil, "LEFT")
	verText:SetPoint("LEFT", title, "RIGHT", 8, -2) -- right after the title, whatever its width
	UI.Record("window", "version", 16 + 130 + 8, 17, 60, 14, WIN_W, WIN_H)
	local close = UI.Button(frame, "x", 28, 24, function() frame:Hide() end, "danger")
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -10)
	UI.Record("window", "close", WIN_W - 12 - 28, 10, 28, 24, WIN_W, WIN_H)
	frame:Hide()
	tinsert(UISpecialFrames, "ActionWheelsConfig")

	local names = { "Wheels", "Settings", "Look", "Tracker", "Share" }
	local builders = { BuildWheelsTab, BuildSettingsTab, BuildLookTab, BuildTrackerTab, BuildShareTab }
	for i, n in ipairs(names) do
		local b = UI.Tab(frame, n, 104, 28, function() SelectTab(i) end)
		b:SetPoint("TOPLEFT", frame, "TOPLEFT", 14 + (i - 1) * 108, -40)
		UI.Record("window", "tab " .. n, 14 + (i - 1) * 108, 40, 104, 28, WIN_W, WIN_H)
		tabButtons[i] = b
		local t = CreateFrame("Frame", nil, frame)
		t:SetPoint("TOPLEFT", frame, "TOPLEFT", TAB_X, -TAB_Y)
		t:SetWidth(TAB_W)
		t:SetHeight(TAB_H)
		tabs[i] = t
		builders[i](t)
	end
	UI.Record("window", "tab area", TAB_X, TAB_Y, TAB_W, TAB_H, WIN_W, WIN_H)

	-- view-only in combat: a banner in the header, and a light dim over the contents (it does not
	-- take the mouse, so wheels and slots can still be browsed)
	frame.banner = UI.Text(frame, "IN COMBAT: view only. Editing unlocks when combat ends.", 12, { 1, 0.78, 0.3 }, 430, "RIGHT")
	frame.banner:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -52, -17)
	frame.banner:Hide()
	UI.Record("window", "combat banner", WIN_W - 52 - 430, 17, 430, 14, WIN_W, WIN_H)
	frame.dim = CreateFrame("Frame", nil, frame)
	frame.dim:SetPoint("TOPLEFT", frame, "TOPLEFT", TAB_X, -TAB_Y)
	frame.dim:SetWidth(TAB_W)
	frame.dim:SetHeight(TAB_H)
	frame.dim:SetFrameLevel(frame:GetFrameLevel() + 60)
	frame.dim:EnableMouse(false)
	frame.dim.tex = frame.dim:CreateTexture(nil, "OVERLAY")
	frame.dim.tex:SetAllPoints(frame.dim)
	frame.dim.tex:SetTexture(WHITE)
	frame.dim.tex:SetVertexColor(0, 0, 0, 0.18)
	frame.dim:Hide()
end

-- The settings window can be opened in combat, as a view-only window: a banner says so, the contents
-- are dimmed a little, and every change is refused until combat ends (see readOnly in UI.lua).
function AW.UpdateConfigCombat(inCombat)
	if inCombat == nil then inCombat = AW.InCombat() end
	if inCombat then
		for _, e in ipairs(UI.edits) do -- take the cursor out of any text box
			e.blocked = true
			e:ClearFocus()
			e.blocked = false
		end
	else
		viewId = nil -- back to the wheel that is really selected
	end
	if frame then
		if inCombat then frame.banner:Show(); frame.dim:Show() else frame.banner:Hide(); frame.dim:Hide() end
		if frame:IsShown() then RefreshWheels() end
	end
end

AW.BuildConfig = function() Build() end
AW.ConfigFrame = function() return frame end
AW.SelectConfigTab = function(i) SelectTab(i) end

function AW.ConfigShown() return frame and frame:IsShown() or false end

function AW.RefreshConfig()
	if frame and frame:IsShown() then RefreshWheels() end
end

function AW.HideConfig()
	if frame and frame:IsShown() then frame:Hide() end
end

function AW.ShowConfig()
	if not frame then Build() end
	if frame:IsShown() then frame:Hide() return end
	if not AW.InCombat() then viewId = nil end
	AW.UpdateConfigCombat()
	RefreshWheels()
	SelectTab(1)
	frame:Show()
end
