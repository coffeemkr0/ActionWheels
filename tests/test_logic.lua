-- Run via tests/run_tests.py (Lua 5.1 through lupa). Run from the repo root.
dofile("tests/wow_stubs.lua")
for _, f in ipairs({ "Core", "Slots", "State", "Defaults", "Wheel", "Tracker", "Keys", "UI", "Log", "Share", "Minimap", "Config" }) do
	assert(loadfile(f .. ".lua"), f)()
end
local AW = ActionWheels
local fails, total = 0, 0
local function eq(a, b, name)
	total = total + 1
	if a ~= b then fails = fails + 1; print("FAIL " .. name .. ": expected " .. tostring(b) .. " got " .. tostring(a)) end
end
local function lastPrinted() return _PRINTED[#_PRINTED] end

-- slot construction and secure attributes
local s = AW.MakeSlot("spell", "Aimed Shot")
eq(AW.SlotAttributes(s).type, "spell", "spell type")
eq(AW.SlotAttributes(s).spell, "Aimed Shot", "spell name")
eq(AW.SlotAttributes(AW.MakeSlot("item", "Hearthstone")).item, "Hearthstone", "item name")
eq(AW.SlotAttributes(AW.MakeSlot("macro", "/cast X")).macrotext, "/cast X", "macro text")
local pet = AW.SlotAttributes(AW.MakeSlot("pet", "Attack"))
eq(pet.type, "macro", "pet is a macro")
eq(pet.macrotext, "/petattack", "pet attack line")
eq(AW.MakeSlot("pet", "dance"), nil, "bad pet command")
eq(AW.MakeSlot("spell", ""), nil, "empty spell name")
eq(AW.MakeSlot("potion", "x"), nil, "unknown type")
eq(next(AW.SlotAttributes(nil)), nil, "empty slot has no attributes")
eq(next(AW.SlotAttributes({ type = "pet", pet = "bogus" })), nil, "bogus pet has no attributes")
eq(AW.SlotIcon(s), "Interface\\Icons\\Spell_Aimed Shot", "spell icon lookup")
eq(AW.SlotIcon({ type = "spell", spell = "X", icon = "foo" }), "foo", "explicit icon wins")
eq(AW.SlotIcon(AW.MakeSlot("pet", "follow")), AW.PET_COMMANDS.follow[2], "pet icon")
eq(AW.SlotIcon(nil), nil, "empty slot has no icon")
eq(AW.DescribeSlot(AW.MakeSlot("pet", "stay")), "Pet: stay", "describe pet")
eq(AW.DescribeSlot(nil), "(empty)", "describe empty")

-- profile
AW.OnEvent(nil, "ADDON_LOADED", "SomethingElse")
eq(ActionWheelsDB, nil, "other addons do not init the DB")
AW.OnEvent(nil, "ADDON_LOADED", "ActionWheels")
eq(#AW.P().wheels.main.items, 8, "starter wheel has 8 slots")
AW.OnEvent(nil, "PLAYER_LOGIN")
eq(_G.ActionWheelsP1S1:GetAttribute("type"), "macro", "slice 1 is the pet attack macro")
eq(_G.ActionWheelsP1S1:GetAttribute("macrotext"), "/petattack\n/click ActionWheelsClose", "slice 1 macro text closes the wheel")
eq(_G.ActionWheelsP1S7:GetAttribute("macrotext"), "/use Hearthstone\n/click ActionWheelsClose", "slice 7 is Hearthstone")
eq(_G.ActionWheelsClose ~= nil, true, "close button exists"); eq(_G.ActionWheelsGo1 ~= nil, true, "page button exists")
eq(#_WRAPS, 0, "no click wrapping any more")

-- slash: set / clear / combat deferral
AW.Slash("set 1 spell Aimed Shot")
eq(AW.P().wheels.main.items[1].spell, "Aimed Shot", "slash set stored")
AW.Slash("set 99 spell X")
eq(lastPrinted(), "|cff33ff99ActionWheels:|r Slot must be a number from 1 to 8.", "slot range checked")
AW.Slash("set 2 pet nope")
eq(AW.P().wheels.main.items[2].pet, "follow", "bad pet command leaves the slot alone")
AW.Slash("clear 3")
eq(AW.P().wheels.main.items[3], nil, "slash clear")
AW.Slash("slots 40")
eq(AW.P().wheels.main.slots, 12, "slots clamped to max")
AW.Slash("slots 1")
eq(AW.P().wheels.main.slots, 4, "slots clamped to min")
AW.Slash("slots 8")
AW.Slash("mode hold")
eq(AW.P().settings.openMode, "hold", "mode hold")
AW.Slash("mode sideways")
eq(AW.P().settings.openMode, "hold", "bad mode ignored")
AW.Slash("scale 9")
eq(AW.P().settings.scale, 2, "scale clamped")

-- combat: nothing changes until combat ends
_COMBAT = true
AW.Slash("set 4 spell Multi-Shot")
eq(AW.P().wheels.main.items[4].spell, "Multi-Shot", "data updates in combat")
eq(AW.pendingApply, true, "layout deferred in combat")
eq(_G.ActionWheelsP1S4:GetAttribute("macrotext"), "/petpassive\n/click ActionWheelsClose", "attributes untouched in combat")
_COMBAT = false
AW.OnEvent(nil, "PLAYER_REGEN_ENABLED")
eq(AW.pendingApply, false, "layout applied when combat ends")
eq(_G.ActionWheelsP1S4:GetAttribute("macrotext"), "/cast Multi-Shot", "attribute applied after combat")
eq(_G.ActionWheelsP1S1:GetAttribute("macrotext"), "/cast Aimed Shot", "slice 1 changed to a spell, old macro replaced")
eq(_G.ActionWheelsToggle:GetAttribute("mode"), "hold", "toggle button got the open mode")
eq(ActionWheelsDB.profile.wheels.main.items[4].spell, "Multi-Shot", "deferred slot persisted")

-- wheels and sub-wheels
AW.Slash("reset")
AW.Slash("wheel new Extra")
eq(#AW.P().order, 2, "second wheel created")
eq(AW.P().current, "w2", "new wheel selected")
eq(_G.ActionWheelsPage2:GetAttribute("next"), "page1", "page 2 pages forward to page 1")
eq(_G.ActionWheelsPage1:GetAttribute("prev"), "page2", "page 1 pages back to page 2")
eq(_G.ActionWheelsRoot:GetAttribute("home"), "page2", "the selected wheel opens first")
AW.Slash("wheel select 1")
AW.Slash("set 8 wheel Extra")
eq(AW.P().wheels.main.items[8].wheel, "w2", "wheel slot resolves the name to an id")
eq(_G.ActionWheelsP1S8:GetAttribute("subwheel"), "page2", "slice links to page 2")
eq(_G.ActionWheelsP1S8:GetAttribute("macrotext"), "/click ActionWheelsGo2", "sub-wheel slice clicks the page button")
eq(_G.ActionWheelsRoot:GetAttribute("home"), "page1", "home follows the selection")
eq(_G.ActionWheelsRoot:GetAttribute("cur"), "page1", "current page reset to home")
AW.Slash("set 8 wheel Main")
eq(AW.P().wheels.main.items[8].wheel, "w2", "a wheel can't open itself (slot unchanged)")
AW.Slash("set 8 wheel Nowhere")
eq(AW.P().wheels.main.items[8].wheel, "w2", "unknown wheel rejected (slot unchanged)")
AW.Slash("set 8 wheel 2")
eq(AW.P().wheels.main.items[8].wheel, "w2", "wheel slot by number")
AW.Slash("wheel select Extra")
AW.Slash("wheel rename Spare")
eq(AW.P().wheels.w2.name, "Spare", "rename")
AW.Slash("wheel delete")
eq(#AW.P().order, 1, "wheel deleted")
eq(AW.P().wheels.main.items[8], nil, "links to the deleted wheel are cleared")
eq(AW.P().current, "main", "selection falls back to the first wheel")
AW.Slash("wheel delete")
eq(#AW.P().order, 1, "the last wheel can't be deleted")
for i = 1, 12 do AW.Slash("wheel new W" .. i) end
eq(#AW.P().order, AW.MAXWHEELS, "wheel count capped")

-- reset
AW.Slash("reset")
eq(AW.P().wheels.main.items[1].pet, "attack", "reset restores the starter wheel")
eq(AW.SecureAttributes({ type = "macro", macrotext = "/x" }).macrotext, "/x\n/click ActionWheelsClose", "macro slots get the close line")
eq(next(AW.SecureAttributes(nil)), nil, "empty slots have no secure attributes")

-- live state: classic-style API
GetSpellCooldown = function(n) return 100, 10, 1 end
GetSpellCharges = function(n) return nil end
IsUsableSpell = function(n) return true, false end
IsSpellInRange = function(n) return 0 end
local st = AW.SlotState({ type = "spell", spell = "Aimed Shot" })
eq(st.cdStart, 100, "cooldown start")
eq(st.cdDur, 10, "cooldown duration")
eq(st.usable, true, "usable")
eq(st.inRange, false, "out of range")
local r, g = AW.StateTint(st)
eq(r, 1, "out of range tints red"); eq(g, 0.3, "out of range tints red (green channel)")
GetSpellCooldown = function() return 100, 1.5, 1 end
eq(AW.SlotState({ type = "spell", spell = "X" }).cdStart, nil, "global cooldown is not shown")
IsUsableSpell = function() return false, true end
local _, _, bl = AW.StateTint(AW.SlotState({ type = "spell", spell = "X" }))
eq(bl, 1, "not enough mana tints blue")
IsUsableSpell = function() return false, false end
local _, _, _, desat = AW.StateTint(AW.SlotState({ type = "spell", spell = "X" }))
eq(desat, true, "unusable is greyed out")
GetSpellCooldown = function() return 100, 8, 1 end
GetSpellCharges = function() return 2, 3 end
local ch = AW.SlotState({ type = "spell", spell = "X" })
eq(ch.count, 2, "charges shown as a count")
eq(ch.cdStart, nil, "no cooldown swirl while a charge remains")
GetSpellCharges = function() return 0, 3 end
eq(AW.SlotState({ type = "spell", spell = "X" }).cdStart, 100, "swirl once charges run out")
-- items
GetItemInfoInstant = function() return 6948 end
GetItemCooldown = function(id) return 50, 30, 1 end
GetItemCount = function() return 0 end
IsUsableItem = function() return true, false end
local it = AW.SlotState({ type = "item", item = "Hearthstone" })
eq(it.cdDur, 30, "item cooldown"); eq(it.count, 0, "item count"); eq(it.usable, false, "no items left is unusable")
-- modern API shapes
C_Spell = {
	GetSpellCooldown = function() return { startTime = 7, duration = 20 } end,
	GetSpellCharges = function() return { currentCharges = 1, maxCharges = 2 } end,
	IsSpellUsable = function() return true, false end,
	IsSpellInRange = function() return true end,
}
local m = AW.SlotState({ type = "spell", spell = "X" })
eq(m.count, 1, "modern charges"); eq(m.cdStart, nil, "modern: charge left, no swirl"); eq(m.inRange, true, "modern range")
C_Spell = nil
eq(next(AW.SlotState({ type = "macro", macrotext = "/x" })), nil, "macros have no live state")

-- active buffs (e.g. the current Aspect)
UnitAura = function(_, i) return ({ "Aspect of the Hawk", "Mark of the Wild" })[i] end
eq(AW.SlotState({ type = "spell", spell = "Aspect of the Hawk" }).active, true, "active buff found (UnitAura)")
eq(AW.SlotState({ type = "spell", spell = "Aspect of the Monkey" }).active, false, "inactive buff")
UnitAura = nil
AuraUtil = { FindAuraByName = function(n) if n == "A" then return "A" end end }
eq(AW.SlotState({ type = "spell", spell = "A" }).active, true, "active buff found (AuraUtil)")
AuraUtil = nil
C_UnitAuras = { GetAuraDataBySpellName = function(_, n) if n == "B" then return {} end end }
eq(AW.SlotState({ type = "spell", spell = "B" }).active, true, "active buff found (C_UnitAuras)")
eq(AW.SlotState({ type = "spell", spell = "C" }).active, false, "inactive buff (C_UnitAuras)")
C_UnitAuras = nil

-- secret values (combat): never compare or branch on them
local SECRET = {}
local function mk() return setmetatable({}, SECRET) end
issecretvalue = function(v) return getmetatable(v) == SECRET end
C_Spell = {
	GetSpellCooldown = function() return { startTime = mk(), duration = mk(), isOnGCD = false } end,
	GetSpellCharges = function() return { currentCharges = mk(), maxCharges = mk() } end,
	IsSpellUsable = function() return mk(), mk() end,
	IsSpellInRange = function() return mk() end,
}
local sec = AW.SlotState({ type = "spell", spell = "X" })
eq(sec.cdSecret, true, "secret cooldown flagged")
eq(sec.count, nil, "secret charges ignored")
eq(sec.usable, nil, "secret usable ignored")
eq(sec.inRange, nil, "secret range ignored")
C_Spell.GetSpellCooldown = function() return { startTime = mk(), duration = mk(), isOnGCD = true } end
eq(AW.SlotState({ type = "spell", spell = "X" }).cdSecret, nil, "secret global cooldown hidden via isOnGCD")
C_Spell.GetSpellCooldown = function() return { startTime = mk(), duration = mk(), isOnGCD = false } end
-- the item path with secrets
GetItemCooldown = function() return mk(), mk() end
GetItemCount = function() return mk() end
IsUsableItem = function() return mk(), mk() end
IsItemInRange = function() return mk() end
local si = AW.SlotState({ type = "item", item = "Hearthstone" })
eq(si.cdSecret, true, "secret item cooldown flagged"); eq(si.count, nil, "secret item count ignored")
-- painting a secret cooldown must not error
AW.Slash("reset")
AW.Slash("set 1 spell Aimed Shot")
_G.ActionWheelsPage1:Show()
local okPaint = pcall(AW.RefreshStates)
eq(okPaint, true, "refresh survives secret values")
C_Spell, issecretvalue = nil, nil

-- buff memory in combat: the lookup goes blind, the cache keeps the last known state
AW.buffCache = {}
UnitAura = function(_, i) return ({ "Aspect of the Hawk" })[i] end
eq(AW.IsBuffActive("Aspect of the Hawk"), true, "buff seen out of combat")
_COMBAT = true
UnitAura = function() return nil end -- the game stops answering
eq(AW.IsBuffActive("Aspect of the Hawk"), true, "remembered in combat")
eq(AW.SlotState({ type = "spell", spell = "Aspect of the Hawk" }).active, true, "slot shows the remembered buff")
AW.buffCache["Aspect of the Monkey"] = false -- tracked: it is on a slot
GetSpellInfo = function(id) return ({ [1] = "Aspect of the Monkey" })[id] end
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1)
eq(AW.IsBuffActive("Aspect of the Monkey"), true, "a successful aspect cast turns it on")
eq(AW.IsBuffActive("Aspect of the Hawk"), false, "and the other aspect off")
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "target", "guid", 1) -- other units ignored
_COMBAT = false
eq(AW.IsBuffActive("Aspect of the Monkey"), false, "out of combat the real lookup wins")
UnitAura = nil
AW.OnEvent(nil, "UNIT_AURA", "player")
AW.OnEvent(nil, "UNIT_AURA", "party1")

-- the targeted player-aura lookup and instance-id tracking
AW.buffCache, AW.auraInstance, AW.spellIdCache = {}, {}, {}
local HAWK = 13165
local present = true
C_Spell = { GetSpellInfo = function(n) if n == "Aspect of the Hawk" then return { spellID = HAWK } end end }
C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if id == HAWK and present then return { auraInstanceID = 77 } end end }
eq(AW.IsBuffActive("Aspect of the Hawk"), true, "targeted lookup finds the buff")
eq(AW.auraInstance[77], "Aspect of the Hawk", "instance id remembered")
present = false
eq(AW.IsBuffActive("Aspect of the Hawk"), false, "targeted lookup says off out of combat")
present = true
AW.IsBuffActive("Aspect of the Hawk")
_COMBAT = true
present = false
C_Secrets = { ShouldSpellAuraBeSecret = function() return false end }
eq(AW.IsBuffActive("Aspect of the Hawk"), true, "an empty answer in combat never turns a buff off")
AW.buffCache["Aspect of the Hawk"] = true
AW.auraInstance[77] = "Aspect of the Hawk"
AW.OnEvent(nil, "UNIT_AURA", "player", { removedAuraInstanceIDs = { 77 } })
eq(AW.IsBuffActive("Aspect of the Hawk"), false, "removal tracked by auraInstanceID")
AW.OnEvent(nil, "UNIT_AURA", "player", { addedAuras = { { name = "Aspect of the Hawk", spellId = HAWK, auraInstanceID = 78 } } })
eq(AW.IsBuffActive("Aspect of the Hawk"), true, "readable addition tracked")
-- exclusivity and log
AW.RememberBuff("Aspect of the Monkey", true, nil, "test")
eq(AW.buffCache["Aspect of the Hawk"], false, "turning one Aspect on turns the others off")
AW.RememberBuff("Aspect of the Hawk", true, nil, "test")
eq(AW.buffCache["Aspect of the Monkey"], false, "and back")
eq(#AW.buffLog > 0, true, "changes are logged")
AW.NoteCast("Untracked Spell")
eq(AW.buffCache["Untracked Spell"], nil, "casts of spells we don't track are ignored")
eq(AW.auraInstance[78], "Aspect of the Hawk", "new instance id remembered")
issecretvalue = function(v) return getmetatable(v) == SECRET end
AW.OnEvent(nil, "UNIT_AURA", "player", { addedAuras = { { name = mk(), spellId = mk(), auraInstanceID = 79 } } })
eq(AW.OnAura({ addedAuras = { { name = mk(), spellId = mk() } }, removedAuraInstanceIDs = { 5 } }), true, "secret aura fields never raise errors")
issecretvalue = nil
_COMBAT = false
C_Spell, C_UnitAuras, C_Secrets = nil, nil, nil

-- cast confirmation with a hidden spell id (combat): the clicked slice decides
AW.buffCache, AW.pendingCast = { ["Aspect of the Hawk"] = true, ["Aspect of the Monkey"] = false }, nil
_COMBAT = true
issecretvalue = function(v) return getmetatable(v) == SECRET end
GetSpellInfo = function(id) if issecretvalue(id) then error("secret") end return "Other Spell" end
AW.NoteClick("Aspect of the Monkey")
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", mk())
eq(AW.buffCache["Aspect of the Monkey"], true, "hidden-id cast matched to the clicked spell")
eq(AW.buffCache["Aspect of the Hawk"], false, "the other aspect turned off")
eq(AW.pendingCast, nil, "click consumed")
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", mk())
eq(AW.buffCache["Aspect of the Hawk"], false, "a cast with no recent click changes nothing")
AW.NoteClick("Aspect of the Hawk")
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 99) -- readable, different spell: not ours
eq(AW.buffCache["Aspect of the Hawk"], false, "a readable cast of another spell does not confirm the click")
AW.pendingCast = nil
_COMBAT, issecretvalue = false, nil
GetSpellInfo = function(id) return "Aimed Shot" end
local rep = AW.BuffReport()
eq(type(rep[1]), "string", "buff report lists slots")

-- #showtooltip
GetSpellInfo = function(n) if n == "Aimed Shot" or n == "Hunter's Mark" then return n end end
local function mt(text) return AW.MacroTooltipSlot(text) end
eq(mt("#showtooltip Aimed Shot\n/cast Aimed Shot").spell, "Aimed Shot", "#showtooltip Spell")
eq(mt("/showtooltip Aimed Shot").spell, "Aimed Shot", "/showtooltip Spell")
eq(mt("#showtooltip\n/cast [@focus] Hunter's Mark").spell, "Hunter's Mark", "bare #showtooltip uses the first /cast")
eq(mt("#showtooltip [mod:shift] Hunter's Mark; Aimed Shot").spell, "Aimed Shot", "fallback picks the default clause")
eq(mt("#showtooltip Hearthstone").item, "Hearthstone", "a non-spell is an item")
eq(mt("#showtooltip !Aimed Shot (Rank 3)").spell, "Aimed Shot", "!, ranks stripped")
eq(mt("/cast Aimed Shot"), nil, "no directive: nothing")
eq(mt("#showtooltip\n/petattack"), nil, "bare directive with no cast")
eq(mt("#showtooltip 13"), nil, "slot numbers unsupported")
SecureCmdOptionParse = function(arg) if string.find(arg, "mod:shift") then return "Hunter's Mark" end return "Aimed Shot" end
eq(mt("#showtooltip [mod:shift] Hunter's Mark; Aimed Shot").spell, "Hunter's Mark", "game parser evaluates conditionals")
SecureCmdOptionParse = function() return nil end
eq(mt("#showtooltip [combat] Aimed Shot"), nil, "no option matches: nothing")
SecureCmdOptionParse = nil
GetSpellTexture = function(n) return "Interface\\Icons\\Spell_" .. n end
eq(AW.SlotIcon({ type = "macro", macrotext = "#showtooltip Aimed Shot\n/cast Aimed Shot", icon = 134400 }), "Interface\\Icons\\Spell_Aimed Shot", "macro icon follows #showtooltip")
eq(AW.SlotIcon({ type = "macro", macrotext = "/cast Aimed Shot", icon = 134400 }), 134400, "macro without it keeps its own icon")
GetSpellCooldown = function() return 100, 10, 1 end
AW.Slash("reset")
AW.P().wheels.main.items[1] = { type = "macro", macrotext = "#showtooltip Aimed Shot\n/cast Aimed Shot" }
AW.ApplyLayout()
_G.ActionWheelsPage1:Show()
eq(pcall(AW.RefreshStates), true, "refresh handles #showtooltip macro slots")
eq(_G.ActionWheelsP1S1.cdStart, 100, "the macro slice shows the cooldown of the spell it points at")

-- icons follow the live spell
AW.spellIdCache = {}
C_Spell = {
	GetSpellInfo = function(n) if n == "Base Spell" then return { spellID = 100 } end end,
	GetOverrideSpell = function(id) if id == 100 then return 200 end return id end,
	GetSpellTexture = function(id) return "tex" .. tostring(id) end,
}
eq(AW.SlotIcon({ type = "spell", spell = "Base Spell" }), "tex200", "override spell icon wins")
C_Spell.GetOverrideSpell = function(id) return id end
eq(AW.SlotIcon({ type = "spell", spell = "Base Spell" }), "texBase Spell", "no override: the spell's own icon")
C_Spell = nil
eq(AW.SlotIcon({ type = "spell", spell = "X", icon = "mine" }), "mine", "a chosen icon is kept")
-- the slice re-reads its icon on refresh
local cur = "iconA"
GetSpellTexture = function() return cur end
AW.Slash("reset")
AW.Slash("set 1 spell Changer")
_G.ActionWheelsPage1:Show()
AW.RefreshStates()
eq(_G.ActionWheelsP1S1.iconTex, "iconA", "slice shows the spell icon")
cur = "iconB"
AW.RefreshStates()
eq(_G.ActionWheelsP1S1.iconTex, "iconB", "slice follows the spell when its icon changes")

-- mirror the action bar's icon and checked state
AW.actionSlots, AW.spellIdCache = {}, {}
C_Spell = { GetSpellInfo = function(n) if n == "Aspect of the Hawk" then return { spellID = 13165 } end end }
C_ActionBar = {
	FindSpellActionButtons = function(id) if id == 13165 then return { 7 } end return {} end,
	GetActionTexture = function(slot) return slot == 7 and "barIcon" or nil end,
	IsCurrentAction = function(slot) return slot == 7 end,
}
local tex, chk = AW.ActionBarLook("Aspect of the Hawk")
eq(tex, "barIcon", "action bar icon mirrored"); eq(chk, true, "action bar checked state mirrored")
eq(AW.SlotIcon({ type = "spell", spell = "Aspect of the Hawk" }), "barIcon", "slot icon is the action bar's icon")
eq(AW.SlotState({ type = "spell", spell = "Aspect of the Hawk" }).active, true, "checked on the bar means active")
eq(AW.ActionBarLook("Not On A Bar"), nil, "spells not on a bar have no bar look")
-- classic-style scan
C_ActionBar = nil
GetActionInfo = function(i) if i == 12 then return "spell", 13165 end return nil end
GetActionTexture = function(slot) return slot == 12 and "scanIcon" or nil end
IsCurrentAction = function(slot) return false end
AW.actionSlots = {}
eq((AW.ActionBarLook("Aspect of the Hawk")), "scanIcon", "found by scanning the slots")
-- bars change: cache cleared by the event
AW.OnEvent(nil, "ACTIONBAR_SLOT_CHANGED")
eq(next(AW.actionSlots), nil, "slot cache cleared when the bars change")
-- secret values from the bar are ignored
issecretvalue = function(v) return getmetatable(v) == SECRET end
GetActionTexture = function() return mk() end
IsCurrentAction = function() return mk() end
AW.actionSlots = {}
local st2, ck2 = AW.ActionBarLook("Aspect of the Hawk")
eq(st2, nil, "secret bar icon ignored"); eq(ck2, nil, "secret checked state ignored")
issecretvalue, GetActionInfo, GetActionTexture, IsCurrentAction = nil, nil, nil, nil
C_Spell = nil
AW.actionSlots, AW.spellIdCache = {}, {}

-- /aw inspect
C_Spell = { GetSpellInfo = function(n) return { spellID = 1, iconID = 111, originalIconID = 222 } end, GetSpellTexture = function(id) return 333 end }
local insp = AW.InspectSpell("Aspect of the Hawk")
local joined = table.concat(insp, "\n")
eq(string.find(joined, "iconID, originalIconID: 111, 222", 1, true) ~= nil, true, "inspect shows iconID and originalIconID")
eq(string.find(joined, "GetSpellTexture(name): 333", 1, true) ~= nil, true, "inspect shows the texture lookups")
AW.Slash("inspect Aspect of the Hawk")
C_Spell = nil

-- learning the icon a spell shows while active
ActionWheelsDB.activeIcons = nil
AW.actionSlots, AW.spellIdCache, AW.buffCache = {}, {}, {}
local barTex, active = 136076, false
C_Spell = { GetSpellInfo = function(n) return { spellID = 14319 } end, GetSpellTexture = function() return 136076 end }
C_ActionBar = {
	FindSpellActionButtons = function() return { 70 } end,
	GetActionTexture = function() return barTex end,
	IsCurrentAction = function() return false end,
}
C_UnitAuras = { GetPlayerAuraBySpellID = function() if active then return { auraInstanceID = 5, icon = 136116 } end end }
local hawk = { type = "spell", spell = "Aspect of the Hawk" }
AW.SlotState(hawk)
eq(AW.ActiveIcon("Aspect of the Hawk"), 136116, "an Aspect has the built-in active icon before anything is learned")
eq(AW.ActiveIcon("Aimed Shot"), nil, "other spells have none")
eq(ActionWheelsDB.activeIcons, nil, "nothing learned while inactive")
active, barTex = true, 777
AW.SlotState(hawk)
eq(AW.ActiveIcon("Aspect of the Hawk"), 777, "active icon learned")
eq(ActionWheelsDB.activeIcons["Aspect of the Hawk"].bar, 777, "learned from the bar")
eq(AW.ActiveIcon("Aspect of the Monkey"), 777, "what one Aspect shows, all Aspects show")
eq(ActionWheelsDB.activeIcons["Aspect of the Hawk"].aura, 136116, "and from the buff")
ActionWheelsDB.activeIcons["Aspect of the Monkey"] = { bar = 555 }
eq(AW.ActiveIcon("Aspect of the Monkey"), 555, "an Aspect's own learned icon beats the shared one")
ActionWheelsDB.activeIcons["Aspect of the Monkey"] = nil
-- the wheel shows it, even for a spell on no bar and in combat
C_ActionBar, barTex = nil, 136076
AW.actionSlots = {}
GetActionInfo = nil
_COMBAT = true
C_UnitAuras = nil
AW.buffCache["Aspect of the Hawk"] = true
AW.Slash("reset")
AW.P().wheels.main.items[1] = { type = "spell", spell = "Aspect of the Hawk" }
AW.ApplyLayout()
_COMBAT = true
_G.ActionWheelsPage1:Show()
AW.RefreshStates()
eq(_G.ActionWheelsP1S1.iconTex, 777, "active spell shows the learned icon in combat with no bar")
AW.buffCache["Aspect of the Hawk"] = false
AW.RefreshStates()
eq(_G.ActionWheelsP1S1.iconTex, 136076, "back to the normal icon when it is not active")
_COMBAT = false
-- never learn the normal icon, never in combat
ActionWheelsDB.activeIcons = nil
barTex = 136076
C_ActionBar = { FindSpellActionButtons = function() return { 70 } end, GetActionTexture = function() return barTex end }
AW.actionSlots = {}
AW.buffCache["Aspect of the Hawk"] = true
AW.LearnActiveIcon("Aspect of the Hawk")
eq(ActionWheelsDB.activeIcons, nil, "the normal icon is not learned")
C_Spell, C_ActionBar, C_UnitAuras = nil, nil, nil
GetSpellTexture = function() return "x" end
AW.actionSlots, AW.spellIdCache = {}, {}

-- close behaviour after a click
eq(AW.SecureAttributes({ type = "spell", spell = "X" }, nil, "success").macrotext, "/cast X", "success mode: a spell slice has no close line")
eq(AW.SecureAttributes({ type = "spell", spell = "X" }, nil, "click").macrotext, "/cast X\n/click ActionWheelsClose", "click mode: closes right away")
eq(AW.SecureAttributes({ type = "spell", spell = "X" }, nil, "never").macrotext, "/cast X", "never mode: no close line")
eq(AW.SecureAttributes({ type = "item", item = "Y" }, nil, "success").macrotext, "/use Y\n/click ActionWheelsClose", "success mode: items still close on click")
eq(AW.SecureAttributes({ type = "pet", pet = "attack" }, nil, "success").macrotext, "/petattack\n/click ActionWheelsClose", "success mode: pet commands still close on click")
eq(AW.SecureAttributes({ type = "macro", macrotext = "/z" }, nil, "never").macrotext, "/z", "never mode: macros keep no close line")
eq(AW.SecureAttributes({ type = "spell", spell = "X" }, "2", "never").macrotext, "/click ActionWheelsGo2", "sub-wheel slices are unaffected")
AW.Slash("reset")
eq(AW.P().settings.closeMode, "success", "default close mode")
AW.Slash("close click")
eq(AW.P().settings.closeMode, "click", "/aw close click")
AW.Slash("close sideways")
eq(AW.P().settings.closeMode, "click", "bad close mode rejected")
AW.P().wheels.main.items[1] = { type = "spell", spell = "Aimed Shot" }
AW.ApplyLayout()
eq(_G.ActionWheelsP1S1:GetAttribute("macrotext"), "/cast Aimed Shot\n/click ActionWheelsClose", "layout follows the close mode")
AW.Slash("close success")
eq(_G.ActionWheelsP1S1:GetAttribute("macrotext"), "/cast Aimed Shot", "and changes with it")
ActionWheelsDB.profile.settings.closeMode = "bogus"
AW.InitDB()
eq(AW.P().settings.closeMode, "success", "a bad saved close mode is repaired")

-- click feedback and closing on a confirmed cast
local sl = _G.ActionWheelsP1S1
sl.flash = sl.flash or {}
GetSpellInfo = function(id) return "Aimed Shot" end
_COMBAT = false
AW.closeWatch = { name = "Aimed Shot", t = 1000, slice = sl }
_G.ActionWheelsRoot:Show()
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 19434)
eq(AW.closeWatch, nil, "a matching cast clears the watch")
eq(_G.ActionWheelsRoot:IsShown(), false, "the wheel closes when the cast is confirmed out of combat")
eq(AW.flashing[sl], true, "the slice flashes on success")
AW.closeWatch = { name = "Multi-Shot", t = 1000, slice = sl }
_G.ActionWheelsRoot:Show()
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 19434) -- Aimed Shot, not ours
eq(_G.ActionWheelsRoot:IsShown(), true, "another spell's cast does not close the wheel")
_COMBAT = true
AW.closeWatch = { name = "Aimed Shot", t = 1000, slice = sl }
AW.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "g", 19434)
eq(_G.ActionWheelsRoot:IsShown(), true, "in combat the wheel stays open (it can't be hidden from Lua)")
eq(AW.closeWatch, nil, "but the confirmation is still noticed")
_COMBAT = false
_G.ActionWheelsRoot:Hide()
AW.flashing = {}
AW.FlashSlice(sl, 1, 1, 1)
eq(AW.flashing[sl], true, "flash starts")
AW.AnimateFlashes()
eq(AW.flashing[sl], true, "flash still running right away")

-- a failing cooldown / count display must not leave a stale highlight
AW.Slash("reset")
AW.P().wheels.main.items[1] = { type = "spell", spell = "Aspect of the Hawk" }
AW.P().wheels.main.items[2] = { type = "spell", spell = "Aspect of the Monkey" }
AW.ApplyLayout()
AW.buffCache = { ["Aspect of the Hawk"] = false, ["Aspect of the Monkey"] = true }
local s1, s2 = _G.ActionWheelsP1S1, _G.ActionWheelsP1S2
s1.cd.SetCooldown = function() error("secret value refused") end
s2.cd.SetCooldown = function() error("secret value refused") end
s1.count.SetText = function() error("secret value refused") end
local origRing = s1.ring.SetVertexColor
s1.glow:Show(); s1.ring.SetVertexColor = function(_, r, g) s1.ringR = r end
_COMBAT = true
GetSpellCooldown = function() return 100, 10, 1 end
GetSpellCharges = nil
_G.ActionWheelsPage1:Show()
AW.RefreshStates()
eq(s1.glow:IsShown(), false, "the Hawk slice loses its highlight even if its cooldown display fails")
eq(s2.glow:IsShown(), true, "the active slice gets its highlight even if its cooldown display fails")
eq(s1.ringR, 0.4, "the ring is reset on the inactive slice")
AW.debug = true
AW.RefreshStates()
AW.debug = false
_COMBAT = false
s1.cd.SetCooldown, s2.cd.SetCooldown, s1.count.SetText = nil, nil, nil
s1.ring.SetVertexColor = origRing

-- auto key behaviour: hold in combat, toggle out of combat
eq(_STATEDRV.combatmode, "[combat] hold; toggle", "combat state driver registered")
eq(_G.ActionWheelsRoot:GetAttribute("combatmode"), "toggle", "starts in toggle")
eq(type(_G.ActionWheelsRoot:GetAttribute("_onstate-combatmode")), "string", "state handler installed")
AW.Slash("mode auto")
eq(AW.P().settings.openMode, "auto", "auto mode accepted")
eq(_G.ActionWheelsToggle:GetAttribute("mode"), "auto", "toggle button gets auto")
eq(string.find(_G.ActionWheelsToggle:GetAttribute("_onclick"), 'combatmode', 1, true) ~= nil, true, "click snippet reads the combat state")
AW.Slash("mode sideways")
eq(AW.P().settings.openMode, "auto", "bad mode rejected")
ActionWheelsDB.profile.settings.openMode = "bogus"
AW.InitDB()
eq(AW.P().settings.openMode, "toggle", "a bad saved mode is repaired")
AW.Slash("mode toggle")

-- mouse openers
eq(_G.ActionWheelsOpen ~= nil, true, "macro opener exists")
eq(_G.ActionWheelsOpen2:GetAttribute("target"), "page2", "numbered opener targets that wheel")
eq(_G.ActionWheelsOpen:GetAttribute("target"), nil, "plain opener opens the first wheel")
eq(_G.ActionWheelsLauncher ~= nil, true, "launcher exists")
eq(type(_G.ActionWheelsOpen:GetAttribute("_onclick")), "string", "opener has a click handler")
eq(_G.ActionWheelsOpen:GetAttribute("at"), "center", "action bar macros open at the screen centre by default")
eq(_G.ActionWheelsOpen2:GetAttribute("at"), "center", "including the numbered ones")
eq(_G.ActionWheelsLauncher:GetAttribute("at"), "cursor", "the on-screen button follows the open position setting")
AW.Slash("at center")
eq(_G.ActionWheelsLauncher:GetAttribute("at"), "center", "launcher follows 'opens at'")
eq(_G.ActionWheelsOpen:GetAttribute("at"), "center", "action bar macros stay central")
AW.Slash("at cursor")
AW.Slash("barat cursor")
eq(_G.ActionWheelsOpen:GetAttribute("at"), "cursor", "/aw barat cursor")
eq(_G.ActionWheelsLauncher1:GetAttribute("at"), "cursor", "launchers unaffected by barat")
AW.Slash("barat sideways")
eq(AW.P().settings.barOpenAt, "cursor", "bad value rejected")
AW.Slash("barat center")
ActionWheelsDB.profile.settings.barOpenAt = "bogus"
AW.InitDB()
eq(AW.P().settings.barOpenAt, "center", "bad saved value repaired")
AW.Slash("launcher")
eq(ActionWheelsDB.launcher.hide, false, "/aw launcher shows the button")
eq(_G.ActionWheelsLauncher:IsShown(), true, "the launcher is visible")
AW.Slash("launcher lock")
eq(ActionWheelsDB.launcher.locked, true, "lock")
AW.Slash("launcher unlock")
eq(ActionWheelsDB.launcher.locked, false, "unlock")
ActionWheelsDB.launcher.x, ActionWheelsDB.launcher.y = 300, 200
AW.Slash("launcher reset")
eq(ActionWheelsDB.launcher.x, nil, "reset forgets the position")
AW.Slash("launcher")
eq(_G.ActionWheelsLauncher:IsShown(), false, "toggled off again")
_COMBAT = true
AW.Slash("launcher")
eq(AW.pendingApply, true, "in combat the launcher change waits")
_COMBAT = false
AW.OnEvent(nil, "PLAYER_REGEN_ENABLED")
eq(_G.ActionWheelsLauncher:IsShown(), true, "and applies after combat")
AW.Slash("launcher")

-- last wheel, per-wheel buttons, action bar macros
AW.Slash("reset")
eq(_G.ActionWheelsLauncher:GetAttribute("target"), "last", "the on-screen button opens the last wheel used")
eq(_G.ActionWheelsOpenLast:GetAttribute("target"), "last", "last-wheel macro opener exists")
eq(string.find(_G.ActionWheelsOpen:GetAttribute("_onclick"), 'target == "last"', 1, true) ~= nil, true, "opener snippet understands 'last'")
eq(string.find(_G.ActionWheelsRoot:GetAttribute("gopage"), 'SetAttribute("last"', 1, true) ~= nil, true, "switching pages records the last wheel")
eq(_G.ActionWheelsLauncher2:GetAttribute("target"), "page2", "per-wheel button targets its wheel")
AW.Slash("wheel new Second")
AW.Slash("wheel select 1")
AW.Slash("launcher wheel")
eq(AW.P().wheels.main.launcher.show, true, "wheel 1 gets its own button")
eq(_G.ActionWheelsLauncher1:IsShown(), true, "its button is visible")
eq(_G.ActionWheelsLauncher2:IsShown(), false, "wheel 2 has none yet")
AW.Slash("wheel select 2")
AW.Slash("launcher wheel")
eq(_G.ActionWheelsLauncher2:IsShown(), true, "wheel 2's button appears")
-- positions are per wheel
local d1 = AW.LauncherData(_G.ActionWheelsLauncher1, true)
d1.x, d1.y = 111, 222
local d2 = AW.LauncherData(_G.ActionWheelsLauncher2, true)
eq(d2.x, nil, "each wheel keeps its own position")
AW.PlaceLaunchers()
AW.Slash("launcher reset")
eq(AW.P().wheels.main.launcher.x, nil, "reset clears every button's position")
eq(AW.P().wheels.main.launcher.show, true, "but keeps them visible")
-- deleting a wheel removes its button
AW.Slash("wheel delete")
eq(_G.ActionWheelsLauncher2:IsShown(), false, "a deleted wheel's button goes away")
-- exports never carry buttons
local ex = AW.PreviewImport(AW.ExportWheels({ "main" }))
eq(ex.wheels[1].launcher, nil, "launcher buttons are not exported")
-- macros
eq(select(2, AW.OpenMacroFor("last")), "/click ActionWheelsOpenLast", "macro for the last wheel")
eq(select(2, AW.OpenMacroFor("first")), "/click ActionWheelsOpen", "macro for the first wheel")
eq(select(2, AW.OpenMacroFor("main")), "/click ActionWheelsOpen1", "macro for a specific wheel")
eq(AW.OpenMacroFor("nope"), nil, "no macro for an unknown wheel")
local made, picked, edited = {}, nil, nil
GetMacroIndexByName = function(n) return made[n] or 0 end
CreateMacro = function(n, icon, body, isLocal) made[n] = 5; made.body = body; return 5 end
EditMacro = function(i, n, icon, body) edited = body end
PickupMacro = function(i) picked = i end
eq(AW.MakeActionBarMacro("last"), true, "macro created")
eq(made.body, "/click ActionWheelsOpenLast", "with the right body")
eq(picked, 5, "and put on the cursor")
picked = nil
eq(AW.MakeActionBarMacro("last"), true, "second time updates the existing macro")
eq(edited, "/click ActionWheelsOpenLast", "edited, not duplicated")
_COMBAT = true
eq(AW.MakeActionBarMacro("last"), false, "no macro making in combat")
_COMBAT = false
CreateMacro = function() return nil end
eq(AW.MakeActionBarMacro("first"), false, "a full macro list is reported, not an error")
GetMacroIndexByName, CreateMacro, EditMacro, PickupMacro = nil, nil, nil, nil
eq(AW.MakeActionBarMacro("first"), false, "no macro API: the line is printed instead")
AW.Slash("macro first")

-- key opens last wheel, mouse wheel paging
AW.Slash("reset")
eq(AW.P().settings.openFirst, "last", "default: the key opens the last wheel used")
eq(_G.ActionWheelsToggle:GetAttribute("first"), "last", "toggle button knows")
AW.Slash("opens selected")
eq(_G.ActionWheelsToggle:GetAttribute("first"), "selected", "the old behaviour is a setting")
AW.Slash("opens last")
eq(AW.P().settings.openFirst, "last", "/aw opens last")
eq(_G.ActionWheelsToggle:GetAttribute("first"), "last", "toggle button follows the setting")
eq(string.find(_G.ActionWheelsToggle:GetAttribute("_onclick"), 'defhome', 1, true) ~= nil, true, "auto conditions still win over 'last'")
AW.Slash("opens sideways")
eq(AW.P().settings.openFirst, "last", "bad value rejected")
ActionWheelsDB.profile.settings.openFirst = "bogus"
AW.InitDB()
eq(AW.P().settings.openFirst, "last", "bad saved value repaired")
eq(_G.ActionWheelsRoot:GetAttribute("defhome"), "page1", "the default first wheel is recorded")
eq(_G.ActionWheelsRoot:GetAttribute("wheelscroll"), 1, "mouse wheel paging on by default")
eq(_G.ActionWheelsRoot:GetAttribute("wheelrev"), 0, "not reversed by default")
eq(type(_G.ActionWheelsCatcher:GetAttribute("_onmousewheel")), "string", "catcher handles the mouse wheel")
AW.Slash("scroll off")
eq(_G.ActionWheelsRoot:GetAttribute("wheelscroll"), 0, "mouse wheel paging off")
AW.Slash("scroll on")
AW.Slash("scroll reverse")
eq(_G.ActionWheelsRoot:GetAttribute("wheelrev"), 1, "reversed")
AW.Slash("scroll reverse")
eq(_G.ActionWheelsRoot:GetAttribute("wheelrev"), 0, "back to normal")

-- ===== ReactWheel-inspired additions =====
AW.Slash("reset")
-- colours
eq(AW.SlotColor({ color = "green" }), 0.3, "slot colour lookup")
eq(AW.SlotColor({ color = "mauve" }), nil, "unknown colour ignored")
eq(AW.SlotColor(nil), nil, "no slot, no colour")
local cimp = AW.PreviewImport(AW.Serialize({ v = 1, wheels = { { name = "C", slots = 4, items = { { type = "pet", pet = "attack", color = "red" }, { type = "pet", pet = "follow", color = "evil" } } } } }))
eq(cimp.wheels[1].items[1].color, "red", "a known colour is imported")
eq(cimp.wheels[1].items[2].color, nil, "an unknown colour is dropped")
AW.P().wheels.main.items[1].color = "gold"
AW.ApplyLayout()
eq(_G.ActionWheelsP1S1.baseRing[1], 1, "slice border follows the slot colour (r)")
eq(_G.ActionWheelsP1S1.baseRing[3], 0.1, "slice border follows the slot colour (b)")
eq(_G.ActionWheelsP1S2.baseRing[1], 0.4, "uncoloured slots keep the default border")
-- reorder / copy wheels
AW.Slash("wheel new Two")
AW.Slash("wheel new Three")
local p = AW.P()
eq(p.order[3], "w3", "order before move")
AW.Slash("wheel move up")
eq(p.order[2], "w3", "wheel moved up")
eq(p.order[3], "w2", "its neighbour moved down")
AW.Slash("wheel move up")
AW.Slash("wheel move up")
eq(p.order[1], "w3", "moved to the top")
AW.Slash("wheel move up")
eq(p.order[1], "w3", "can't move past the top")
eq(_G.ActionWheelsPage1:GetAttribute("next"), "page2", "paging follows the new order")
AW.Slash("wheel select main")
AW.Slash("wheel copy")
eq(#p.order, 4, "wheel copied")
eq(p.wheels[p.current].name, "Main copy", "copy is named and selected")
eq(p.wheels[p.current].items[1].pet, "attack", "copy has the slots")
eq(p.wheels[p.current].items[1] ~= p.wheels.main.items[1], true, "and they are independent tables")
for _ = 1, 8 do AW.Slash("wheel copy") end
eq(#p.order, AW.MAXWHEELS, "copies stop at the wheel limit")
AW.Slash("reset")
p = AW.P()
-- swap slots
AW.P().wheels.main.items[1] = { type = "spell", spell = "A" }
AW.P().wheels.main.items[2] = { type = "spell", spell = "B" }
AW.Slash("swap 1 2")
eq(AW.P().wheels.main.items[1].spell, "B", "slots swapped"); eq(AW.P().wheels.main.items[2].spell, "A", "both ways")
AW.Slash("swap 1 1")
eq(AW.P().wheels.main.items[1].spell, "B", "swapping a slot with itself does nothing")
AW.Slash("swap 1 99")
eq(AW.P().wheels.main.items[1].spell, "B", "out-of-range swap rejected")
-- swap mode from the wheel menu
AW.P().wheels.main.items[3] = nil
AW.ApplyLayout()
local s1, s2 = _G.ActionWheelsP1S1, _G.ActionWheelsP1S2
s1.page.wheelId = "main"
AW.BeginSwap(s1)
eq(AW.swap ~= nil, true, "swap mode on")
eq(s2:GetAttribute("macrotext"), nil, "slices are inert in swap mode")
AW.FinishSwap(s2)
eq(AW.swap, nil, "swap mode off")
eq(AW.P().wheels.main.items[1].spell, "A", "swapped through the wheel")
eq(s1:GetAttribute("macrotext") ~= nil, true, "slices work again afterwards")
AW.BeginSwap(s1); AW.CancelSwap()
eq(AW.swap, nil, "cancel leaves everything as it was")
-- menu builds, and refuses in combat
AW.ShowSlotMenu(s1)
_COMBAT = true
AW.ShowSlotMenu(s1)
_COMBAT = false
AW.HideSlotMenu()
-- edit-slot from the wheel opens the editor on that slot
AW.HideConfig()
AW.EditSlot("main", 2)
eq(AW.ConfigShown(), true, "Edit slot opens the editor")
AW.HideConfig()
-- open from a command
local clicked
AW.Slash("wheel new Extra")
_G.ActionWheelsOpen2.Click = function(self, b, d) clicked = "2" end
_G.ActionWheelsOpenLast.Click = function(self, b, d) clicked = "last" end
_G.ActionWheelsOpen.Click = function(self, b, d) clicked = "first" end
AW.Slash("open 2"); eq(clicked, "2", "/aw open <number>")
AW.Slash("open Extra"); eq(clicked, "2", "/aw open <name>")
AW.Slash("open last"); eq(clicked, "last", "/aw open last")
AW.Slash("open"); eq(clicked, "first", "/aw open")
clicked = nil
_COMBAT = true
AW.Slash("open 2"); eq(clicked, nil, "no opening by command in combat")
_COMBAT = false
AW.Slash("open nowhere"); eq(clicked, nil, "unknown wheel")
-- sounds
local played = 0
PlaySound = function() played = played + 1 end
AW.Sound("hover"); eq(played, 0, "sounds are off by default")
AW.Slash("sounds")
AW.Sound("hover"); AW.Sound("use")
eq(played, 2, "sounds play when on")
AW.Slash("sounds"); PlaySound = nil
-- sizes
ActionWheelsDB.profile.settings.fontScale, ActionWheelsDB.profile.settings.hubScale = 9, 0
AW.InitDB()
eq(AW.P().settings.fontScale, 2.5, "text size clamped"); eq(AW.P().settings.hubScale, 0.8, "centre size clamped")
AW.P().settings.hubScale, AW.P().settings.fontScale = 2, 1.5
eq(pcall(AW.ApplyLayout), true, "layout copes with larger text and centre sizes")
AW.Slash("reset")

-- secret cooldowns use the game's duration object
AW.spellIdCache = {}
local SECRET2 = {}
local function mk2() return setmetatable({}, SECRET2) end
issecretvalue = function(v) return getmetatable(v) == SECRET2 end
local durObj = { "duration object" }
C_Spell = {
	GetSpellInfo = function() return { spellID = 77 } end,
	GetSpellCooldown = function() return { startTime = mk2(), duration = mk2(), isOnGCD = false } end,
	GetSpellCooldownDuration = function(id) if id == 77 then return durObj end end,
}
local sd = AW.SlotState({ type = "spell", spell = "Aimed Shot" })
eq(sd.cdSecret, true, "secret cooldown"); eq(sd.cdObject, durObj, "duration object fetched for it")
local usedObj
AW.Slash("reset")
AW.P().wheels.main.items[1] = { type = "spell", spell = "Aimed Shot" }
AW.ApplyLayout()
local sl1 = _G.ActionWheelsP1S1
sl1.cd.SetCooldownFromDurationObject = function(_, o, clear) usedObj = o; sl1.clearArg = clear end
_COMBAT = true
_G.ActionWheelsPage1:Show()
AW.RefreshStates()
eq(usedObj, durObj, "the swirl is driven from the duration object in combat")
eq(sl1.clearArg, true, "and clears when the cooldown is over")
_COMBAT = false
sl1.cd.SetCooldownFromDurationObject = nil
C_Spell, issecretvalue = nil, nil
AW.spellIdCache = {}

-- ===== cooldown strip =====
local savedCooldownStub = GetSpellCooldown
AW.Slash("reset")
local tr = ActionWheelsDB.tracker
eq(tr.auto, true, "automatic tracking on by default"); eq(tr.threshold, 30, "30 s counts as long"); eq(tr.locked, true, "locked by default")
AW.spellIdCache = {}
C_Spell = { GetSpellInfo = function(n) return { spellID = ({ ["Trueshot"] = 1, ["Aimed Shot"] = 2, ["Kill Command"] = 3 })[n] } end }
GetSpellBaseCooldown = function(id) return ({ [1] = 180000, [2] = 10000, [3] = 45000 })[id] or 0, 1500 end
AW.P().wheels.main.items[1] = { type = "spell", spell = "Trueshot" }
AW.P().wheels.main.items[2] = { type = "spell", spell = "Aimed Shot" }
AW.P().wheels.main.items[3] = { type = "spell", spell = "Kill Command", track = true }
AW.P().wheels.main.items[4] = { type = "macro", macrotext = "#showtooltip Trueshot\n/cast Trueshot" }
local list = AW.TrackerCollect()
local names = {}
for _, e in ipairs(list) do names[e.name] = e end
eq(names["Trueshot"] ~= nil, true, "a long-cooldown spell is picked up automatically")
eq(names["Aimed Shot"], nil, "a short one is not")
eq(names["Kill Command"].manual, true, "a ticked spell is always tracked")
eq(#list, 2, "a macro pointing at an already tracked spell adds no duplicate")
tr.auto = false
list = AW.TrackerCollect()
eq(#list, 1, "with automatic off only ticked spells remain"); eq(list[1].name, "Kill Command", "the ticked one")
tr.auto = true; tr.threshold = 60
list = AW.TrackerCollect()
eq(#list, 2, "threshold 60: Trueshot (180) and the ticked Kill Command"); tr.threshold = 200
list = AW.TrackerCollect()
eq(#list, 1, "threshold 200: only the ticked one"); tr.threshold = 30
-- learned cooldown lengths when the game gives no base cooldown
GetSpellBaseCooldown = nil
tr.learned = { Trueshot = 180 }
eq(AW.TrackerBaseCooldown("Trueshot"), 180, "learned length used when the game does not say")
eq(AW.TrackerBaseCooldown("Unknown"), 0, "unknown spells have none")
tr.learned = {}
-- visibility and ready transitions
local manual = { name = "M", manual = true }
local auto = { name = "A", manual = false }
eq(AW.TrackerVisible(manual, false, 100), true, "manual entries are always visible")
eq(AW.TrackerVisible(auto, false, 100), false, "automatic ones hide while ready")
eq(AW.TrackerVisible(auto, true, 100), true, "and show while cooling down")
eq(AW.TrackerVisible(auto, false, 103), true, "and stay visible for a few seconds once ready")
eq(AW.TrackerVisible(auto, false, 120), false, "then disappear")
eq(AW.TrackerTransition(auto, true, 100), false, "starting a cooldown is not 'ready'")
eq(AW.TrackerTransition(auto, true, 150), false, "still running")
eq(AW.TrackerTransition(auto, false, 200), true, "finishing is 'ready' exactly once")
eq(AW.TrackerTransition(auto, false, 201), false, "and not again")
-- a blip shorter than 2 seconds (the global cooldown, a flicker) is never announced
local blip = { name = "B", manual = true }
AW.TrackerTransition(blip, true, 300)
eq(AW.TrackerTransition(blip, false, 301.5), false, "a 1.5 second 'cooldown' is not announced as ready")
local real = { name = "R", manual = true }
AW.TrackerTransition(real, true, 300)
eq(AW.TrackerTransition(real, false, 302), true, "a 2 second cooldown is")
-- the strip builds and updates; flashes on ready
GetSpellBaseCooldown = function(id) return ({ [1] = 180000, [2] = 10000, [3] = 45000 })[id] or 0, 1500 end
AW.TrackerRefresh()
local running = true
GetSpellCooldown = function() if running then return 100, 180, 1 end return 0, 0, 0 end
AW.spellIdCache = {}
AW.TrackerRefresh()
AW.TrackerUpdate()
eq(_G.ActionWheelsTrackerIcon1 ~= nil, true, "icons are created on demand")
eq(_G.ActionWheelsTrackerIcon1:IsShown(), true, "a cooling spell is shown")
eq(tr.learned["Trueshot"], 180, "a long cooldown seen out of combat is remembered")
running = false
AW.TrackerUpdate()
eq(_G.ActionWheelsTrackerIcon1.flashT ~= nil, true, "the icon flashes when the spell is ready")
tr.flash = false
-- settings sanitising and slash
tr.threshold, tr.size, tr.dir = 9999, 1, "sideways"
AW.InitDB()
eq(tr.threshold, 600, "threshold clamped"); eq(tr.size, 20, "size clamped"); eq(tr.dir, "right", "bad direction repaired")
AW.Slash("tracker")
eq(ActionWheelsDB.tracker.hide, true, "/aw tracker hides")
AW.Slash("tracker")
AW.Slash("tracker unlock")
eq(ActionWheelsDB.tracker.locked, false, "unlock")
AW.Slash("tracker lock")
eq(ActionWheelsDB.tracker.locked, true, "lock")
ActionWheelsDB.tracker.x, ActionWheelsDB.tracker.y = 50, 60
AW.Slash("tracker reset")
eq(ActionWheelsDB.tracker.x, nil, "reset forgets the position")
-- import keeps the strip tick on spells only
local timp = AW.PreviewImport(AW.Serialize({ v = 1, wheels = { { name = "T", slots = 4, items = { { type = "spell", spell = "X", track = true }, { type = "pet", pet = "attack", track = true } } } } }))
eq(timp.wheels[1].items[1].track, true, "the strip tick survives an import for spells")
eq(timp.wheels[1].items[2].track, nil, "but not for other slot types")
GetSpellBaseCooldown, GetSpellCooldown, C_Spell = nil, savedCooldownStub, nil
AW.spellIdCache = {}
AW.Slash("reset")

-- tooltips
AW.Slash("reset")
AW.spellIdCache = {}
local tipLog = {}
local realTip = GameTooltip
GameTooltip = setmetatable({}, { __index = function(_, k) return function() end end })
GameTooltip.SetOwner = function(self, owner, anchor) tipLog[#tipLog + 1] = "owner" end
GameTooltip.ClearLines = function() tipLog[#tipLog + 1] = "clear" end
GameTooltip.AddLine = function(self, text) tipLog[#tipLog + 1] = "line:" .. tostring(text) end
GameTooltip.Show = function() tipLog[#tipLog + 1] = "show" end
GameTooltip.Hide = function() tipLog[#tipLog + 1] = "hide" end
local setSpell, setItem, lines = nil, nil, 0
GameTooltip.SetSpellByID = function(self, id) setSpell = id; lines = 3 end
GameTooltip.SetItemByID = function(self, id) setItem = id; lines = 3 end
GameTooltip.NumLines = function() return lines end
C_Spell = { GetSpellInfo = function(n) return { spellID = 4242 } end }
GetItemInfoInstant = function() return 6948 end
AW.P().wheels.main.items[1] = { type = "spell", spell = "Aimed Shot" }
AW.P().wheels.main.items[2] = { type = "item", item = "Hearthstone" }
AW.P().wheels.main.items[3] = { type = "macro", macrotext = "#showtooltip Aimed Shot\n/cast Aimed Shot" }
AW.P().wheels.main.items[4] = { type = "macro", macrotext = "/dismount\n/leavevehicle", label = "Dismount" }
AW.P().wheels.main.items[5] = { type = "pet", pet = "attack" }
AW.ApplyLayout()
GetSpellInfo = function(n) return n end
local function hover(i) tipLog = {}; setSpell, setItem, lines = nil, nil, 0; AW.ShowSlotTooltip(_G["ActionWheelsP1S" .. i]) end
hover(1); eq(setSpell, 4242, "a spell slice shows the game's spell tooltip")
hover(2); eq(setItem, 6948, "an item slice shows the game's item tooltip")
setSpell = nil; hover(3); eq(setSpell, 4242, "a #showtooltip macro shows the tooltip of its spell")
hover(4)
eq(table.concat(tipLog, "|"), "owner|clear|line:Dismount|line:/dismount|line:/leavevehicle|show", "a macro lists its lines")
hover(5)
eq(table.concat(tipLog, "|"), "owner|clear|line:Pet: attack|line:Pet command|show", "a pet command is described")
AW.P().wheels.main.items[6] = { type = "wheel", wheel = "w9" } -- dangling link: no crash
AW.ApplyLayout()
hover(6)
AW.P().wheels.main.items[8] = nil
AW.ApplyLayout()
hover(8) -- an empty slot: no tooltip
eq(#tipLog, 0, "empty slots show nothing")
GameTooltip.SetSpellByID = function() error("refused") end
hover(1)
eq(tipLog[#tipLog], "show", "a refused spell tooltip falls back to a description")
AW.Slash("tooltips")
eq(AW.P().settings.tooltips, false, "/aw tooltips turns them off")
hover(1)
eq(#tipLog, 0, "no tooltip when off")
AW.Slash("tooltips")
GameTooltip, C_Spell, GetSpellInfo, GetItemInfoInstant = realTip, nil, nil, nil
AW.spellIdCache = {}
AW.Slash("reset")

-- dragging the cooldown strip
local shiftDown = false
IsShiftKeyDown = function() return shiftDown end
local moved, stopped = 0, 0
local trf = _G.ActionWheelsTracker
trf.StartMoving = function() moved = moved + 1 end
trf.StopMovingOrSizing = function() stopped = stopped + 1 end
trf.GetLeft = function() return 120 end
trf.GetTop = function() return 340 end
ActionWheelsDB.tracker.locked = true
eq(AW.TrackerDragStart(), false, "a locked strip does not move on a plain drag")
shiftDown = true
eq(AW.TrackerDragStart(), true, "Shift + drag moves it even when locked")
eq(moved, 1, "StartMoving was called")
AW.TrackerDragStop()
eq(ActionWheelsDB.tracker.x, 120, "the position is saved (x)"); eq(ActionWheelsDB.tracker.y, 340, "the position is saved (y)")
shiftDown = false
ActionWheelsDB.tracker.locked = false
eq(AW.TrackerDragStart(), true, "a plain drag works while unlocked")
AW.TrackerDragStop()
eq(stopped, 2, "StopMovingOrSizing after each drag")
AW.TrackerDragStop()
eq(stopped, 2, "a stop without a start does nothing")
ActionWheelsDB.tracker.locked = true
ActionWheelsDB.tracker.x, ActionWheelsDB.tracker.y = nil, nil
IsShiftKeyDown = nil
trf.StartMoving, trf.StopMovingOrSizing, trf.GetLeft, trf.GetTop = nil, nil, nil, nil

-- last wheel survives sessions; mouse wheel does not wrap
AW.Slash("reset")
AW.Slash("wheel new Two")
AW.Slash("wheel new Three")
AW.Slash("wheel select 1")
eq(_G.ActionWheelsPage1:GetAttribute("idx"), 1, "pages know their position"); eq(_G.ActionWheelsPage3:GetAttribute("idx"), 3, "page 3 is third")
eq(_G.ActionWheelsRoot:GetAttribute("count"), 3, "the wheel count is recorded for the mouse wheel")
local snippet = _G.ActionWheelsCatcher:GetAttribute("_onmousewheel")
eq(string.find(snippet, "nidx < 1 or nidx > r:GetAttribute(\"count\")", 1, true) ~= nil, true, "mouse wheel stops at the ends")
eq(string.find(snippet, '"next"', 1, true), nil, "and does not use the wrapping next/prev links")
_G.ActionWheelsRoot:SetAttribute("last", "page3")
_G.ActionWheelsRoot._OnHide()
eq(AW.P().lastWheel, "w3", "closing saves the wheel that was showing")
AW.ApplyLayout()
eq(_G.ActionWheelsRoot:GetAttribute("last"), "page3", "and it is restored after a layout refresh / reload")
AW.Slash("wheel select w3")
AW.Slash("wheel move up")
AW.Slash("wheel move up")
eq(_G.ActionWheelsRoot:GetAttribute("last"), "page1", "after reordering it still points at the same wheel")
AW.Slash("wheel delete")
eq(_G.ActionWheelsRoot:GetAttribute("last") ~= nil, true, "a deleted last wheel falls back to the first wheel")
-- one-time migration of the old default
ActionWheelsDB.openFirstMigrated = nil
ActionWheelsDB.profile.settings.openFirst = "selected"
AW.InitDB()
eq(AW.P().settings.openFirst, "last", "old default migrated once")
AW.Slash("opens selected")
AW.InitDB()
eq(AW.P().settings.openFirst, "selected", "and a later choice is kept")
AW.Slash("opens last")
AW.Slash("reset")

-- AW.After (used by the Delete / Restore buttons)
local fired = 0
C_Timer = { After = function(d, fn) fired = fired + 1; fn() end }
local ran = false
AW.After(3, function() ran = true end)
eq(ran, true, "AW.After runs the function (C_Timer)"); eq(fired, 1, "through C_Timer when present")
C_Timer = nil
ran = false
AW.After(3, function() ran = true end)
eq(ran, false, "without C_Timer it waits for the OnUpdate timer")
-- the two-click buttons work: first click arms, second acts
AW.Slash("reset")
AW.Slash("wheel new Doomed")
AW.ShowConfig()
AW.HideConfig()

-- wheel name and condition boxes save when you leave them, Escape cancels
AW.Slash("reset")
AW.ShowConfig()
local cf = AW.ConfigFrame()
local cur = AW.P().wheels[AW.P().current]
cf.wheelName:SetText("Renamed")
cf.wheelName._OnEditFocusLost()
eq(cur.name, "Renamed", "leaving the name box saves it")
cf.wheelName:SetText("Typed then enter")
cf.wheelName._OnEnterPressed()          -- Enter just leaves the box ...
cf.wheelName._OnEditFocusLost()          -- ... which commits (the game fires this after ClearFocus)
eq(cur.name, "Typed then enter", "Enter saves too")
cf.wheelName:SetText("Never mind")
cf.wheelName._OnEscapePressed()
cf.wheelName._OnEditFocusLost()
eq(cur.name, "Typed then enter", "Escape cancels the change")
eq(cf.wheelName:GetText(), "Typed then enter", "and puts the saved name back")
cf.wheelName:SetText("")
cf.wheelName._OnEditFocusLost()
eq(cur.name, "Typed then enter", "an empty name is ignored")
cf.autoBox:SetText("[mounted]")
cf.autoBox._OnEditFocusLost()
eq(cur.auto, "[mounted]", "the condition box saves on leaving too")
cf.autoBox:SetText("")
cf.autoBox._OnEditFocusLost()
eq(cur.auto, nil, "emptying it clears the condition")
AW.HideConfig()
AW.Slash("reset")

-- items are found by ID
AW.Slash("reset")
GetCursorInfo = function() return "item", 1251, "|cffffffff|Hitem:1251::::::::|h[Linen Bandage]|h|r" end
GetItemInfo = function(id) return nil end
local dragged = AW.SlotFromCursor()
eq(dragged.item, "Linen Bandage", "name taken from the link"); eq(dragged.itemID, 1251, "the ID from the drag is kept")
GetCursorInfo = function() return nil end
-- icon by ID
local QMARK = "Interface\\Icons\\INV_Misc_QuestionMark"
C_Item = { GetItemIconByID = function(id) if id == 1251 then return 133685 end end }
eq(AW.SlotIcon({ type = "item", item = "Linen Bandage", itemID = 1251 }), 133685, "the icon comes from the item ID")
eq(AW.SlotIcon({ type = "item", item = "Heavy Linen Bandage" }), QMARK, "a name nothing can resolve shows the question mark")
-- a name-only slot is resolved from the bags
local bagLinks = { [0] = { [3] = "|cffffffff|Hitem:2581::::::::|h[Heavy Linen Bandage]|h|r" } }
C_Container = {
	GetContainerNumSlots = function(bag) return bagLinks[bag] and 4 or 0 end,
	GetContainerItemLink = function(bag, slot) return bagLinks[bag] and bagLinks[bag][slot] end,
}
C_Item.GetItemIconByID = function(id) if id == 2581 then return 133686 end if id == 1251 then return 133685 end end
local bandage = { type = "item", item = "Heavy Linen Bandage" }
eq(AW.SlotIcon(bandage), 133686, "a name-only item slot finds its icon through the bags")
eq(bandage.itemID, 2581, "and remembers the ID")
-- resolved for every slot when the layout is applied
AW.P().wheels.main.items[2] = { type = "item", item = "Heavy Linen Bandage" }
AW.ApplyLayout()
eq(AW.P().wheels.main.items[2].itemID, 2581, "ApplyLayout fills in missing item IDs")
-- state uses the ID (count, usable, range, cooldown)
local seen = {}
GetItemCount = function(ref) seen.count = ref; return 5 end
IsUsableItem = function(ref) seen.usable = ref; return true, false end
GetItemCooldown = function(id) seen.cd = id; return 0, 0, 1 end
local ist = AW.SlotState({ type = "item", item = "Heavy Linen Bandage", itemID = 2581 })
eq(seen.count, 2581, "count by ID"); eq(seen.usable, 2581, "usable by ID"); eq(seen.cd, 2581, "cooldown by ID"); eq(ist.count, 5, "count shown")
GetItemCount, IsUsableItem, GetItemCooldown, GetItemInfo, C_Item, C_Container = nil, nil, nil, nil, nil, nil
-- the ID is not part of an export (it is looked up locally)
local iimp = AW.PreviewImport(AW.Serialize({ v = 1, wheels = { { name = "I", slots = 4, items = { { type = "item", item = "Heavy Linen Bandage", itemID = 2581 } } } } }))
eq(iimp.wheels[1].items[1].item, "Heavy Linen Bandage", "item name imported"); eq(iimp.wheels[1].items[1].itemID, nil, "item ID is not imported")
AW.Slash("reset")

-- stacks: an item slot is about the item, never about one stack or bag slot
local stackSlot = { type = "item", item = "Heavy Linen Bandage", itemID = 2581 }
local stackAttrs = AW.SecureAttributes(stackSlot, nil, "success")
eq(stackAttrs.macrotext, "/use Heavy Linen Bandage\n/click ActionWheelsClose", "the slot uses the item by name, so the game picks whichever stack you have")
eq(string.find(stackAttrs.macrotext, "%d+ %d+"), nil, "and it never names a bag or bag slot")
local countCalls = {}
GetItemCount = function(ref) countCalls[#countCalls + 1] = ref; return 25 end -- the game adds up every stack
eq(AW.SlotState(stackSlot).count, 25, "the count shown is the total across all stacks")
GetItemCount = nil

-- ===== global cooldown on slices =====
local savedCd = GetSpellCooldown
-- GcdState: plain numbers, none, secret + duration object
GetSpellCooldown = function(id) if id == 61304 then return 100, 1.5, 1 end return 0, 0, 0 end
local g = AW.GcdState()
eq(g.start, 100, "GCD start"); eq(g.dur, 1.5, "GCD duration")
GetSpellCooldown = function() return 0, 0, 0 end
eq(next(AW.GcdState()), nil, "no GCD running: empty")
local GS = {}
local function gsec() return setmetatable({}, GS) end
issecretvalue = function(v) return getmetatable(v) == GS end
local gobj = { "gcd duration object" }
C_Spell = {
	GetSpellCooldown = function(id) return { startTime = gsec(), duration = gsec(), isOnGCD = true } end,
	GetSpellCooldownDuration = function(id) if id == 61304 then return gobj end end,
}
local gs = AW.GcdState()
eq(gs.secret, true, "hidden GCD numbers are flagged"); eq(gs.obj, gobj, "and the duration object is fetched")
C_Spell, issecretvalue = nil, nil
-- painting
AW.Slash("reset")
AW.P().wheels.main.items[1] = { type = "spell", spell = "Aimed Shot" }
AW.P().wheels.main.items[2] = { type = "macro", macrotext = "#showtooltip Aimed Shot\n/cast Aimed Shot" }
AW.P().wheels.main.items[3] = { type = "item", item = "Hearthstone" }
AW.P().wheels.main.items[4] = { type = "spell", spell = "Kill Command" }
AW.ApplyLayout()
GetSpellInfo = function(n) return n end
local gs1, gs2, gs3, gs4 = _G.ActionWheelsP1S1, _G.ActionWheelsP1S2, _G.ActionWheelsP1S3, _G.ActionWheelsP1S4
local calls = {}
for i, sl in ipairs({ gs1, gs2, gs3, gs4 }) do
	sl.gcd.SetCooldown = function(_, a, b) calls[i] = { a, b } end
end
GetSpellCooldown = function(x)
	if x == 61304 then return 100, 1.5, 1 end
	if x == "Kill Command" then return 90, 45, 1 end -- a real cooldown of its own
	return 0, 0, 0
end
_G.ActionWheelsPage1:Show()
AW.RefreshStates()
eq(calls[1] ~= nil and calls[1][1], 100, "a spell with no cooldown of its own shows the global cooldown")
eq(calls[1][2], 1.5, "with the GCD length")
eq(calls[2] ~= nil and calls[2][1], 100, "a #showtooltip macro pointing at a spell does too")
eq(calls[3], nil, "item slots do not")
eq(calls[4], nil, "a spell on its own cooldown shows that swirl instead, not the GCD")
-- GCD over: the swipe clears
calls = {}
GetSpellCooldown = function() return 0, 0, 0 end
AW.RefreshStates()
eq(calls[1] ~= nil and calls[1][1], 0, "the swipe is cleared when the GCD ends")
-- setting off
AW.Slash("gcd")
eq(AW.P().settings.showGcd, false, "/aw gcd turns it off")
GetSpellCooldown = function(x) if x == 61304 then return 100, 1.5, 1 end return 0, 0, 0 end
calls = {}
gs1.gcdOn = true
AW.RefreshStates()
eq(calls[1] ~= nil and calls[1][1], 0, "turning it off clears any swipe")
AW.Slash("gcd")
-- combat with hidden numbers: the duration object drives the swipe
issecretvalue = function(v) return getmetatable(v) == GS end
C_Spell = {
	GetSpellCooldown = function(id) return { startTime = gsec(), duration = gsec(), isOnGCD = true } end,
	GetSpellCooldownDuration = function(id) if id == 61304 then return gobj end end,
}
local usedGcdObj
gs1.gcd.SetCooldownFromDurationObject = function(_, o, clear) usedGcdObj = o end
_COMBAT = true
AW.RefreshStates()
eq(usedGcdObj, gobj, "in combat the global cooldown swipe uses the game's duration object")
_COMBAT = false
gs1.gcd.SetCooldownFromDurationObject = nil
C_Spell, issecretvalue, GetSpellInfo = nil, nil, nil
for _, sl in ipairs({ gs1, gs2, gs3, gs4 }) do sl.gcd.SetCooldown = nil end
GetSpellCooldown = savedCd
AW.Slash("reset")

-- ===== keys for slots and wheels =====
AW.Slash("reset")
eq(AW.ValidKey("F5"), true, "plain key"); eq(AW.ValidKey("SHIFT-F5"), true, "with a modifier"); eq(AW.ValidKey("ALT-CTRL-SHIFT-X"), true, "all modifiers")
eq(AW.ValidKey("SHIFT--"), true, "the minus key"); eq(AW.ValidKey("BUTTON3"), true, "a mouse button")
eq(AW.ValidKey("SHIFT"), false, "a modifier alone"); eq(AW.ValidKey("CTRL-SHIFT"), false, "modifiers alone"); eq(AW.ValidKey("ESCAPE"), false, "Escape")
eq(AW.ValidKey(""), false, "empty"); eq(AW.ValidKey("A B"), false, "spaces"); eq(AW.ValidKey(nil), false, "nil"); eq(AW.ValidKey("A|B"), false, "pipe")
eq(AW.KeyCombo("F5", false, false, false), "F5", "combo: none"); eq(AW.KeyCombo("F5", true, false, false), "SHIFT-F5", "combo: shift")
eq(AW.KeyCombo("X", true, true, true), "ALT-CTRL-SHIFT-X", "combo: the game's modifier order")
eq(AW.KeyCombo("LSHIFT", false, false, false), nil, "a bare modifier key is not a combo")
-- assigning and applying
local p = AW.P()
eq(AW.AssignKey("main", 1, "SHIFT-F"), true, "give a slot a key")
eq(p.wheels.main.items[1].key, "SHIFT-F", "stored on the slot")
eq(_BINDS["SHIFT-F"], "ActionWheelsP1S1", "the key clicks that slice")
eq(AW.AssignKey("main", nil, "F5"), true, "give a wheel a key")
eq(_BINDS["F5"], "ActionWheelsOpen1", "the key clicks the wheel's opener")
eq(AW.AssignKey("main", 99, "F6"), false, "no key for a slot that does not exist")
p.wheels.main.items[2] = nil
eq(AW.AssignKey("main", 2, "F6"), false, "no key for an empty slot")
eq(AW.AssignKey("main", 1, "SHIFT"), false, "a bare modifier is refused")
-- a key has one owner
AW.Slash("wheel new Second")
eq(AW.AssignKey("w2", nil, "F5"), true, "give the same key to another wheel")
eq(p.wheels.main.key, nil, "it is taken from the first")
eq(_BINDS["F5"], "ActionWheelsOpen2", "and now opens the second wheel")
AW.P().wheels.w2.items[1] = { type = "spell", spell = "A" }
eq(AW.AssignKey("w2", 1, "SHIFT-F"), true, "a slot key moves too")
eq(p.wheels.main.items[1].key, nil, "off the old slot")
eq(_BINDS["SHIFT-F"], "ActionWheelsP2S1", "wheel 2, slot 1")
-- following the layout
AW.Slash("wheel select w2")
AW.Slash("wheel move up")
eq(_BINDS["F5"], "ActionWheelsOpen1", "reordering wheels moves the binding with the wheel")
eq(_BINDS["SHIFT-F"], "ActionWheelsP1S1", "and the slot keys")
AW.Slash("wheel select main")
-- a sub-wheel slot opens that wheel
AW.P().wheels.main.items[3] = { type = "wheel", wheel = "w2" }
AW.AssignKey("main", 3, "F7")
eq(_BINDS["F7"], "ActionWheelsOpen1", "a sub-wheel slot's key opens the sub-wheel (now wheel 1)")
-- conflicts with the game's own bindings are reported
_BASE_BINDS["F8"] = "MULTIACTIONBAR1BUTTON1"
_PRINTED = _PRINTED
AW.AssignKey("main", 1, "F8")
local warned = false
for _, m in ipairs(_PRINTED) do if string.find(m, "MULTIACTIONBAR1BUTTON1", 1, true) then warned = true end end
eq(warned, true, "a key the game already uses is mentioned")
_BASE_BINDS["F8"] = nil
-- clearing
AW.AssignKey("main", 1, "")
eq(p.wheels.main.items[1].key, nil, "key cleared"); eq(_BINDS["F8"], nil, "and unbound")
-- combat: bindings wait
_COMBAT = true
p.wheels.main.items[3].key = "F9"
AW.ApplyKeyBindings()
eq(_BINDS["F9"], nil, "no binding changes in combat"); eq(AW.pendingApply, true, "they wait")
_COMBAT = false
AW.OnEvent(nil, "PLAYER_REGEN_ENABLED")
eq(_BINDS["F9"] ~= nil, true, "and are applied when combat ends")
-- slot extras survive replacing a slot
AW.Slash("reset")
p = AW.P()
p.wheels.main.items[2].color = "red"; p.wheels.main.items[2].track = true
AW.AssignKey("main", 2, "F10")
AW.Slash("set 2 spell Aimed Shot")
eq(p.wheels.main.items[2].spell, "Aimed Shot", "slot replaced")
eq(p.wheels.main.items[2].key, "F10", "key kept"); eq(p.wheels.main.items[2].color, "red", "colour kept"); eq(p.wheels.main.items[2].track, true, "strip tick kept")
GetCursorInfo = function() return "spell", 3, "spell", 19434 end
GetSpellInfo = function() return "Multi-Shot" end
AW.DropOnSlot("main", 2)
eq(p.wheels.main.items[2].spell, "Multi-Shot", "a drop replaced it"); eq(p.wheels.main.items[2].key, "F10", "key kept through a drop")
GetCursorInfo, GetSpellInfo = function() return nil end, nil
-- copies and exports never carry keys
AW.AssignKey("main", nil, "F11")
AW.Slash("wheel copy")
local copy = p.wheels[p.current]
eq(copy.key, nil, "a copied wheel has no key"); eq(copy.items[2].key, nil, "nor do its slots")
eq(p.wheels.main.items[2].key, "F10", "the original keeps its keys")
local kimp = AW.PreviewImport(AW.ExportWheels({ "main" }))
eq(kimp.wheels[1].key, nil, "imports have no wheel key"); eq(kimp.wheels[1].items[2].key, nil, "or slot keys")
-- slash commands
AW.Slash("wheel select main")
AW.Slash("bind 3 CTRL-G")
eq(p.wheels.main.items[3].key, "CTRL-G", "/aw bind <slot> <key>")
AW.Slash("bind wheel f12")
eq(p.wheels.main.key, "F12", "/aw bind wheel <key> (upper-cased)")
AW.Slash("bind 99 X")
AW.Slash("bind")
local n = #AW.ListKeys()
eq(n >= 3, true, "/aw binds lists them")
AW.Slash("binds")
AW.Slash("unbind 3")
eq(p.wheels.main.items[3].key, nil, "/aw unbind <slot>")
AW.Slash("unbind wheel")
eq(p.wheels.main.key, nil, "/aw unbind wheel")
-- the "press a key" popup
IsShiftKeyDown = function() return _SHIFT end
local got, calls = nil, 0
AW.CaptureKey("slot 1", function(k) got = k; calls = calls + 1 end)
AW.HandleCaptureKey("LSHIFT"); eq(calls, 0, "a modifier alone is ignored")
_SHIFT = true; AW.HandleCaptureKey("F3"); eq(got, "SHIFT-F3", "the combo is captured with the held modifiers"); _SHIFT = false
eq(calls, 1, "once")
AW.HandleCaptureKey("F4"); eq(calls, 1, "the popup is closed after a key")
AW.CaptureKey("slot 1", function(k) got = k; calls = calls + 1 end)
AW.HandleCaptureKey("ESCAPE"); eq(calls, 1, "Escape cancels")
AW.HandleCaptureKey("F4"); eq(calls, 1, "and closes the popup")
AW.CaptureKey("slot 1", function(k) got = k; calls = calls + 1 end)
AW.HandleCaptureKey("BACKSPACE"); eq(got, "", "Backspace clears"); eq(calls, 2, "")
_COMBAT = true
AW.CaptureKey("slot 1", function() calls = calls + 100 end)
AW.HandleCaptureKey("F4"); eq(calls, 2, "no key capture in combat")
_COMBAT = false
IsShiftKeyDown = nil
-- the editor's Key buttons
AW.Slash("reset")
AW.HideConfig()
AW.EditSlot("main", 1) -- opens the editor with slot 1 selected
local kcf = AW.ConfigFrame()
p = AW.P()
AW.AssignKey("main", 1, "F2"); AW.AssignKey("main", nil, "F3")
AW.RefreshConfig()
eq(kcf.slotKeyBtn:GetText(), "F2", "the slot button shows its key"); eq(kcf.wheelKeyBtn:GetText(), "Key: F3", "the wheel button shows its key")
AW.AssignKey("main", 1, "SHIFT-F2")
AW.RefreshConfig()
eq(kcf.slotKeyBtn:GetText(), "S-F2", "modifiers are shortened to fit")
kcf.slotKeyBtn._OnClick(kcf.slotKeyBtn, "RightButton")
eq(p.wheels.main.items[1].key, nil, "right-click clears the slot key")
kcf.wheelKeyBtn._OnClick(kcf.wheelKeyBtn, "RightButton")
eq(p.wheels.main.key, nil, "right-click clears the wheel key")
AW.AssignKey("main", 1, "F2")
AW.RefreshConfig()
AW.HideConfig()
AW.AssignKey("main", 1, "")
AW.Slash("reset")

-- ===== settings window layout =====
AW.HideConfig()
AW.ShowConfig()
local problems = AW.UI.CheckLayout()
for _, msg in ipairs(problems) do print("LAYOUT: " .. msg) end
eq(#problems, 0, "no control overlaps another or sticks out of its pane (" .. #AW.UI.rects .. " controls checked)")
eq(#AW.UI.rects > 100, true, "the layout registry covers the window")
-- the checker itself catches an overlap and an out-of-bounds control
local before = #AW.UI.rects
AW.UI.Record("selftest", "a", 10, 10, 50, 20, 200, 100)
AW.UI.Record("selftest", "b", 40, 20, 50, 20, 200, 100)
AW.UI.Record("selftest", "c", 190, 10, 30, 20, 200, 100)
local bad = AW.UI.CheckLayout()
local sawOverlap, sawOutside = false, false
for _, m in ipairs(bad) do
	if string.find(m, "'a' overlaps 'b'", 1, true) then sawOverlap = true end
	if string.find(m, "'c' is outside", 1, true) then sawOutside = true end
end
eq(sawOverlap, true, "the layout check reports an overlap"); eq(sawOutside, true, "and a control outside its container")
for i = #AW.UI.rects, before + 1, -1 do table.remove(AW.UI.rects, i) end
-- button styles, underline tabs and shifting a section
local UIk = AW.UI
local plainBtn = UIk.Button(UIParent, "x", 40, 20, nil)
local primBtn = UIk.Button(UIParent, "x", 40, 20, nil, "primary")
local dangBtn = UIk.Button(UIParent, "x", 40, 20, nil, "danger")
eq(plainBtn.style, false, "a plain button has no style"); eq(primBtn.style, "primary", "primary style"); eq(dangBtn.style, "danger", "danger style")
local tab = UIk.Tab(UIParent, "Tab", 80, 28, nil)
tab:SetSelected(true); eq(tab.selected, true, "a tab can be selected")
tab:SetSelected(false); eq(tab.selected, false, "and deselected")
eq(UIk.EstimateLines("x", 11, 216), 1, "one short line"); eq(UIk.EstimateLines(string.rep("x", 112), 11, 216), 4, "112 characters take 4 lines in 216 px")
local moved = {}
local function fakeWidget(name) return { ClearAllPoints = function() end, SetPoint = function(_, _, _, _, x, y) moved[name] = { x, y } end } end
local fs = UIk.Stack(UIParent, "fake", 10, 10, 100, 200, 400)
fs.items = { { fakeWidget("above"), 0, 20 }, { fakeWidget("below1"), 0, 100 }, { fakeWidget("below2"), 5, 160 } }
fs:Mark("x"); fs.marks.x = 2 -- everything from the second item on
fs:ShiftFrom("x", -30)
eq(moved.above, nil, "items above the mark do not move"); eq(moved.below1[2], -(100 - 30), "items below move up by the shift")
eq(moved.below2[1], 10 + 5, "keeping their horizontal offset")
fs:ShiftFrom("x", -30)
eq(moved.below1[2], -(100 - 30), "shifting is absolute, so repeating it changes nothing")
fs:ShiftFrom("x", 0)
eq(moved.below1[2], -100, "a shift of 0 restores the original position")
-- the selected slot type changes the hint, and the controls below follow it
AW.ShowConfig()
local scf = AW.ConfigFrame()
eq(scf.rightStack ~= nil and scf.leftStack ~= nil, true, "the panes keep their stacks for re-layout")
AW.HideConfig()
-- button styles: every one exists, text is readable on its fill, unknown styles are refused
local function lum(c)
	local function f(v) if v <= 0.03928 then return v / 12.92 end return ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * f(c[1]) + 0.7152 * f(c[2]) + 0.0722 * f(c[3])
end
local function contrast(a, b) local la, lb = lum(a), lum(b); if la < lb then la, lb = lb, la end return (la + 0.05) / (lb + 0.05) end
local names = {}
for name, st in pairs(AW.UI.styles) do
	names[#names + 1] = name
	eq(contrast(st.text, st.fill) >= 4.5, true, "button style '" .. name .. "' has readable text (contrast " .. string.format("%.1f", contrast(st.text, st.fill)) .. ")")
	AW.UI.Button(UIParent, "x", 40, 20, nil, name)
end
eq(#names >= 9, true, "the button palette has its styles")
eq(pcall(AW.UI.Button, UIParent, "x", 40, 20, nil, "nonsense"), false, "an unknown button style is an error, not a silent fallback")
-- raised buttons are visibly lighter than the text boxes beside them
eq(lum(AW.UI.styles.default.fill) > lum(AW.UI.c.field) * 3, true, "a plain button is clearly lighter than a text box")
-- the ring preview: neighbouring slot buttons never touch, even with 12 slots
local function ringGap(n, size, r) return 2 * r * math.sin(math.pi / n) - size end
eq(ringGap(12, 50, 118) > 0, true, "12 preview slots do not touch")
AW.HideConfig()

-- ===== view-only settings window in combat =====
AW.Slash("reset")
AW.Slash("wheel new Other")
AW.Slash("wheel select main")
AW.HideConfig()
AW.ShowConfig()
local vf = AW.ConfigFrame()
local p0 = AW.P()
-- out of combat everything works
local calls = 0
local chk = AW.UI.Check(UIParent, "x", function() return false end, function(v) calls = calls + 1 end, 100)
chk._OnClick(chk)
eq(calls, 1, "out of combat a checkbox changes its setting")
-- going into combat
_COMBAT = true
AW.OnEvent(nil, "PLAYER_REGEN_DISABLED")
eq(AW.ConfigShown(), true, "still open")
eq(vf.banner:IsShown(), true, "the view-only banner is shown"); eq(vf.dim:IsShown(), true, "and the contents are dimmed")
chk._OnClick(chk)
eq(calls, 1, "a checkbox refuses changes in combat")
local cyc = 0
local cy = AW.UI.Cycle(UIParent, { { "a", "A" }, { "b", "B" } }, function() return "a" end, function(v) cyc = cyc + 1 end, 100)
cy._OnClick(cy, "LeftButton")
eq(cyc, 0, "a cycle button refuses changes in combat")
local slid, slget = 0, 5
local sl = AW.UI.Slider(UIParent, 0, 10, 1, function() return slget end, function(v) slid = slid + 1 end, nil, 100)
sl._OnValueChanged(sl, 7)
eq(slid, 0, "a slider refuses changes in combat")
local ed = AW.UI.Edit(UIParent, 100, 24, function(txt) calls = calls + 100 end)
ed.ClearFocus = function() ed._OnEditFocusLost() end -- like the game: clearing focus fires "focus lost"
ed._OnEditFocusGained()
eq(calls, 1, "a text box cannot be typed in during combat (nothing committed)")
_COMBAT = false
ed._OnEditFocusLost()
eq(calls, 101, "out of combat, leaving a text box commits it")
calls = calls - 100
_COMBAT = true
-- the window-size slider is the exception: it only changes the window
local allowed = AW.UI.Slider(UIParent, 0, 10, 1, function() return 5 end, function(v) slid = slid + 1 end, nil, 100)
allowed.allowCombat = true
allowed._OnValueChanged(allowed, 7)
eq(slid, 1, "a control marked allowCombat still works")
-- data edits are refused
local before = p0.wheels.main.name
vf.wheelName:SetText("Renamed in combat")
vf.wheelName._OnEditFocusLost()
eq(p0.wheels.main.name, before, "renaming a wheel is refused in combat")
vf.slotKeyBtn._OnClick(vf.slotKeyBtn, "LeftButton")
-- but wheels can be browsed without changing the real selection
local cur = p0.current
vf.wheelRows[2]._OnClick(vf.wheelRows[2], "LeftButton")
eq(p0.current, cur, "browsing a wheel in combat does not change the selected wheel")
eq(vf.hubName:GetText(), p0.wheels[p0.order[2]].name, "but the window shows that wheel")
vf.ring = vf.ring
AW.EditSlot("main", 2)
eq(AW.ConfigShown(), true, "Edit slot from the wheel works in combat (view-only)")
eq(p0.current, cur, "and leaves the selected wheel alone")
-- combat ends
_COMBAT = false
AW.OnEvent(nil, "PLAYER_REGEN_ENABLED")
eq(vf.banner:IsShown(), false, "the banner goes away"); eq(vf.dim:IsShown(), false, "and the dim")
eq(vf.hubName:GetText(), p0.wheels[p0.current].name, "the window is back on the real selected wheel")
chk._OnClick(chk)
eq(calls, 2, "editing works again")
vf.wheelName:SetText("Renamed after combat")
vf.wheelName._OnEditFocusLost()
eq(p0.wheels[p0.current].name, "Renamed after combat", "renaming works again")
AW.HideConfig()
AW.Slash("reset")

-- ===== sliders: click to position, drag, step buttons =====
local sv = {}
local function mkSlider(get)
	local sld = AW.UI.Slider(UIParent, 0, 100, 5, get or function() return 50 end, function(v) sv.set = v end, nil, 200)
	sld.GetLeft = function() return 100 end
	sld.GetWidth = function() return 200 end
	sld.GetEffectiveScale = function() return 1 end
	sld.SetValue = function(self, v) sv.value = v end
	return sld
end
local ss = mkSlider()
local realCursor = GetCursorPosition
local cx = 200
GetCursorPosition = function() return cx, 0 end
ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, 50, "clicking the middle of the track sets the middle value")
cx = 130; ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, 15, "clicking 15% of the way sets 15")
cx = 137; ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, 20, "values snap to the step (18.5 -> 20)")
cx = 90; ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, 0, "clicking left of the track gives the minimum")
cx = 400; ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, 100, "right of the track gives the maximum")
sv.value = nil
ss._OnMouseDown(ss, "RightButton"); eq(sv.value, nil, "only the left button moves it")
-- drag from anywhere on the track
cx = 150; ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, 25, "mouse down starts at the click")
cx = 250; ss._OnUpdate(ss); eq(sv.value, 75, "dragging follows the cursor")
ss._OnMouseUp(ss)
cx = 120; ss._OnUpdate(ss); eq(sv.value, 75, "after releasing, moving the mouse changes nothing")
-- fractional steps
local fs2 = AW.UI.Slider(UIParent, 0.6, 2, 0.05, function() return 1 end, function() end, nil, 200)
fs2.GetLeft = function() return 100 end; fs2.GetWidth = function() return 200 end; fs2.GetEffectiveScale = function() return 1 end
fs2.SetValue = function(self, v) sv.frac = v end
cx = 200; fs2._OnMouseDown(fs2, "LeftButton"); eq(sv.frac, 1.3, "fractional steps are clean (no 1.2999999 values)")
-- not in combat only
_COMBAT = true
sv.value = nil
cx = 200; ss._OnMouseDown(ss, "LeftButton"); eq(sv.value, nil, "a click on the track does nothing in combat (view-only)")
ss:Nudge(1); eq(sv.value, nil, "nor do the step buttons")
_COMBAT = false
-- the step helper clamps at both ends
local nudged = mkSlider(function() return 50 end)
nudged:Nudge(1); eq(sv.value, 55, "+ steps up"); nudged:Nudge(-1); eq(sv.value, 45, "- steps down")
local atMax = mkSlider(function() return 100 end); atMax:Nudge(1); eq(sv.value, 100, "no stepping past the maximum")
local atMin = mkSlider(function() return 0 end); atMin:Nudge(-1); eq(sv.value, 0, "or below the minimum")
-- the slider in a stack has - and + buttons that use it
local stk = AW.UI.Stack(UIParent, "slidertest", 0, 0, 300, 400, 400)
local sstep = stk:Slider("X", 0, 10, 1, function() return 4 end, function() end)
sstep.SetValue = function(self, v) sv.step = v end
sstep.minus._OnClick(sstep.minus); eq(sv.step, 3, "the - button steps down")
sstep.plus._OnClick(sstep.plus); eq(sv.step, 5, "the + button steps up")
GetCursorPosition = realCursor

-- ===== Look tab preview =====
AW.Slash("reset")
AW.HideConfig()
AW.ShowConfig()
local lp = AW.LookPreview()
local st0 = lp.state
eq(st0.n, 8, "the preview draws the selected wheel's slot count")
eq(math.floor(st0.radius), 105, "default ring radius"); eq(st0.k, 1, "the default wheel fits the preview at real size")
eq(lp.note:GetText(), "Shown at its real size.", "and says so")
eq(lp.slots[8]:IsShown(), true, "8 slots shown"); eq(lp.slots[9]:IsShown(), false, "and no more")
eq(lp.slots[1].icon._tex, AW.SlotIcon(AW.P().wheels.main.items[1]), "slot icons are the wheel's icons")
local ps = AW.P().settings
ps.scale = 2
AW.RefreshConfig()
eq(math.floor(lp.state.k * 100), 50, "a bigger wheel scale is shrunk to fit")
eq(lp.note:GetText(), "Shown at 51% of its real size to fit.", "and the note says by how much")
ps.scale = 1; ps.radius = 200; ps.buttonSize = 110
AW.RefreshConfig()
eq(math.floor(lp.state.diameter), 510, "diameter follows button size and ring radius (2 x (200 + 55))")
ps.buttonSize = 56; ps.radius = 105
AW.P().wheels.main.slots = 12
AW.RefreshConfig()
eq(lp.state.n, 12, "slot count follows the wheel"); eq(lp.slots[12]:IsShown(), true, "12 slots shown")
eq(lp.state.radius >= 1.15 * 56 / (2 * math.sin(math.pi / 12)), true, "the ring grows to fit 12 slots, like the real wheel")
AW.P().wheels.main.slots = 8
-- the sample count appears on opposite slots, so the ring looks balanced
AW.RefreshConfig()
eq(lp.slots[1].count:GetText(), "3", "the sample count is on the top slot")
eq(lp.slots[5].count:GetText(), "3", "and on the slot opposite it (8 slots)")
eq(lp.slots[2].count:GetText(), "", "and nowhere else"); eq(lp.slots[6].count:GetText(), "", "")
AW.P().wheels.main.slots = 7
AW.RefreshConfig()
eq(lp.slots[1].count:GetText(), "3", "with an odd slot count there is no opposite slot...")
local others = 0
for i = 2, 7 do if lp.slots[i].count:GetText() == "3" then others = others + 1 end end
eq(others, 0, "...so only the top slot has it")
AW.P().wheels.main.slots = 8
AW.RefreshConfig()
-- the hub text belongs to the same frame as the disc, so it draws above it
eq(lp.name:GetText(), AW.P().wheels.main.name, "the hub shows the wheel's name")
-- same geometry as the real wheel
AW.ApplyLayout()
local real = _G.ActionWheelsP1S2
AW.RefreshConfig()
eq(math.floor(lp.state.radius), 105, "the preview radius matches the radius the wheel layout uses")
AW.HideConfig()
AW.Slash("reset")

-- items that need a target (bandages) go to a friendly target such as the pet
local rangeOf = { [2581] = true, [6948] = false }
C_Item = { ItemHasRange = function(id) return rangeOf[id] end }
local band = AW.SecureAttributes({ type = "item", item = "Heavy Linen Bandage", itemID = 2581 }, nil, "success")
eq(band.macrotext, "/use [@target,help,nodead] Heavy Linen Bandage; Heavy Linen Bandage\n/click ActionWheelsClose", "a bandage is used on a living friendly target (the pet), else as before")
local stone = AW.SecureAttributes({ type = "item", item = "Hearthstone", itemID = 6948 }, nil, "success")
eq(stone.macrotext, "/use Hearthstone\n/click ActionWheelsClose", "an item with no range is used as before")
local unk = AW.SecureAttributes({ type = "item", item = "Mystery", itemID = 1 }, nil, "never")
eq(unk.macrotext, "/use Mystery", "an item the game gives no range answer for is used as before")
C_Item = nil
ItemHasRange = function(id) return id == 2581 end
AW.ItemNeedsTarget(0) -- (the cache is per id)
eq(AW.SecureAttributes({ type = "item", item = "Bandage Two", itemID = 777 }, nil, "never").macrotext, "/use Bandage Two", "the classic global ItemHasRange is understood too")
ItemHasRange = nil
eq(AW.ItemNeedsTarget(nil), false, "no item, no target needed")

-- ===== false "ready" alerts on the cooldown strip =====
-- 1. the global cooldown reported slightly over 1.5 s is still the global cooldown
local savedCd2 = GetSpellCooldown
GetSpellCooldown = function(x) if x == 61304 then return 100, 1.5004, 1 end return 100, 1.5004, 1 end
eq(AW.SlotState({ type = "spell", spell = "Aimed Shot" }).cdStart, nil, "a 1.5004 s global cooldown is not a real cooldown")
GetSpellCooldown = function(x) if x == 61304 then return 100, 2.2, 1 end return 100.03, 2.2, 1 end
eq(AW.SlotState({ type = "spell", spell = "Aimed Shot" }).cdStart, nil, "a slow global cooldown is recognised by matching the running one")
GetSpellCooldown = function(x) if x == 61304 then return 100, 2.2, 1 end return 90, 2.2, 1 end
eq(AW.SlotState({ type = "spell", spell = "Aimed Shot" }).cdStart, 90, "but a real 2.2 s cooldown that started at another time is kept")
GetSpellCooldown = function(x) if x == 61304 then return 100, 1.5, 1 end return 100, 8, 1 end
eq(AW.SlotState({ type = "spell", spell = "Aimed Shot" }).cdDur, 8, "a long cooldown starting with the GCD is kept")
-- 2. an icon handed to another spell does not inherit the old spell's cooldown or its 'done' signal
AW.Slash("reset")
AW.P().wheels.main.items[1] = { type = "spell", spell = "Spell A", track = true }
AW.P().wheels.main.items[2] = { type = "spell", spell = "Spell B", track = true }
AW.TrackerRefresh()
local cdNow = { ["Spell A"] = { 100, 60 } }
GetSpellCooldown = function(x) local c = cdNow[x]; if c then return c[1], c[2], 1 end return 0, 0, 0 end
local trk = AW.ConfigFrame
AW.TrackerUpdate()
local ic1 = _G.ActionWheelsTrackerIcon1
eq(ic1.cdOwner, "Spell A", "icon 1 shows Spell A's cooldown")
-- Spell A is removed from the strip: icon 1 now belongs to Spell B
AW.P().wheels.main.items[1] = nil
AW.TrackerRefresh()
AW.TrackerUpdate()
eq(ic1.cdOwner, false, "the old cooldown is dropped when the icon changes hands")
ic1.flashT = false
ic1.cd._OnCooldownDone()
eq(ic1.flashT, false, "the old spell's 'done' signal does not make Spell B look ready")
-- 3. a cooldown that vanishes for a moment is not announced as ready
AW.P().wheels.main.items[1] = { type = "spell", spell = "Spell A", track = true }
AW.TrackerRefresh()
cdNow = { ["Spell A"] = { GetTime(), 120 } }
AW.TrackerUpdate()
local entryA
for _, e in ipairs(AW.trackerList) do if e.name == "Spell A" then entryA = e end end
eq(entryA.wasRunning, true, "Spell A is running")
entryA.runStart = GetTime() - 30 -- it has been cooling down for a while
cdNow = {} -- the game briefly reports no cooldown
local flashBefore = _G.ActionWheelsTrackerIcon1.flashT
AW.TrackerUpdate()
eq(entryA.wasRunning, true, "one empty update does not end the cooldown (the expiry is far away)")
AW.TrackerUpdate(); AW.TrackerUpdate()
eq(entryA.wasRunning, true, "nor do three")
AW.TrackerUpdate()
eq(entryA.wasRunning, false, "but a cooldown that stays gone is accepted (it was reset)")
GetSpellCooldown = savedCd2
AW.Slash("reset")

-- ===== no ready alerts while dead =====
;(function()
	local realGT, realDead, realCd, realReady = GetTime, UnitIsDeadOrGhost, GetSpellCooldown, AW.TrackerReady
	local clock = 5000
	GetTime = function() return clock end
	AW.Slash("reset")
	AW.P().wheels.main.items[1] = { type = "spell", spell = "Spell A", track = true }
	AW.TrackerRefresh()
	local cd = { ["Spell A"] = { clock, 60 } }
	GetSpellCooldown = function(x) local c = cd[x]; if c then return c[1], c[2], 1 end return 0, 0, 0 end
	local ready = 0
	AW.TrackerReady = function() ready = ready + 1 end
	local dead = false
	UnitIsDeadOrGhost = function() return dead end
	AW.TrackerUpdate()
	-- you die while it is cooling down, and it finishes while you are dead
	clock = clock + 10; dead = true; AW.TrackerUpdate()
	clock = clock + 60; cd = {}; AW.TrackerUpdate()
	eq(ready, 0, "a cooldown that finishes while you are dead is not announced")
	eq(string.find(table.concat(AW.LogLines(), "\n"), "finished while dead", 1, true) ~= nil, true, "and the log says it was skipped")
	-- the game reports nothing while you are a ghost: not announced either, and nothing is left half-way
	cd = { ["Spell A"] = { clock, 60 } }; dead = false; AW.TrackerUpdate()
	clock = clock + 10; dead = true; AW.TrackerUpdate()
	cd = {}; clock = clock + 1; AW.TrackerUpdate(); AW.TrackerUpdate(); AW.TrackerUpdate(); AW.TrackerUpdate()
	eq(ready, 0, "numbers that vanish while you are a ghost are not announced")
	-- brought back: a few seconds of grace
	cd = { ["Spell A"] = { clock, 60 } }; dead = false; clock = clock + 1; AW.TrackerUpdate()
	clock = clock + 10; cd = {}; AW.TrackerUpdate()
	eq(ready, 0, "still quiet just after you come back to life")
	-- later it works as before
	cd = { ["Spell A"] = { clock, 30 } }; clock = clock + 1; AW.TrackerUpdate()
	clock = clock + 40; cd = {}; AW.TrackerUpdate()
	eq(ready, 1, "a real cooldown finishing while you are alive is announced")
	AW.TrackerReady, GetTime, UnitIsDeadOrGhost, GetSpellCooldown = realReady, realGT, realDead, realCd
	AW.Slash("reset")
end)()

-- ===== the debug log =====
AW.Slash("reset")
eq(ActionWheelsDB.logOn, true, "the log records by default")
AW.LogClear()
AW.Log("first line")
local L = AW.LogLines()
eq(#L, 1, "a line is recorded"); eq(string.find(L[1], "first line", 1, true) ~= nil, true, "with its text")
eq(string.find(L[1], "12:00:00", 1, true) ~= nil, true, "and the clock time")
eq(string.find(L[1], "[C]", 1, true), nil, "no combat marker out of combat")
_COMBAT = true
AW.Log("in a fight")
eq(string.find(AW.LogLines()[2], "[C] in a fight", 1, true) ~= nil, true, "the combat marker appears in combat")
_COMBAT = false
eq(ActionWheelsDB.log == L, true, "the log lives in the saved variables, so it survives /reload and logging out")
AW.Slash("log off")
AW.Log("should not be recorded")
eq(#AW.LogLines(), 2, "nothing is recorded while logging is off")
AW.Slash("log on")
AW.Log("back on")
eq(#AW.LogLines(), 3, "and it records again")
-- trimming keeps the newest lines
AW.LogClear()
for i = 1, 700 do AW.Log("line " .. i) end
local trimmed = AW.LogLines()
eq(#trimmed <= 650, true, "the log is trimmed (" .. #trimmed .. " lines kept)")
eq(string.find(trimmed[#trimmed], "line 700", 1, true) ~= nil, true, "the newest line is kept")
eq(string.find(trimmed[1], "line 1 ", 1, true), nil, "the oldest are dropped")
-- the window
AW.ShowLog()
eq(string.find(AW.LogText(), "line 700", 1, true) ~= nil, true, "the text for the window has the newest lines")
AW.Slash("log print 3")
AW.Slash("log clear")
eq(#AW.LogLines(), 0, "/aw log clear empties it")
eq(string.find(AW.LogText(), "empty", 1, true) ~= nil, true, "and the window says so")
-- what gets logged
AW.OnEvent(nil, "PLAYER_REGEN_DISABLED")
AW.OnEvent(nil, "PLAYER_REGEN_ENABLED")
local joined = table.concat(AW.LogLines(), "\n")
eq(string.find(joined, "--- combat start", 1, true) ~= nil, true, "combat start is logged"); eq(string.find(joined, "--- combat end", 1, true) ~= nil, true, "and combat end")
GetSpellInfo = function() return "Aimed Shot" end
AW.OnCastSucceeded(19434)
eq(string.find(table.concat(AW.LogLines(), "\n"), "cast: Aimed Shot", 1, true) ~= nil, true, "casts are logged")
AW.OnCastSucceeded(nil)
eq(string.find(table.concat(AW.LogLines(), "\n"), "cast: (spell id hidden)", 1, true) ~= nil, true, "and casts whose id is hidden")
GetSpellInfo = nil
-- the strip logs its decisions
AW.LogClear()
AW.Slash("reset")
local savedCd3 = GetSpellCooldown
local cdA = nil -- no cooldown yet
GetSpellCooldown = function(x) if x == "Spell A" and cdA then return cdA[1], cdA[2], 1 end return 0, 0, 0 end
AW.P().wheels.main.items[1] = { type = "spell", spell = "Spell A", track = true }
AW.TrackerRefresh()
local lg = table.concat(AW.LogLines(), "\n")
eq(string.find(lg, "tracking [Spell A*]", 1, true) ~= nil, true, "the tracked list is logged")
cdA = { 1000, 120 } -- now Spell A goes on a 2 minute cooldown (it started "now": the stub clock reads 1000)
AW.TrackerUpdate()
lg = table.concat(AW.LogLines(), "\n")
eq(string.find(lg, "Spell A cooldown START start=1000.00 dur=120.00", 1, true) ~= nil, true, "a cooldown starting is logged with its numbers")
eq(string.find(lg, "global cooldown", 1, true) ~= nil, true, "together with the global cooldown the game reported")
-- a refresh in the middle of a cooldown must not make its end look too short
local ea
for _, e in ipairs(AW.trackerList) do if e.name == "Spell A" then ea = e end end
ea.runStart = GetTime() - 60
AW.TrackerRefresh()
local eb
for _, e in ipairs(AW.trackerList) do if e.name == "Spell A" then eb = e end end
eq(eb ~= ea, true, "a refresh makes new entries")
eq(eb.runStart, ea.runStart, "that remember when the cooldown started"); eq(eb.expiry, ea.expiry, "and when it should end")
cdA = nil
for _ = 1, 5 do AW.TrackerUpdate() end
lg = table.concat(AW.LogLines(), "\n")
eq(string.find(lg, "holding (1/3)", 1, true) ~= nil, true, "a cooldown that vanishes early is held, and logged")
eq(string.find(lg, "READY announced", 1, true) ~= nil, true, "a real end after a refresh is still announced")
GetSpellCooldown = savedCd3
AW.Slash("reset")

-- the refresh loop runs on shown pages without errors
AW.Slash("reset")
AW.Slash("set 1 spell Aimed Shot")
_G.ActionWheelsPage1:Show()
AW.RefreshStates()
eq(_G.ActionWheelsP1S1.cdStart, 100, "refresh painted the cooldown on the shown page")


-- ===== milestone 3 / 4 =====
AW.Slash("reset")

-- dragging from the game
GetCursorInfo = function() return "spell", 3, "spell", 19434 end
GetSpellInfo = function(id) return id == 19434 and "Aimed Shot" or nil end
eq(AW.SlotFromCursor().spell, "Aimed Shot", "drag a spell (classic shape)")
C_Spell = { GetSpellName = function(id) return "Arcane Shot" end }
eq(AW.SlotFromCursor().spell, "Arcane Shot", "drag a spell (modern name lookup)")
C_Spell = nil
GetCursorInfo = function() return "spell", 19434, nil, nil end
eq(AW.SlotFromCursor().spell, "Aimed Shot", "drag a spell given only its id")
GetCursorInfo = function() return "item", 6948, "|cffffffff|Hitem:6948|h[Hearthstone]|h|r" end
GetItemInfo = function() return nil end
eq(AW.SlotFromCursor().item, "Hearthstone", "drag an item (name from the link)")
GetItemInfo = function(id) return "Hearth" end
eq(AW.SlotFromCursor().item, "Hearth", "drag an item (name from the cache)")
GetCursorInfo = function() return "macro", 1 end
GetMacroInfo = function() return "Mark", 132212, "/cast Hunter's Mark\n/petattack" end
local ms = AW.SlotFromCursor()
eq(ms.type, "macro", "drag a macro"); eq(ms.label, "Mark", "macro keeps its name"); eq(ms.icon, 132212, "macro keeps its icon")
GetCursorInfo = function() return "petaction", 1 end
GetPetActionInfo = function() return "PET_ACTION_ATTACK" end
eq(AW.SlotFromCursor().pet, "attack", "drag the pet attack button")
GetPetActionInfo = function() return "Growl", nil, false, nil, nil, nil, 2649 end
GetSpellInfo = function(id) return id == 2649 and "Growl" or nil end
eq(AW.SlotFromCursor().macrotext, "/cast Growl", "drag a pet ability")
do -- mounts: the journal shape (mountID, index), the other way round, the displayed-index fallback, classic companions
local savedGSI, savedMJ, savedGCI = GetSpellInfo, C_MountJournal, GetCompanionInfo
GetSpellInfo = function(id) return id == 458 and "Brown Horse" or nil end
C_MountJournal = { GetMountInfoByID = function(id) if id == 35 then return "Brown Horse", 458, 132261 end end,
	GetDisplayedMountInfo = function(i) if i == 7 then return "Brown Horse", 458, 132261 end end }
GetCursorInfo = function() return "mount", 35, 12 end
local mt = AW.SlotFromCursor()
eq(mt.type, "spell", "a mount becomes a spell slot"); eq(mt.spell, "Brown Horse", "cast by the summoning spell's name"); eq(mt.icon, 132261, "with the journal icon")
GetCursorInfo = function() return "mount", 99, 35 end
eq(AW.SlotFromCursor().spell, "Brown Horse", "mountID in the other position still works")
GetCursorInfo = function() return "mount", 99, 7 end
eq(AW.SlotFromCursor().spell, "Brown Horse", "journal index fallback")
GetCursorInfo = function() return "mount", 99, 98 end
local nomount, why = AW.SlotFromCursor()
eq(nomount, nil, "an unknown mount is refused"); eq(string.find(why, "mount 99 98", 1, true) ~= nil, true, "and the message says what the game gave")
C_MountJournal = nil
GetCompanionInfo = function(kind, i) if kind == "MOUNT" and i == 2 then return 1, "Brown Horse", 458, 132261 end end
GetCursorInfo = function() return "companion", 2, "MOUNT" end
eq(AW.SlotFromCursor().spell, "Brown Horse", "classic companion mounts work")
GetSpellInfo, C_MountJournal, GetCompanionInfo = savedGSI, savedMJ, savedGCI
end
GetCursorInfo = function() return nil end
eq(AW.SlotFromCursor(), nil, "empty cursor")

GetCursorInfo = function() return "spell", 3, "spell", 19434 end
GetSpellInfo = function(id) return "Aimed Shot" end
local cleared = _CLEARED
eq(AW.DropOnSlot("main", 2), true, "drop onto a slot")
eq(AW.P().wheels.main.items[2].spell, "Aimed Shot", "dropped spell stored")
eq(_G.ActionWheelsP1S2:GetAttribute("macrotext"), "/cast Aimed Shot", "dropped spell reaches the secure button")
eq(_CLEARED, cleared + 1, "cursor cleared after the drop")
_COMBAT = true
eq(AW.DropOnSlot("main", 3), false, "no drops in combat")
_COMBAT = false
GetCursorInfo = function() return nil end

-- auto-open conditions
eq(AW.ValidCondition("[mounted]"), true, "simple condition")
eq(AW.ValidCondition("[stance:1,combat]"), true, "condition with args")
eq(AW.ValidCondition("[mounted][swimming]"), true, "alternatives")
eq(AW.ValidCondition("mounted"), false, "needs brackets")
eq(AW.ValidCondition("[mounted] page9"), false, "no trailing text")
eq(AW.ValidCondition("[a;b]"), false, "no semicolons")
eq(AW.ValidCondition(""), false, "empty")
AW.Slash("wheel new Mount")
AW.Slash("wheel auto [mounted]")
eq(AW.P().wheels.w2.auto, "[mounted]", "auto stored")
AW.Slash("wheel select 1")
eq(_STATEDRV.autopage, "[mounted] page2; page1", "state driver registered with the default last")
AW.Slash("wheel select 2")
eq(_STATEDRV.autopage, "[mounted] page2; page2", "default follows the selected wheel")
AW.Slash("wheel auto [bad;x]")
eq(AW.P().wheels.w2.auto, "[mounted]", "invalid condition rejected")
AW.Slash("wheel auto off")
eq(_STATEDRV.autopage, nil, "driver removed when no wheel has a condition")

-- share: round trip and sanitising
AW.Slash("wheel select 1")
AW.Slash("set 3 macro /cast Hunter's Mark")
AW.P().wheels.main.items[4] = { type = "macro", macrotext = "/a\n/b", icon = "Ability_Hunter_Pet_Wolf", label = "Two" }
AW.Slash("set 8 wheel 2")
local str = AW.ExportWheels({ "main" })
eq(string.sub(str, 1, 4), "AW1:", "export prefix")
local pre = AW.PreviewImport(str)
eq(pre.wheels[1].items[1].pet, "attack", "round trip keeps pet slots")
eq(pre.wheels[1].items[8], nil, "wheel links are not exported")
eq(#pre.macros, 2, "macros listed for the confirmation")
eq(pre.wheels[1].items[4].macrotext, "/a\n/b", "macro newlines survive")
eq(pre.wheels[1].items[4].icon, "Interface\\Icons\\Ability_Hunter_Pet_Wolf", "plain icon names are expanded")
local before = #AW.P().order
local ids = AW.CommitImport(pre)
eq(#ids, 1, "import adds a wheel"); eq(#AW.P().order, before + 1, "wheel count grows")
eq(AW.PreviewImport("garbage"), nil, "garbage rejected")
eq(AW.PreviewImport("AW1:{s00;"), nil, "truncated rejected")
local hostile = AW.Serialize({ v = 1, wheels = { { name = "x\1bad", slots = 99, auto = "[a;b]", items = {
	{ type = "wheel", wheel = "w1" }, { type = "spell", spell = "A\1B", icon = "..\\..\\x" }, { type = "pet", pet = "dance" },
	{ type = "os", os = "execute" }, { type = "macro", macrotext = string.rep("x", 300) } } } } })
local h = AW.PreviewImport(hostile).wheels[1]
eq(h.slots, 12, "hostile slots clamped"); eq(h.auto, nil, "hostile auto dropped")
eq(h.items[1], nil, "wheel link dropped"); eq(h.items[2].spell, "AB", "control chars stripped")
eq(h.items[2].icon, nil, "path-traversal icon dropped"); eq(h.items[3], nil, "bad pet dropped")
eq(h.items[4], nil, "unknown type dropped"); eq(#h.items[5].macrotext, 255, "macro length capped")
for _ = 1, 12 do AW.Slash("wheel new Fill") end
eq(#AW.CommitImport(pre), 0, "import stops at the wheel limit")

-- per-character wheels
AW.Slash("reset")
eq(AW.UsingCharProfile(), false, "account profile by default")
AW.Slash("set 1 spell Account Spell")
AW.SetCharProfile(true)
eq(AW.UsingCharProfile(), true, "character profile on")
eq(AW.P().wheels.main.items[1].spell, "Account Spell", "character copy starts from the account wheels")
AW.Slash("set 1 spell Char Spell")
eq(ActionWheelsDB.profile.wheels.main.items[1].spell, "Account Spell", "account wheels untouched")
AW.SetCharProfile(false)
eq(AW.P().wheels.main.items[1].spell, "Account Spell", "switching back restores the account wheels")
AW.SetCharProfile(true)
eq(AW.P().wheels.main.items[1].spell, "Char Spell", "character wheels are kept")
AW.SetCharProfile(false)

-- windows build and behave with the stubs
AW.ShowConfig()
eq(AW.ConfigShown(), true, "settings window opens")
AW.RefreshConfig()
_COMBAT = true
AW.OnEvent(nil, "PLAYER_REGEN_DISABLED")
eq(AW.ConfigShown(), true, "the settings window stays open when combat starts (view-only)")
AW.HideConfig()
AW.ShowConfig()
eq(AW.ConfigShown(), true, "and can be opened in combat")
AW.HideConfig()
_COMBAT = false
AW.OnEvent(nil, "PLAYER_REGEN_ENABLED")
AW.Slash("minimap")
eq(ActionWheelsDB.minimap.hide, true, "minimap toggled off")
AW.Slash("minimap")
AW.Slash("")
eq(AW.ConfigShown(), true, "/aw opens the settings window")

-- sanitize fills defaults and clamps slot counts
ActionWheelsDB = { profile = { wheels = { main = { name = "M", slots = 99, items = {} } }, order = { "main" }, current = "gone", settings = {} } }
AW.InitDB()
eq(AW.P().wheels.main.slots, 12, "sanitize clamps slots")
eq(AW.P().current, "main", "sanitize repairs current wheel")
eq(AW.P().settings.openMode, "toggle", "sanitize fills settings")

-- ===== icon picker =====
do
local UIp = AW.UI
GetMacroIcons = function(t) t[1] = "INV_Misc_Note_01"; t[2] = "Spell_Nature_Heal"; t[3] = "Spell_Nature_Heal" end
GetLooseMacroIcons = function(t) t[1] = "Ability_Hunter_Aspect" end
GetMacroItemIcons = function(t) t[1] = "INV_Sword_01"; t[2] = "INV_Misc_Note_01" end
UIp.ResetIconCache()
eq(#UIp.IconList("spells"), 3, "spell icons: the two lists, without repeats")
eq(#UIp.IconList("items"), 2, "item icons")
eq(#UIp.IconList("all"), 4, "all icons, no repeats across the sets")
eq(#UIp.FilterIcons("all", "nature"), 1, "search by name"); eq(#UIp.FilterIcons("all", "  NOTE "), 1, "search ignores case and spaces")
eq(#UIp.FilterIcons("spells", ""), 3, "an empty search lists everything"); eq(#UIp.FilterIcons("all", "zzz"), 0, "no match")
eq(UIp.IconTexture("INV_Sword_01"), "Interface\\Icons\\INV_Sword_01", "a name gets the icon folder"); eq(UIp.IconTexture(134400), 134400, "a number is used as is")
eq(UIp.IconTexture("Interface\\AddOns\\X\\Y"), "Interface\\AddOns\\X\\Y", "a path is left alone")
local pickedIcon
UIp.OpenIconPicker(function(v) pickedIcon = v end)
local pk = UIp.IconPicker()
eq(pk:IsShown(), true, "the picker opens"); eq(pk.cells[1]:IsShown(), true, "icons are shown"); eq(pk.cells[4]:IsShown(), true, "all four"); eq(pk.cells[5]:IsShown(), false, "and no more")
eq(string.find(pk.pageText:GetText(), "Page 1 of 1", 1, true) ~= nil, true, "the page counter")
pk.cells[2]._OnClick(pk.cells[2])
eq(pickedIcon, "Spell_Nature_Heal", "clicking an icon hands it back"); eq(pk:IsShown(), false, "and closes the picker")
UIp.OpenIconPicker(function(v) pickedIcon = v end)
pk.search:SetText("sword"); pk.search._OnTextChanged(pk.search)
eq(pk.cells[1]:IsShown(), true, "searching narrows the page"); eq(pk.cells[2]:IsShown(), false, "to the matches")
pk.setButtons.spells._OnClick(pk.setButtons.spells)
eq(pk.cells[1]:IsShown(), false, "the Spells filter hides item icons")
pk:Hide()
-- many icons: paging, and number-only lists
GetMacroIcons = function(t) for i = 1, 150 do t[i] = 130000 + i end end
GetLooseMacroIcons, GetMacroItemIcons = nil, nil
UIp.ResetIconCache()
UIp.OpenIconPicker(function(v) pickedIcon = v end)
eq(string.find(pk.pageText:GetText(), "Page 1 of 3", 1, true) ~= nil, true, "150 icons make 3 pages of 63")
pk.next._OnClick(pk.next); eq(pk.page, 2, "next page"); eq(pk.cells[1].value, 130064, "the second page starts after the first")
pk.page = 3; pk.next._OnClick(pk.next); eq(pk.page, 3, "no paging past the last page")
pk._OnMouseWheel(pk, -1); eq(pk.page, 3, "nor with the mouse wheel"); pk._OnMouseWheel(pk, 1); eq(pk.page, 2, "the wheel goes back a page")
pk.search:SetText("130149"); pk.search._OnTextChanged(pk.search); eq(#pk.list, 1, "numbers can be searched by digits")
pk:Hide()
GetMacroIcons, GetLooseMacroIcons, GetMacroItemIcons, GetLooseMacroItemIcons = nil, nil, nil, nil
UIp.ResetIconCache()
UIp.OpenIconPicker(function() end)
eq(#UIp.IconList("all"), 0, "no icon API: an empty list, no error"); eq(pk.cells[1]:IsShown(), false, "nothing to show")
pk:Hide(); UIp.ResetIconCache()
local pickBtn
for _, e in ipairs(UIp.rects) do if e.n == "icon picker" then pickBtn = true end end
eq(pickBtn, true, "the slot editor has a Pick... button beside the icon box")
end

-- key capture dialog: readable (opaque background with a border, real line break)
do
	AW.CaptureKey("slot 1", function() end)
	local cap = _G.ActionWheelsKeyCapture
	eq(cap.bg._tex, "Interface\\Buttons\\WHITE8X8", "the key capture dialog has a background texture with a valid path")
	eq(cap.border ~= nil, true, "and a border")
	eq(string.find(cap.help:GetText(), "\n", 1, true) ~= nil and not string.find(cap.help:GetText(), "\\n", 1, true), true, "its help text has a real line break, not a literal backslash-n")
	eq(cap.title:GetText(), "Key for slot 1", "titled with the slot")
	AW.CancelCapture()
end

-- ===== ready sounds =====
;(function()
	local played = {}
	local realPSF, realPS = PlaySoundFile, PlaySound
	PlaySoundFile = function(path, ch) played[#played + 1] = { path, ch } end
	PlaySound = function() played[#played + 1] = { "GAME SOUND" } end
	local base = "Interface\\AddOns\\ActionWheels\\Sounds\\"
	AW.PlayReadySound("chime")
	eq(played[1][1], base .. "Chime_100.ogg", "sounds play from the Sounds folder (full volume by default)"); eq(played[1][2], "Master", "on the Master channel")
	AW.PlayReadySound("nonsense"); eq(played[2][1], base .. "Chime_100.ogg", "an unknown sound falls back to the first one")
	for _, p in ipairs(played) do eq(p[1] ~= "GAME SOUND", true, "the game's own sounds are no longer used") end
	PlaySoundFile = nil
	eq(pcall(AW.PlayReadySound, "chime"), true, "no sound API: nothing happens, no error")
	local keys = {}
	for _, s in ipairs(AW.READY_SOUNDS) do
		eq(keys[s.key], nil, "sound key " .. s.key .. " is unique"); keys[s.key] = true
		eq(s.file ~= nil and s.kit == nil, true, "sound " .. s.key .. " is one of our own files")
		for _, lv in ipairs(AW.SOUND_LEVELS) do
			local fh = io.open("Sounds/" .. s.file .. "_" .. lv .. ".ogg", "rb")
			eq(fh ~= nil, true, "the sound file " .. s.file .. " exists at " .. lv .. "%"); if fh then fh:close() end
		end
	end
	eq(keys[AW.DEFAULT_READY_SOUND], true, "the default sound exists"); eq(keys.rising, true, "the Rising chime is there")
	-- the tracker plays the chosen sound, at the chosen volume, when a spell is ready
	PlaySoundFile = function(path) played[#played + 1] = { path } end
	local tr = ActionWheelsDB.tracker
	tr.sound, tr.soundName, tr.flash, tr.soundVolume = true, "harp", false, 100
	local n0 = #played
	AW.TrackerReady({})
	eq(played[#played][1], base .. "Harp_100.ogg", "a ready spell plays the selected sound"); eq(#played, n0 + 1, "once")
	tr.soundVolume = 40; AW.TrackerReady({})
	eq(played[#played][1], base .. "Harp_40.ogg", "the volume picks the matching pre-made file")
	AW.PlayReadySound("harp", 55); eq(played[#played][1], base .. "Harp_60.ogg", "in-between values use the nearest step")
	AW.PlayReadySound("harp", 5); eq(played[#played][1], base .. "Harp_20.ogg", "very low values use the quietest step")
	AW.PlayReadySound("harp", 500); eq(played[#played][1], base .. "Harp_100.ogg", "and very high ones the loudest")
	AW.PlayReadySound("harp"); eq(played[#played][1], base .. "Harp_100.ogg", "no volume given: full")
	eq(AW.SoundLevel("junk"), 100, "an unreadable volume is full")
	tr.soundVolume = 100
	n0 = #played
	tr.sound = false; AW.TrackerReady({}); eq(#played, n0, "and nothing when sounds are off")
	tr.flash = true
	PlaySoundFile, PlaySound = realPSF, realPS
	-- saved settings: a new install, a saved volume, and a removed (game) sound
	ActionWheelsDB.tracker = {}
	AW.InitDB(); eq(ActionWheelsDB.tracker.soundName, "chime", "a new install defaults to the chime"); eq(ActionWheelsDB.tracker.soundVolume, 100, "at full volume")
	ActionWheelsDB.tracker = { soundVolume = 47 }; AW.InitDB(); eq(ActionWheelsDB.tracker.soundVolume, 40, "a saved volume is snapped to a step")
	ActionWheelsDB.tracker = { sound = true, soundName = "ready" }; AW.InitDB(); eq(ActionWheelsDB.tracker.soundName, "chime", "someone who had a game sound gets the chime")
	ActionWheelsDB.tracker = { sound = true, soundName = "rising" }; AW.InitDB(); eq(ActionWheelsDB.tracker.soundName, "rising", "and a valid choice is kept")
	ActionWheelsDB.tracker = {}; AW.InitDB()
	-- the Tracker tab has the picker and a test button
	AW.ShowConfig()
	local sawTest = false
	for _, e in ipairs(AW.UI.rects) do if e.n == "button Test the sound" then sawTest = true end end
	eq(sawTest, true, "the Tracker tab has a Test the sound button")
	AW.HideConfig()
end)()

print(total .. " checks, " .. fails .. " failed")
if fails > 0 then error("tests failed") end
