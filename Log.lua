-- Log: a debug log that records by itself and survives /reload and logging out, for problems that happen
-- in the middle of combat when typing /aw debug is not possible. Open it later with /aw log and copy it.
-- It records state changes only (not every update), so it stays small: the last MAX lines are kept.
ActionWheels = ActionWheels or {}
local AW = ActionWheels
local UI = AW.UI

local MAX = 600

function AW.LogEnabled()
	return ActionWheelsDB ~= nil and ActionWheelsDB.logOn == true
end

-- A line like "21:04:09   1523.4 [C] strip: Trueshot cooldown START ..."
function AW.Log(msg)
	local db = ActionWheelsDB
	if not (db and db.logOn) then return end
	local log = db.log
	if not log then log = {}; db.log = log end
	local clock = date and date("%H:%M:%S") or "--:--:--"
	log[#log + 1] = string.format("%s %8.1f %s%s", clock, GetTime(), AW.InCombat() and "[C] " or "    ", tostring(msg))
	if #log > MAX + 50 then -- trim the oldest in one go
		local kept = {}
		for i = #log - MAX + 1, #log do kept[#kept + 1] = log[i] end
		db.log = kept
	end
end

function AW.LogLines()
	return (ActionWheelsDB and ActionWheelsDB.log) or {}
end

function AW.LogClear()
	if ActionWheelsDB then ActionWheelsDB.log = {} end
end

function AW.LogText()
	local lines = AW.LogLines()
	if #lines == 0 then
		return "(the log is empty" .. (AW.LogEnabled() and ")" or " - logging is off: /aw log on)")
	end
	return "ActionWheels log (" .. #lines .. " lines; [C] = in combat; times: clock, game seconds)\n" .. table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- A window to read and copy the log
---------------------------------------------------------------------------
local win

local function Fill()
	if not win then return end
	local text = AW.LogText()
	win.edit:SetText(text)
	local _, lines = string.gsub(text, "\n", "\n")
	win.edit:SetHeight(math.max(380, (lines + 2) * 14))
	win.status:SetText(AW.LogEnabled() and "Recording." or "Not recording (press Record to start).")
	win.toggle:SetText(AW.LogEnabled() and "Stop recording" or "Record")
	AW.After(0.05, function() win.scroll:SetVerticalScroll(win.scroll:GetVerticalScrollRange()) end) -- newest at the bottom
end

function AW.ShowLog()
	if not win then
		win = CreateFrame("Frame", "ActionWheelsLogWindow", UIParent)
		win:SetWidth(780)
		win:SetHeight(520)
		win:SetFrameStrata("DIALOG")
		win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		win:SetMovable(true)
		win:EnableMouse(true)
		win:SetClampedToScreen(true)
		win:RegisterForDrag("LeftButton")
		win:SetScript("OnDragStart", function() win:StartMoving() end)
		win:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
		win.bg = win:CreateTexture(nil, "BACKGROUND")
		win.bg:SetAllPoints(win)
		win.bg:SetTexture("Interface\\\\Buttons\\\\WHITE8X8")
		win.bg:SetVertexColor(UI.c.bg[1], UI.c.bg[2], UI.c.bg[3], UI.c.bg[4])
		win.border = AW.SquareBorder(win, "BORDER", 1)
		win.border:SetVertexColor(UI.c.line[1], UI.c.line[2], UI.c.line[3], 1)
		win.title = UI.Text(win, "ActionWheels log", 16, UI.c.text, nil, "LEFT")
		win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -12)
		win.help = UI.Text(win, "Click in the box, press Ctrl+A then Ctrl+C to copy it all, and paste it where you need it.", 11, UI.c.muted, 520, "LEFT")
		win.help:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -34)
		win.status = UI.Text(win, "", 11, UI.c.head, 200, "RIGHT")
		win.status:SetPoint("TOPRIGHT", win, "TOPRIGHT", -16, -16)
		win.scroll = CreateFrame("ScrollFrame", "ActionWheelsLogScroll", win, "UIPanelScrollFrameTemplate")
		win.scroll:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -56)
		win.scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -34, 52)
		win.edit = CreateFrame("EditBox", nil, win.scroll)
		win.edit:SetMultiLine(true)
		win.edit:SetAutoFocus(false)
		win.edit:SetFont("Fonts\\\\ARIALN.TTF", 11, "")
		win.edit:SetWidth(720)
		win.edit:SetMaxLetters(0)
		win.edit:SetScript("OnEscapePressed", function() win.edit:ClearFocus() end)
		win.scroll:SetScrollChild(win.edit)
		win.copy = UI.Button(win, "Select all", 110, 26, function()
			win.edit:SetFocus()
			win.edit:HighlightText()
		end, "primary")
		win.copy:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 16, 14)
		win.refresh = UI.Button(win, "Refresh", 90, 26, function() Fill() end)
		win.refresh:SetPoint("LEFT", win.copy, "RIGHT", 8, 0)
		win.toggle = UI.Button(win, "Record", 130, 26, function()
			ActionWheelsDB.logOn = not ActionWheelsDB.logOn
			Fill()
		end, "info")
		win.toggle:SetPoint("LEFT", win.refresh, "RIGHT", 8, 0)
		win.clear = UI.Button(win, "Clear", 90, 26, function() AW.LogClear(); Fill() end, "danger")
		win.clear:SetPoint("LEFT", win.toggle, "RIGHT", 8, 0)
		win.close = UI.Button(win, "Close", 90, 26, function() win:Hide() end)
		win.close:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -16, 14)
		win:Hide()
		tinsert(UISpecialFrames, "ActionWheelsLogWindow")
	end
	Fill()
	win:Show()
end
