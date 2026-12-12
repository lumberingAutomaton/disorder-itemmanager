-- Clicks through the settings against mocked frames (no game needed): the window (opening closes the bags, nothing
-- sorts while it's open, closing tells auto-sort), the Order section (the first open, Reset, rows, moving rows and
-- Free Space, unset items, dragging out, Undo and Redo, hovering Items), Items (Types chips, drag then the menu, cancelling),
-- History, Options (Profession Bags, Class Bags) and the debug addon's sections.
-- It checks the logic and that nothing errors, not how anything looks.
-- Run: lua dev/setup_check.lua (from the addon folder).

-- Mock frames: every object keeps shown/text/scripts; unknown methods (CamelCase) do nothing and return 0.
local Methods = {}
local function NewObj(name)
	local o = { shown = true, text = "", scripts = {}, enabled = true, checked = false, name = name }
	return setmetatable(o, { __index = function(_, k)
		if Methods[k] then
			return Methods[k]
		end
		if type(k) == "string" and k:match("^%u") and not k:match("^Disorder") then
			return function() return 0 end
		end
	end })
end
function Methods.Show(o)
	local was = o.shown
	o.shown = true
	if not was and o.scripts.OnShow then o.scripts.OnShow(o) end
end
function Methods.Hide(o)
	local was = o.shown
	o.shown = false
	if was and o.scripts.OnHide then o.scripts.OnHide(o) end
end
function Methods.SetShown(o, v) if v then o:Show() else o:Hide() end end
function Methods.IsShown(o) return o.shown end
function Methods.IsVisible(o) return o.shown end
function Methods.SetText(o, t) o.text = t end
function Methods.GetText(o) return o.text end
function Methods.SetScript(o, n, f) o.scripts[n] = f end
function Methods.GetScript(o, n) return o.scripts[n] end
local allTexts = {}
function Methods.CreateFontString() local t = NewObj() allTexts[#allTexts + 1] = t return t end
function Methods.CreateTexture() return NewObj() end
function Methods.GetStringHeight() return 12 end
function Methods.GetStringWidth() return 50 end
function Methods.SetEnabled(o, v) o.enabled = v and true or false end
function Methods.IsEnabled(o) return o.enabled end
function Methods.SetChecked(o, v) o.checked = v and true or false end
function Methods.GetChecked(o) return o.checked end
function Methods.HasFocus() return false end
function Methods.GetLeft() return 900 end
function Methods.GetTop() return 600 end
function Methods.GetEffectiveScale() return 1 end
function Methods.GetFrameLevel() return 1 end
function Methods.GetCenter() return 0, 0 end
function Methods.SetTexture(o, t) o.texture = t end
function Methods.SetVertexColor(o, r) o.vertex = r end
function Methods.SetDesaturated(o, on) o.desaturated = on end
function Methods.GetHighlightTexture(o) o.glow = o.glow or NewObj() return o.glow end
function Methods.SetAlpha(o, a) o.alpha = a end
function Methods.SetColorTexture(o, r, g, b, a) o.color = { r, g, b, a } end
function Methods.LockHighlight(o) o.locked = true end
function Methods.SetFrameStrata(o, s) o.strata = s end
function Methods.UnlockHighlight(o) o.locked = false end
-- Rows are positioned with SetPoint("TOPLEFT", 0, -(k - 1) * ROW_HEIGHT): record y from it.
function Methods.SetPoint(o, point, a, b, ...)
	o.lastPoint = { point, a, b, ... }
	if point == "TOPLEFT" and type(a) == "number" and type(b) == "number" then
		o.y = -b
	end
end
-- Text without colour codes (Sediment's nouns and button names are coloured).
local function Plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Click(o) assert(o.enabled, "clicked a disabled button: " .. tostring(o.text)) o.scripts.OnClick(o, "LeftButton") end

local allFrames = {}
function Methods.GetParent(o) return o.parent end
function CreateFrame(_, name, parent)
	local o = NewObj(name)
	o.parent = parent
	if name then _G[name] = o end
	allFrames[#allFrames + 1] = o
	return o
end
UIParent, GameTooltip = NewObj(), NewObj()
UISpecialFrames, StaticPopupDialogs = {}, {}
for _, f in ipairs({ "GameTooltip_SetTitle", "GameTooltip_AddNormalLine", "GameTooltip_Hide", "StaticPopup_Show",
	"hooksecurefunc", "PlaySound", "GameTooltip_AddBlankLineToTooltip" }) do
	_G[f] = function() end
end
local instructions = {} -- the tooltip's instruction lines (Items: "Drag onto Sort Order ...")
GameTooltip_AddInstructionLine = function(_, line) instructions[#instructions + 1] = line end
local errorLines = {} -- the tooltip's red lines (Items: a locked item)
GameTooltip_AddErrorLine = function(_, line) errorLines[#errorLines + 1] = line end
local bagsClosed = 0 -- the window closes the real bags when it opens
CloseAllBags = function() bagsClosed = bagsClosed + 1 end
tinsert, date, unpack = table.insert, os.date, table.unpack
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
InCombatLockdown = function() return false end
-- Blizzard's Combined Backpack setting: off at first, so Setup has to turn it on.
local cvars = { combinedBags = "0" }
GetCVar = function(name) return cvars[name] end
GetCVarBool = function(name) return cvars[name] == "1" end
SetCVar = function(name, value) cvars[name] = tostring(value) end
-- A clock the test moves on (Wait), so click guards can be checked.
local clock = 1000
GetTime = function() return clock end
local function Wait(seconds) clock = clock + seconds end
local timers = {}
C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
local function RunTimers()
	while #timers > 0 do
		table.remove(timers, 1)()
	end
end
Enum = { ItemQuality = { Poor = 0 }, ItemClass = { Tradegoods = 7, Container = 1 } }
local CLASS = { [0] = "Consumable", [1] = "Container", [2] = "Weapon", [4] = "Armor", [7] = "Trade Goods",
	[9] = "Recipe", [12] = "Quest", [15] = "Miscellaneous" }
local SUB = { ["0:1"] = "Potion", ["0:5"] = "Food & Drink", ["0:7"] = "Bandage", ["7:5"] = "Cloth", ["7:7"] = "Metal & Stone",
	["12:0"] = "Quest" }
C_Item = {
	GetItemIconByID = function(id) return "icon" .. id end,
	GetItemNameByID = function(id) return "item" .. id end,
	RequestLoadItemDataByID = function() end,
	GetItemClassInfo = function(c) return CLASS[c] end,
	GetItemSubClassInfo = function(c, s) return SUB[c .. ":" .. s] or ("sub" .. c .. ":" .. s) end,
}

-- The bag: one backpack of items.
local HS = 6948
local function Item(itemID, classID, subclassID, extra)
	local it = { itemID = itemID, classID = classID, subclassID = subclassID, subKey = classID .. ":" .. subclassID,
		quality = 1, isBound = true, equipLoc = "", isQuestItem = false, inEquipmentSet = false, count = 1,
		name = "item" .. itemID, link = "[item" .. itemID .. "]", className = CLASS[classID],
		subclassName = SUB[classID .. ":" .. subclassID] }
	for k, v in pairs(extra or {}) do it[k] = v end
	return it
end
local contents = {
	Item(HS, 15, 0),
	Item(2589, 7, 5, { isCraftingReagent = true }), Item(2589, 7, 5, { isCraftingReagent = true }),
	Item(2592, 7, 5, { isCraftingReagent = true }), Item(2770, 7, 7, { isCraftingReagent = true }),
	Item(118, 0, 1), Item(858, 0, 1), Item(4540, 0, 5), Item(4541, 0, 5), Item(117, 0, 5), Item(1251, 0, 7),
	Item(3300, 15, 0, { quality = 0 }), Item(3301, 4, 1, { quality = 0 }),
	Item(2000, 4, 2, { isBound = false, equipLoc = "INVTYPE_CHEST" }),
	Item(2001, 4, 1, { inEquipmentSet = true, equipLoc = "INVTYPE_HEAD" }),
	Item(2002, 2, 7, { equipLoc = "INVTYPE_WEAPON" }), Item(2003, 2, 7, { equipLoc = "INVTYPE_WEAPON" }),
	Item(2005, 2, 7, { isBound = false, equipLoc = "INVTYPE_WEAPON" }), -- BoE, like the user's skinning knife
	Item(5000, 12, 0, { isQuestItem = true }),
	Item(4496, 1, 0, { isBound = false, equipLoc = "INVTYPE_BAG" }),
	false, false, false,
}
-- A reagent bag (bag 5), when the test equips one: its slots come after the backpack's, as Bags.Read puts them.
local reagentBag = nil
local REAGENT_INFO = { zone = "reagent", kind = "reagent" }
local ns = {}
ns.Print = function(msg) ns.lastPrint = msg end
ns.Bags = {
	Read = function()
		local slots = {}
		for i, it in ipairs(contents) do
			slots[i] = { bag = 0, slot = i, zone = "main", info = { zone = "main" }, item = it or nil }
			if it then it.bag, it.slot = 0, i end
		end
		for i, it in ipairs(reagentBag or {}) do
			slots[#slots + 1] = { bag = 5, slot = i, zone = "reagent", info = REAGENT_INFO, item = it or nil }
			if it then it.bag, it.slot = 5, i end
		end
		return slots
	end,
	Fits = function(item, info) return info.kind ~= "reagent" or item.isCraftingReagent == true end,
	ReadSlot = function(_, slot) return contents[slot] or nil end,
	Icon = function(bag) return "bag icon " .. bag end,
	SpecialBags = function()
		return reagentBag and { { bag = 5, name = "Reagent Bag", kind = "reagent" } } or {}
	end,
	KeepOutRules = function()
		local ko, list = DisorderItemManagerDB.keepOut or {}, {}
		for key in pairs(ko.subclasses or {}) do list[#list + 1] = { kind = "subclass", key = key } end
		for key in pairs(ko.items or {}) do list[#list + 1] = { kind = "item", key = key } end
		return list
	end,
	FillSpecialBags = function() return DisorderItemManagerDB.fillSpecialBags ~= false end,
	-- Held out, as Bags.lua keeps it: a change is a step for Undo.
	SetKeepOut = function(kind, key, on)
		local db = DisorderItemManagerDB
		db.keepOut = db.keepOut or { items = {}, subclasses = {} }
		db.keepOut[kind == "item" and "items" or "subclasses"][key] = on and true or nil
		ns.Rules.NoteChange()
	end,
	KeepOutRule = function(kind, key)
		local ko = DisorderItemManagerDB.keepOut
		return ko ~= nil and ko[kind == "item" and "items" or "subclasses"][key] == true
	end,
}
-- Sorts started: none may start from the window (auto-sort is the only sort, and it waits for the window to close).
local sorts = 0
ns.Sort = { Start = function() sorts = sorts + 1 end, Cancel = function() ns.cancelled = true end,
	-- Items' layout: the bags as they are (the sort's planner isn't loaded here).
	Preview = function()
		local out = {}
		for i, slot in ipairs(ns.Bags.Read()) do
			if slot.zone == "main" then out[i] = slot.item end -- with their bag and slot, as the real one
		end
		return out, #contents, ns.Bags.Read()
	end,
	IsRunning = function() return false end,
	IsQuiet = function() return false end, BudgetMs = function() return 0.3 end,
	LANE_KINDS = { "auto", "hurry" }, LANES = { auto = 6, hurry = 6 },
	Watch = function() end }
ns.Sort.Lanes = function(kind) return ns.Sort.testLanes and ns.Sort.testLanes[kind] or ns.Sort.LANES[kind] end
ns.Sort.OnePerFrame = function()
	if ns.Sort.testOnePerFrame ~= nil then return ns.Sort.testOnePerFrame end
	return true
end
-- Auto-sort is told when the window opens and closes.
local windowOpened, windowClosed = 0, 0
ns.AutoSort = { Resume = function() end, Delay = function() return 1.1 end,
	Blockers = function() return { "bags are open" } end, IsPending = function() return true end,
	WindowOpened = function() windowOpened = windowOpened + 1 end,
	WindowClosed = function() windowClosed = windowClosed + 1 end }
C_AddOns = {}
-- (Sediment.lua isn't loaded here: its file list, as it would be with one file missing.)
ns.FILES = { "Text.lua", "Rules.lua", "Settings.lua", "Ordering.lua", "Missing.lua" }
ns.ADDON = "Disorder_ItemManager"
ns.MissingFiles = function()
	local m = {}
	for _, f in ipairs(ns.FILES) do if not ns.loadedFiles[f] then m[#m + 1] = f end end
	return m
end
C_AddOns.GetAddOnMetadata = function() return "0.17.1" end

-- The combined bag window, with one item button per slot.
local buttons = {}
for i = 1, #contents do
	local b = NewObj()
	b.GetBagID = function() return 0 end
	b.GetID = function() return i end
	buttons[i] = b
end
ContainerFrameCombinedBags = NewObj()
ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs(buttons) end
ContainerFrameCombinedBags.UpdateItems = function() end

-- Tooltips for Custom rules: the name, then "Use: ..." for a consumable, "Crafting Reagent" for a reagent.
C_TooltipInfo = { GetItemByID = function(id)
	local lines = { { leftText = "item" .. id } }
	for _, it in ipairs(contents) do
		if it and it.itemID == id then
			if it.classID == 0 then lines[2] = { leftText = "Use: Restores health." } end
			if it.isCraftingReagent then lines[2] = { leftText = "Crafting Reagent" } end
			break
		end
	end
	return { lines = lines }
end }
for _, file in ipairs({ "Text.lua", "Custom.lua", "Rules.lua", "Settings.lua", "Ordering.lua", "VirtualBag.lua", "HoldOut.lua", "Options.lua",
	"History.lua" }) do
	assert(loadfile(file))("Disorder_ItemManager", ns)
end
DisorderItemManagerDB = {}
ns.Rules.Init()
local W, S = ns.Rules, ns.Settings
-- Is this rule in the saved order? And a quick edit: a new entry at the top (the rules then differ from any save).
local function HasRule(kind, key)
	for _, e in ipairs(DisorderItemManagerDB.order) do
		for _, r in ipairs(e.rules or {}) do
			if r.kind == kind and r.key == key then return true end
		end
	end
	return false
end
local function AddOnTop(kind, key)
	local list = W.CopyOrder()
	table.insert(list, 1, { rules = { { kind = kind, key = key } } })
	W.SetOrder(list)
end
local function Weight(it) return (W.Resolve(it)) end

-- A new user clicks the gear: the settings open at Ordering and the real bags close; the list is just Free Space
-- (2026-12-02: no default order any more), and Combined Backpack is turned on, with a notice. Nothing sorts while the
-- window is open (the redesign, step 2).
S.OpenDefault()
RunTimers()
local P = ns.Order.pane
assert(DisorderItemManagerSettings.shown and S.currentTab == "Order", "the gear didn't open Ordering")
assert(bagsClosed == 1 and windowOpened == 1, "opening the window didn't close the bags, or didn't tell auto-sort")
assert(DisorderItemManagerDB.laidOut, "the first open wasn't remembered")
assert(sorts == 0, "the first layout sorted with the window open")
assert(not W.HasEntries() and #W.History() == 0, "the first open laid out an order, or saved something")
assert(cvars.combinedBags == "1", "the first open didn't turn on Combined Backpack")
assert(Plain(P.notice.text):find("Combined Backpack"), "no notice on the page")
assert(not ns.lastPrint, "a notice in chat: it belongs on the page (user, 2026-12-01)")
-- The Sort Order box with its own short help (the layout pass, 2026-12-02); Select Mode, Apply and the "Sort X as"
-- column are gone, and so is the "not ordered yet" line.
assert(P.listBox and P.listBox.title.text == "Sort Order", "no Sort Order box")
assert(Plain(P.help.text) == "Drag an entry up or down to move it.\nEntries above Free Space fill your bags from the "
	.. "top.\nEntries below Free Space fill them from the bottom.", "help: " .. P.help.text)
-- Reset sits in the header row, top right, above the page (2026-12-02), not under the list.
assert(P.fresh.text == "Reset", "the button isn't called Reset: " .. tostring(P.fresh.text))
assert(P.fresh.lastPoint[1] == "BOTTOMRIGHT" and P.fresh.lastPoint[3] == "TOPRIGHT" and P.fresh.lastPoint[5] > 0,
	"Reset isn't in the header")
assert(not P.unset, "the not-ordered-yet line is still there")
assert(not P.pick and not P.apply and not P.widen and not P.widenLabel, "Select Mode, Apply or the Sort X as column is still there")
local function OrderRows()
	local list = {}
	for _, f in ipairs(allFrames) do
		if f.lines and f.shown and f.id then list[#list + 1] = f end
	end
	table.sort(list, function(a, b) return a.y < b.y end)
	return list
end
local function RowIds()
	local ids = {}
	for _, r in ipairs(OrderRows()) do ids[#ids + 1] = r.id end
	return table.concat(ids, " ")
end
local function RowById(id)
	for _, r in ipairs(OrderRows()) do if r.id == id then return r end end
end
assert(RowIds() == "gap", "a new player's list isn't just Free Space: " .. RowIds())

-- Items' Types chips (2026-12-02): with nothing ordered, all 14, named like the entries they'd make.
local VB = ns.VirtualBag
local overItems = false -- the pointer over Items (an entry let go there is removed)
VB.panel.IsMouseOver = function() return overItems end
local function Chips()
	local out = {}
	for _, c in ipairs(VB.chips) do if c.shown then out[#out + 1] = c end end
	return out
end
local function ChipNames()
	local names = {}
	for _, c in ipairs(Chips()) do names[#names + 1] = c.label.text end
	return table.concat(names, "|")
end
assert(ChipNames() == "item6948|Quest Items|Consumable/Potion|Consumable/Food & Drink|Consumable/Bandage|Consumable|"
	.. "BoE Gear|Equipment Set|Weapon|Armor|Trade Goods|Recipe|Miscellaneous|Gray Quality|Custom", "Types: " .. ChipNames())
-- A chip's tooltip: the instruction line.
instructions = {}
Chips()[9].scripts.OnEnter(Chips()[9])
assert(instructions[1] == "Drag onto Sort Order to give it a place.", "type chip instruction: " .. tostring(instructions[1]))
Chips()[9].scripts.OnLeave(Chips()[9])

-- Drag, then the menu (2026-12-02): while dragging, Sort Order shows where it would land; letting go there opens the
-- menu, even with one choice; a click on a choice adds it. A type dropped between entries goes straight in, no menu;
-- onto an entry (combining) it still asks. y = 600 is above the first entry; y = 583 is on the first entry.
local vbX, vbY, vbDown = 0, 0, false
local function Landing() -- the line between entries, or the first entry lit (the one y = 583 is on)
	return P.dropLine.shown or RowIds():match("^gap") == nil and RowById(RowIds():match("^%S+")).locked
end
local function DragOnto(handle, y, noMenu)
	GetCursorPosition = function() return vbX, vbY end
	IsMouseButtonDown = function() return vbDown end
	vbX, vbY, vbDown = 0, 300, true
	handle.scripts.OnMouseDown(handle, "LeftButton")
	local update = VB.panel.scripts.OnUpdate
	assert(update, "pressing didn't start a drag")
	vbY = y -- over the list: y = 600 is above its first entry, a new entry at the top
	update(VB.panel)
	assert(Landing(), "no landing spot shown while dragging over the list")
	assert(not (VB.menu and VB.menu.shown), "the menu opened before letting go")
	vbDown = false
	update(VB.panel) -- let go
	assert(not VB.panel.scripts.OnUpdate, "the drag didn't end")
	if noMenu then
		assert(not (VB.menu and VB.menu.shown) and not P.dropLine.shown, "a type between entries asked, or left the line")
		return
	end
	assert(VB.menu.shown and VB.catcher.shown, "no menu after letting go over the list")
	assert(Landing(), "the landing spot went while the menu is open")
end
local function MenuChoices()
	local out = {}
	for _, b in ipairs(VB.menu.buttons) do if b.shown then out[#out + 1] = b end end
	return out
end
local function TypeChip(kind, key)
	for _, c in ipairs(Chips()) do
		if c.type and c.type.rules[1].kind == kind and c.type.rules[1].key == key then return c end
	end
end
DragOnto(TypeChip("class", 2), 600, true)
assert(RowIds() == "class:2 gap", "Weapon dropped at the top: " .. RowIds())
assert(not TypeChip("class", 2) and #Chips() == 14, "the Weapon chip didn't leave Types")
assert(sorts == 0, "a drop sorted with the window open")
-- Onto an entry, a type asks: one choice, itself. Cancelling adds nothing: a click outside the menu, right-click on a
-- choice, or Escape (which stops there, so the window stays open).
local before = RowIds()
DragOnto(TypeChip("class", 4), 583)
assert(VB.menu.head.text == "Add to this entry as:", "onto an entry, the menu's heading: " .. tostring(VB.menu.head.text))
assert(#MenuChoices() == 1 and MenuChoices()[1].label.text == "Armor", "a type's menu isn't just itself")
assert(RowIds() == before, "something was added before choosing")
VB.catcher.scripts.OnClick(VB.catcher, "LeftButton")
assert(not VB.menu.shown and RowIds() == before and not Landing(), "a click outside the menu didn't cancel")
DragOnto(TypeChip("class", 4), 583)
MenuChoices()[1].scripts.OnClick(MenuChoices()[1], "RightButton")
assert(not VB.menu.shown and RowIds() == before, "right-click on a choice didn't cancel")
DragOnto(TypeChip("class", 4), 583)
VB.menu.scripts.OnKeyDown(VB.menu, "ESCAPE")
assert(not VB.menu.shown and RowIds() == before and DisorderItemManagerSettings.shown, "Escape didn't cancel just the menu")
-- Letting go off the list: no menu.
GetCursorPosition = function() return 0, 300 end
local offList = P.scroll.IsMouseOver
P.scroll.IsMouseOver = function() return false end
IsMouseButtonDown = function() return true end
local chip = TypeChip("class", 4)
chip.scripts.OnMouseDown(chip, "LeftButton")
GetCursorPosition = function() return 50, 300 end
VB.panel.scripts.OnUpdate(VB.panel)
IsMouseButtonDown = function() return false end
VB.panel.scripts.OnUpdate(VB.panel)
assert(not VB.menu.shown and RowIds() == before, "letting go off the list opened the menu or added something")
P.scroll.IsMouseOver = offList
-- Quest Items adds the quest flag and the Quest group together, but not a rule the order already has: with the
-- Quest group in its own entry, the chip adds just the quest flag (no rule in two entries).
AddOnTop("class", 12)
ns.Order.Refresh()
DragOnto(TypeChip("flag", "quest"), 600, true)
local questGroups = 0
for _, e in ipairs(DisorderItemManagerDB.order) do
	for _, r in ipairs(e.rules or {}) do if r.kind == "class" and r.key == 12 then questGroups = questGroups + 1 end end
end
assert(HasRule("flag", "quest") and questGroups == 1, "Quest Items put the Quest group in a second entry")
assert(RowIds() == "flag:quest class:12 class:2 gap", "Quest Items at the top: " .. RowIds())
-- An item from the grid: its menu offers every level that would move it, most specific first.
local grid2589 = VB.panel -- (found below)
for _, f in ipairs(allFrames) do
	if f.item and f.item.itemID == 2589 and f.edges then grid2589 = f break end
end
DragOnto(grid2589, 600) -- an item between entries still asks
local choices = {}
for _, b in ipairs(MenuChoices()) do choices[#choices + 1] = b.label.text end
assert(table.concat(choices, "|") == "item2589|Trade Goods/Cloth|Trade Goods", "Linen Cloth's menu: " .. table.concat(choices, "|"))
MenuChoices()[2].scripts.OnClick(MenuChoices()[2], "LeftButton")
assert(RowIds() == "subclass:7:5 flag:quest class:12 class:2 gap", "choosing Trade Goods/Cloth: " .. RowIds())
-- Laid out as the Combined Backpack is (2026-12-03): 37-pixel slots 5 apart, filled from the bottom right, so the
-- short row is at the top against the right and the last slot is bottom right.
do
	local grid = {}
	for _, f in ipairs(allFrames) do if f.edges and f.shown then grid[#grid + 1] = f end end
	local n, step = #grid, 42
	local lead = (10 - n % 10) % 10
	local first, last = grid[1].lastPoint, grid[n].lastPoint
	assert(first[2] == lead * step and first[3] == 0, ("the first slot isn't top right of a short top row: %s, %s"):format(first[2], first[3]))
	assert(last[2] == 9 * step and last[3] == -math.floor((n + lead - 1) / 10) * step, "the last slot isn't bottom right")
end
-- A locked item is red in Items at once, its tooltip says so, and the red goes when it unlocks (2026-12-03).
do
	local function SlotOf(itemID)
		for _, f in ipairs(allFrames) do if f.edges and f.shown and f.item and f.item.itemID == itemID then return f end end
	end
	contents[2].isLocked = true
	VB.lockWatch.scripts.OnEvent(VB.lockWatch, "ITEM_LOCK_CHANGED", 0, 2)
	RunTimers()
	local locked = SlotOf(contents[2].itemID)
	assert(locked and locked.lock.shown and locked.lockRing[1].shown and locked.lockRing[4].shown,
		"a locked item isn't red in Items, with a red outline")
	for _, f in ipairs(allFrames) do
		if f.edges and f.shown and f.lock and f.lock.shown then assert(f == locked, "an unlocked item is red in Items") end
	end
	errorLines = {}
	locked.scripts.OnEnter(locked)
	assert(errorLines[1] == "Locked right now: it moves once the game lets go of it.", "no locked line in the tooltip")
	locked.scripts.OnLeave(locked)
	contents[2].isLocked = nil
	VB.lockWatch.scripts.OnEvent(VB.lockWatch, "ITEM_LOCK_CHANGED", 0, 2)
	RunTimers()
	assert(not SlotOf(contents[2].itemID).lock.shown and not SlotOf(contents[2].itemID).lockRing[1].shown,
		"the red stayed after the item unlocked")
end
-- An empty slot shows its bag's icon, dimmed, as the real bag does (2026-12-03).
do
	local empty
	for _, f in ipairs(allFrames) do if f.edges and f.shown and not f.item then empty = f break end end
	assert(empty and empty.base.texture == "bag icon 0" and empty.base.vertex < 1 and empty.base.desaturated and empty.base.alpha < 1,
		"an empty slot doesn't show its bag's icon, greyed and dimmed")
end
print("items: types and the drop menu OK")
-- The Custom chip (2026-12-04): always last in Types; let go on Sort Order, it opens the Custom editor where it lands.
-- Typing lights what matches in Items and counts it; Add puts it there; Escape, a click outside or right-click cancel.
do
	local function CustomChip()
		for _, c in ipairs(Chips()) do if c.custom then return c end end
	end
	local chip = CustomChip()
	assert(chip and Chips()[#Chips()] == chip and chip.label.text == "Custom", "no Custom chip last in Types")
	instructions = {}
	chip.scripts.OnEnter(chip)
	assert(instructions[1] == "Drag onto Sort Order, then type what to look for.", "Custom chip: " .. tostring(instructions[1]))
	chip.scripts.OnLeave(chip)
	local E
	local function OpenEditor(y)
		GetCursorPosition = function() return vbX, vbY end
		IsMouseButtonDown = function() return vbDown end
		vbX, vbY, vbDown = 0, 300, true
		chip.scripts.OnMouseDown(chip, "LeftButton")
		vbY = y
		VB.panel.scripts.OnUpdate(VB.panel)
		assert(Landing(), "no landing spot while dragging the Custom chip")
		vbDown = false
		VB.panel.scripts.OnUpdate(VB.panel)
		E = VB.editor
		assert(E and E.shown and VB.catcher.shown and not VB.menu.shown, "no editor, or the menu opened")
		assert(Landing(), "the landing spot went while the editor is open")
	end
	local function Type(box, text)
		E.boxes[box].text = text
		E.boxes[box].scripts.OnTextChanged(E.boxes[box])
	end
	local function Tick(which, on)
		E[which].checked = on
		E[which].scripts.OnClick(E[which])
	end
	local function Marked()
		local ids = {}
		for _, f in ipairs(allFrames) do
			if f.edges and f.shown and f.mark and f.mark.shown then ids[#ids + 1] = f.item.itemID end
			-- The preview's matches each get a gold outline of their own (2026-12-04); nothing else does.
			if f.markRing then
				assert(f.markRing[1].shown == (E ~= nil and E.shown and f.mark.shown), "a preview outline out of step with its gold")
			end
		end
		table.sort(ids)
		return table.concat(ids, " ")
	end
	local before = RowIds()
	OpenEditor(600)
	assert(E.head.text == "New Custom entry here:" and E.name.checked and not E.tooltip.checked, "the editor's start")
	assert(not E.add.enabled and E.count.text == "Type in a box to find items." and Marked() == "", "an empty editor")
	Type("starts", "Use:")
	assert(E.count.text == "0 items match." and E.add.enabled and Marked() == "", "no name starts with Use:")
	Tick("tooltip", true)
	assert(E.count.text == "6 items match." and Marked() == "117 118 858 1251 4540 4541", "Use: in tooltips: " .. Marked())
	Tick("name", false)
	Tick("tooltip", false)
	assert(not E.add.enabled and Marked() == "", "nothing ticked, yet Add or the marks")
	-- Each way to cancel: nothing added, the marks and the landing spot gone.
	E.boxes.starts.scripts.OnEscapePressed(E.boxes.starts)
	assert(not E.shown and not VB.catcher.shown and RowIds() == before and not Landing() and Marked() == "",
		"Escape didn't cancel the editor")
	OpenEditor(600)
	VB.catcher.scripts.OnClick(VB.catcher, "LeftButton")
	assert(not E.shown and RowIds() == before, "a click outside didn't cancel the editor")
	OpenEditor(600)
	E.scripts.OnMouseDown(E, "RightButton")
	assert(not E.shown and RowIds() == before, "right-click didn't cancel the editor")
	OpenEditor(600)
	E.scripts.OnKeyDown(E, "ESCAPE")
	assert(not E.shown and DisorderItemManagerSettings.shown, "Escape didn't cancel just the editor")
	-- Add, with Enter: a new entry at the top, named from its box, and what it matches goes there.
	OpenEditor(600)
	Tick("name", false)
	Tick("tooltip", true)
	Type("contains", "restores")
	E.boxes.contains.scripts.OnEnterPressed(E.boxes.contains)
	assert(not E.shown and RowIds() == "custom:t::restores: " .. before, "the Custom wasn't added at the top: " .. RowIds())
	assert(Plain(RowById("custom:t::restores:").label.text) == "…restores…", "its name: " .. RowById("custom:t::restores:").label.text)
	assert(Weight(contents[6]) == 1, "a potion isn't sorted by the Custom")
	assert(Marked() == "" and sorts == 0, "marks left behind, or a sort")
	-- The same one again: Add greys out.
	OpenEditor(600)
	Tick("name", false)
	Tick("tooltip", true)
	Type("contains", "Restores")
	assert(not E.add.enabled and Plain(E.count.text) == "This one is already in Sort Order.", "a second copy: " .. E.count.text)
	E.boxes.contains.scripts.OnEnterPressed(E.boxes.contains)
	assert(E.shown and RowIds() == "custom:t::restores: " .. before, "a Custom added twice")
	VB.catcher.scripts.OnClick(VB.catcher, "LeftButton")
	-- Onto an entry: added to it, with the Add button.
	OpenEditor(583)
	assert(E.head.text == "Add a Custom to this entry:", "onto an entry: " .. E.head.text)
	Type("ends", "leather")
	Click(E.add)
	assert(RowIds() == "custom:t::restores: " .. before, "onto an entry made a new one: " .. RowIds())
	local first = DisorderItemManagerDB.order[1].rules
	assert(#first == 2 and first[2].kind == "custom" and first[2].key == "n:::leather", "not combined into the entry")
	-- Undo takes both back.
	Click(P.undo)
	Click(P.undo)
	assert(RowIds() == before, "Undo didn't take the Customs back: " .. RowIds())
	-- The preview lights and counts only what the Custom would sort where it was dropped (2026-12-04): not an item
	-- with its own entry, nor one a higher Custom takes.
	local saved = W.CopyOrder()
	AddOnTop("item", 118)
	AddOnTop("custom", "t::restores:")
	ns.Order.Refresh()
	OpenEditor(600) -- above both: the item's own entry still wins
	Tick("tooltip", true)
	Type("starts", "use:")
	assert(E.count.text == "5 items match." and Marked() == "117 858 1251 4540 4541", "above: " .. Marked())
	VB.catcher.scripts.OnClick(VB.catcher, "LeftButton")
	assert(Marked() == "", "the preview stayed lit after cancelling")
	OpenEditor(572) -- below the first entry, the Custom that takes them
	Tick("tooltip", true)
	Type("starts", "use:")
	assert(E.count.text == "0 items match." and Marked() == "", "below a Custom that takes them: " .. Marked())
	Type("starts", "")
	assert(E.count.text == "Type in a box to find items." and Marked() == "", "emptied: " .. Marked())
	VB.catcher.scripts.OnClick(VB.catcher, "LeftButton")
	W.SetOrder(saved)
	ns.Order.Refresh()
	-- Hovering an entry in Sort Order lights its items in Items, in gold (2026-12-04).
	local cloth = RowById("subclass:7:5")
	cloth.scripts.OnEnter(cloth)
	assert(Marked() == "2589 2589 2592", "hovering Trade Goods/Cloth: " .. Marked())
	-- Its run's outline turns gold (2026-12-04).
	for _, f in ipairs(allFrames) do
		if f.edges and f.shown and f.item and f.item.subKey == "7:5" then
			for k = 1, 4 do
				if f.edges[k].shown then assert(f.edges[k].color[1] == 1 and f.edges[k].color[2] == 0.82, "a lit run's outline isn't gold") end
			end
		end
	end
	cloth.scripts.OnLeave(cloth)
	assert(Marked() == "", "still lit after hovering")
end
print("items: the Custom editor OK")
-- A longer order for the rest of the walkthrough (Start Fresh's old ten groups), written directly.
local function Rung(...)
	local rules = {}
	for i = 1, select("#", ...), 2 do rules[#rules + 1] = { kind = select(i, ...), key = select(i + 1, ...) } end
	return { rules = rules }
end
local function LongerOrder()
	W.WriteRankingList({ Rung("item", HS), Rung("subclass", "0:1"), Rung("subclass", "0:7"), Rung("class", 0),
		Rung("flag", "quest", "class", 12), Rung("flag", "unboundGear"), Rung("class", 1), { divider = true },
		Rung("class", 2), Rung("class", 4), Rung("class", 7), Rung("class", 15), Rung("flag", "gray") })
	ns.Order.Refresh()
end
LongerOrder()
local FRESH = "item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest flag:unboundGear class:1 gap class:2 class:4 "
	.. "class:7 class:15 flag:gray"
assert(RowIds() == FRESH, "longer order rows: " .. RowIds())
-- Types left with this order: Food & Drink, Equipment Set and Recipe (everything else has an entry).
do
	local left = {}
	for _, c in ipairs(Chips()) do
		left[#left + 1] = c.custom and "custom" or c.type.rules[1].kind .. ":" .. tostring(c.type.rules[1].key)
	end
	assert(table.concat(left, " ") == "subclass:0:5 flag:equipmentSet class:9 custom", "Types left: " .. table.concat(left, " "))
end
-- Clicking an entry does nothing now (selection went with the outlines and the Sort X as column).
assert(not RowById("class:7").scripts.OnClick, "entries still take clicks")

-- Hovering an item in Your Bags lights up the entry that sorts it (Order.HoverBagSlot); the Empty Space for an item
-- not ordered yet.
ns.Order.HoverBagSlot(0, 2) -- 2589, Trade Goods/Cloth: Trade Goods sorts it
assert(RowById("class:7").locked and not RowById("class:4").locked, "hover didn't light up the Trade Goods row")
ns.Order.HoverBagSlot(nil)
assert(not RowById("class:7").locked, "the row stayed lit after the mouse left")

-- Dragging. The list's top is at y = 600 in the mock; entries are 18 tall with 8-pixel gaps (a gap above the first
-- too), so the line for slot k (0 = above the first entry) is at y = 600 - (26 * k + 4). A press on a row drags
-- once the mouse moves; the release ends it wherever the mouse is. The dragged row is dimmed and hover glow is off.
local cursorY = 600
GetCursorPosition = function() return 0, cursorY end
local mouseDown = false
IsMouseButtonDown = function() return mouseDown end
local function Drag(id, slot)
	local row = RowById(id)
	cursorY = 600 - row.y - 10 -- on the row
	mouseDown = true
	row.scripts.OnMouseDown(row, "LeftButton")
	P.scripts.OnUpdate(P)
	assert(not P.dropLine.shown, "a drag started before the mouse moved")
	cursorY = 600 - (26 * slot + 4)
	P.scripts.OnUpdate(P)
	P.scripts.OnUpdate(P)
	assert(P.dropLine.shown, "no drop line while dragging")
	local dragged = RowById(id)
	assert(dragged.alpha == 0.4 and dragged:GetHighlightTexture().alpha == 0, "the dragged row isn't dimmed, or hover glow is on")
	mouseDown = false
	P.scripts.OnUpdate(P)
	assert(not P.dropLine.shown and not P.scripts.OnUpdate, "drag didn't clean up")
	for _, r in ipairs(OrderRows()) do
		assert((r.alpha or 1) == 1 and (r:GetHighlightTexture().alpha or 1) == 1, "a row stayed dimmed or without glow")
	end
end
-- Dragging an entry onto Items removes it (2026-12-03): Items lights up while it's held there, and the line goes.
local function DragOut(id, expectLit)
	local row = RowById(id)
	cursorY = 600 - row.y - 10
	mouseDown = true
	row.scripts.OnMouseDown(row, "LeftButton")
	P.scripts.OnUpdate(P)
	cursorY = cursorY - 40
	P.scripts.OnUpdate(P)
	local onList = P.scroll.IsMouseOver
	P.scroll.IsMouseOver = function() return false end
	overItems = true
	P.scripts.OnUpdate(P)
	local lit = VB.panel.wash ~= nil and VB.panel.wash.shown
	assert(lit == (expectLit ~= false), "Items lit up wrongly while holding " .. id .. " over it")
	assert(not P.dropLine.shown, "the drop line stayed while over Items")
	mouseDown = false
	P.scripts.OnUpdate(P)
	assert(not VB.panel.wash.shown and not P.scripts.OnUpdate, "Items stayed lit, or the drag didn't end")
	overItems = false
	P.scroll.IsMouseOver = onList
end
-- Trade Goods above Armor (slot 9: between Weapon and Armor), by the row; nothing sorts.
Wait(1)
Drag("class:7", 9)
assert(RowIds() == "item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest flag:unboundGear class:1 gap class:2 class:7 "
	.. "class:4 class:15 flag:gray", "Trade Goods above Armor: " .. RowIds())
assert(sorts == 0, "a drop sorted with the window open")
assert(Weight(contents[2]) < Weight(contents[15]), "trade goods don't sort before armor")

-- The Empty Space drags like any row: below Weapon, weapons float; to the top, everything sinks.
Drag("gap", 9)
assert(Weight(contents[16]) < W.EmptySpace() and Weight(contents[2]) >= W.EmptySpace(), "weapons should float, trade goods sink")
Drag("gap", 0)
assert(RowIds():match("^gap "), "Empty Space didn't reach the top: " .. RowIds())
for _, it in ipairs(contents) do
	if it then assert(Weight(it) >= W.EmptySpace(), "item " .. it.itemID .. " floats with the Empty Space at the top") end
end
local before = RowIds()
Drag("gap", 1) -- just below itself: no move
assert(RowIds() == before, "a drop next to the row itself moved it")

-- A new kind of item turns up: not ordered yet, attached to the Empty Space; hovering it lights up the Empty Space.
contents[#contents] = Item(9000, 9, 0) -- a Recipe in the last (empty) slot
ns.Order.OnBagUpdate()
assert(Weight(contents[#contents]) >= W.EmptySpace() and Weight(contents[#contents]) < Weight(contents[2]),
	"with the Empty Space at the top, unset items should sit just below it")
ns.Order.HoverBagSlot(0, #contents)
assert(RowById("gap").locked, "hovering an unset item didn't light up the Empty Space")
ns.Order.HoverBagSlot(nil)

-- Dragged onto Items, an entry goes at once (2026-12-03: no greyed row, and no x); nothing sorts. Undo and Redo in the header step back
-- and forth through every change since the window opened; a new change clears Redo.
local orderBefore = RowIds()
local function Without(ids, id) return (" " .. ids .. " "):gsub(" " .. id:gsub("%p", "%%%0") .. " ", " "):match("^ (.-) $") end
assert(P.undo.enabled, "Undo is greyed after changes")
Wait(1)
DragOut("class:7")
assert(not HasRule("class", 7) and sorts == 0, "dragging out didn't remove the rule, or sorted with the window open")
assert(RowIds() == Without(orderBefore, "class:7"), "dragging out didn't take the row out: " .. RowIds())
assert(P.undo.enabled and not P.redo.enabled, "after removing: Undo should be on and Redo greyed")
for _, r in ipairs(OrderRows()) do assert(not r.remove, "an entry still has its x") end
-- Free Space can't be taken out: Items doesn't light up, and it stays.
local beforeGap = RowIds()
DragOut("gap", false)
assert(RowIds() == beforeGap, "Free Space moved or went when dropped on Items: " .. RowIds())
-- Let go off the list, not over Items: nothing happens.
do
	local row = RowById("class:4")
	cursorY = 600 - row.y - 10
	mouseDown = true
	row.scripts.OnMouseDown(row, "LeftButton")
	P.scripts.OnUpdate(P)
	cursorY = cursorY - 40
	local onList = P.scroll.IsMouseOver
	P.scroll.IsMouseOver = function() return false end
	P.scripts.OnUpdate(P)
	assert(not P.dropLine.shown and not VB.panel.wash.shown, "a line or Items lit while off both")
	mouseDown = false
	P.scripts.OnUpdate(P)
	P.scroll.IsMouseOver = onList
	assert(RowIds() == beforeGap, "letting go off the list changed it: " .. RowIds())
end
Wait(1)
DragOut("class:4")
Wait(1)
Click(P.undo)
assert(RowIds() == Without(orderBefore, "class:7") and P.redo.enabled, "Undo didn't bring Armor back: " .. RowIds())
Click(P.undo)
assert(RowIds() == orderBefore and HasRule("class", 7), "a second Undo didn't bring Trade Goods back in place")
Click(P.redo)
assert(RowIds() == Without(orderBefore, "class:7"), "Redo didn't take Trade Goods out again: " .. RowIds())
-- A new change after Undo: Redo greys out.
Click(P.undo)
assert(P.redo.enabled, "nothing to redo after Undo")
Wait(1)
Drag(RowIds():match("^%S+"), 2)
assert(not P.redo.enabled, "a new change didn't clear Redo")
Click(P.undo)
assert(RowIds() == orderBefore, "Undo didn't undo the drag: " .. RowIds())
-- A combined entry comes back whole with one Undo: Quest Items holds two rules.
Wait(1)
DragOut("flag:quest")
assert(not HasRule("flag", "quest") and not HasRule("class", 12), "dragging out Quest Items left a rule")
Click(P.undo)
assert(RowIds() == orderBefore and HasRule("flag", "quest") and HasRule("class", 12), "one Undo didn't bring Quest Items back whole")
-- Combining (2026-12-03): an entry let go onto another lights it while held there, then the menu opens with one
-- choice, the entry itself; choosing moves its rules into that entry, in one step. Cancelling changes nothing.
local function DragOnRow(id, ontoId)
	local row, onto = RowById(id), RowById(ontoId)
	cursorY = 600 - row.y - 16 -- near the entry's bottom, so even a drop on itself is a real drag (13 px)
	mouseDown = true
	row.scripts.OnMouseDown(row, "LeftButton")
	P.scripts.OnUpdate(P)
	cursorY = 600 - onto.y - 3 -- inside the other entry, near its top
	P.scripts.OnUpdate(P)
	P.scripts.OnUpdate(P)
	local lit = onto.locked and onto:GetHighlightTexture().alpha == 1 and not P.dropLine.shown
	mouseDown = false
	P.scripts.OnUpdate(P)
	return lit
end
local function EntryRules(id)
	for _, e in ipairs(DisorderItemManagerDB.order) do
		for _, r in ipairs(e.rules or {}) do
			if (r.kind .. ":" .. tostring(r.key)) == id then
				local keys = {}
				for _, x in ipairs(e.rules) do keys[#keys + 1] = x.kind .. ":" .. tostring(x.key) end
				return table.concat(keys, " ")
			end
		end
	end
end
assert(DragOnRow("class:4", "class:2"), "Weapon didn't light up (or the line showed) with Armor held on it")
assert(VB.menu.shown and #MenuChoices() == 1 and MenuChoices()[1].label.text == "Armor"
	and VB.menu.head.text == "Add to this entry as:", "no menu with just Armor after letting go on Weapon")
assert(RowIds() == orderBefore, "something changed before choosing")
VB.catcher.scripts.OnClick(VB.catcher, "LeftButton")
assert(not VB.menu.shown and RowIds() == orderBefore and not RowById("class:2").locked, "cancelling combining changed something")
DragOnRow("class:4", "class:2")
MenuChoices()[1].scripts.OnClick(MenuChoices()[1], "LeftButton")
assert(EntryRules("class:2") == "class:2 class:4" and RowIds() == Without(orderBefore, "class:4"),
	"Armor didn't join Weapon: " .. tostring(EntryRules("class:2")) .. " / " .. RowIds())
Click(P.undo)
assert(RowIds() == orderBefore and EntryRules("class:4") == "class:4", "one Undo didn't split the combine back")
-- Splitting (2026-12-03): right-click a combined entry, Split; its rules become entries of their own in its place,
-- in the order they were added, one step for Undo. A single entry has no menu; cancelling changes nothing.
RowById("class:2").scripts.OnMouseDown(RowById("class:2"), "RightButton")
assert(not VB.menu.shown, "a single entry opened a menu on right-click")
DragOnRow("class:4", "class:2")
MenuChoices()[1].scripts.OnClick(MenuChoices()[1], "LeftButton")
local combined = RowIds()
local weapon = RowById("class:2")
weapon.scripts.OnMouseDown(weapon, "RightButton")
assert(VB.menu.shown and #MenuChoices() == 1 and MenuChoices()[1].label.text == "Split" and weapon.locked,
	"no Split menu on the combined entry, or it isn't lit")
VB.menu.scripts.OnKeyDown(VB.menu, "ESCAPE")
assert(not VB.menu.shown and RowIds() == combined and not weapon.locked, "cancelling Split changed something")
weapon.scripts.OnMouseDown(weapon, "RightButton")
MenuChoices()[1].scripts.OnClick(MenuChoices()[1], "LeftButton")
local split = combined:gsub("class:2", "class:2 class:4")
assert(RowIds() == split and EntryRules("class:2") == "class:2" and EntryRules("class:4") == "class:4",
	"Split didn't put Weapon and Armor in its place: " .. RowIds())
Click(P.undo)
assert(RowIds() == combined and EntryRules("class:2") == "class:2 class:4", "one Undo didn't join them again")
Click(P.undo)
assert(RowIds() == orderBefore, "Undo didn't undo the combine: " .. RowIds())
-- On itself: nothing. Free Space let go on an entry moves to the nearest gap, as before (it has nothing to combine).
assert(not DragOnRow("class:4", "class:4") and not VB.menu.shown and RowIds() == orderBefore, "an entry dropped on itself did something")
DragOnRow("gap", "class:2")
assert(not VB.menu.shown and RowIds() ~= orderBefore and RowIds():find("gap", 1, true), "Free Space on an entry opened a menu or didn't move")
Click(P.undo)
assert(RowIds() == orderBefore, "Undo didn't put Free Space back")
-- Held out changes are steps too.
ns.Bags.SetKeepOut("subclass", "7:5", true)
assert(ns.Bags.KeepOutRule("subclass", "7:5"), "held out didn't take")
Click(P.undo)
assert(not ns.Bags.KeepOutRule("subclass", "7:5") and RowIds() == orderBefore, "Undo didn't undo held out")
-- Undo all the way back to the window opening: Undo greys out.
local steps = 0
while P.undo.enabled and steps < 500 do Click(P.undo) steps = steps + 1 end
assert(steps > 5 and not P.undo.enabled, "Undo still on with nothing left to undo")
assert(RowIds() == "gap", "Undo all the way didn't reach the list as the window opened: " .. RowIds())
steps = 0
while P.redo.enabled and steps < 500 do Click(P.redo) steps = steps + 1 end
assert(RowIds() == orderBefore and ns.Bags.KeepOutRule("subclass", "7:5") and not P.redo.enabled,
	"Redo all the way didn't come back to the last change (Cloth held out): " .. RowIds())
ns.Bags.SetKeepOut("subclass", "7:5", false)
-- Closing the window clears both: open again, nothing to undo or redo.
Click(P.undo)
DisorderItemManagerSettings:Hide()
DisorderItemManagerSettings:Show()
assert(not P.undo.enabled and not P.redo.enabled, "Undo or Redo survived the window closing")
windowClosed = 0 -- that close was this check's own
LongerOrder()
assert(RowIds() == FRESH, "longer order again: " .. RowIds())

-- Reset with rules (the header button asks first): saves them, keep-out included, and clears down to Free Space.
AddOnTop("item", 2002)
DisorderItemManagerDB.keepOut = { items = {}, subclasses = { ["7:5"] = true } }
local nBefore = #W.History()
ns.lastPrint = nil
StaticPopupDialogs.DISORDER_ITEMMANAGER_START_FRESH.OnAccept()
RunTimers()
assert(not HasRule("item", 2002) and DisorderItemManagerDB.keepOut == nil, "Reset didn't clear")
local h = W.History()
assert(#h == nBefore + 2 and h[1].kind == "created" and h[2].kind == "snapshot" and h[2].keepOut.subclasses["7:5"],
	"Reset didn't save the rules first and add a Created entry")
assert(RowIds() == "gap", "Reset didn't leave just Free Space: " .. RowIds())
assert(#Chips() == 15, "Types didn't come back after Reset: " .. #Chips())
assert(Plain(StaticPopupDialogs.DISORDER_ITEMMANAGER_START_FRESH.text) == "Reset? Your rules are saved to History, then "
	.. "cleared, the Held out list too, leaving just Free Space.", "confirmation: " .. StaticPopupDialogs.DISORDER_ITEMMANAGER_START_FRESH.text)
assert(not (ns.lastPrint and Plain(ns.lastPrint):find("Combined")), "a notice although Combined Backpack was already on")
assert(sorts == 0, "Reset sorted with the window open")
LongerOrder()

-- An emptied list stays empty on reopening.
local kept = W.CopyOrder()
W.SetOrder({ { divider = true } })
S.Open("Options")
S.Open("Order")
assert(not W.HasEntries(), "an order came back on an emptied list")
W.SetOrder(kept)
S.Open("Options")
S.Open("Order")
-- Combat closes the window, which tells auto-sort (it sorts after combat).
assert(windowClosed == 0, "auto-sort was told the window closed while it was open")
S.OnCombat()
assert(not DisorderItemManagerSettings.shown and windowClosed == 1, "combat didn't close the settings, or auto-sort wasn't told")
assert(sorts == 0, "something sorted from the window")
contents[#contents] = false
print("order section OK")

-- The History section: a row per entry, the pinned one first; Pin / Unpin, Load, x with Undo.
DisorderItemManagerDB.setup = nil
AddOnTop("class", 31)
W.Snapshot()
S.Open("History")
local function HistoryRows()
	local list = {}
	for _, f in ipairs(allFrames) do
		if f.pin and f.load and f.shown and f.entry then
			list[#list + 1] = f
		end
	end
	table.sort(list, function(a, b) return a.y < b.y end)
	return list
end
local hrows = HistoryRows()
assert(#hrows == #W.History() and #hrows >= 2, "History rows: " .. #hrows .. " for " .. #W.History() .. " saves")
assert(Plain(hrows[1].info.text):find("%d+ ordered"), "row summary missing: " .. hrows[1].info.text)
-- Load a save that isn't in use; the rules in use (changed since the last save) are saved first.
AddOnTop("class", 32)
S.Refresh()
hrows = HistoryRows()
local target
for _, r in ipairs(hrows) do
	if not W.IsCurrent(r.entry) then target = r break end
end
local n = #W.History()
local wanted = target.entry -- rows re-render after a load, so hold on to the save, not the row
Click(target.load)
assert(not W.IsCurrent(wanted), "a Load click right after the list redrew wasn't ignored")
Wait(1)
Click(target.load) -- no "are you sure?": it loads at once
assert(W.IsCurrent(wanted), "Load didn't load")
assert(#W.History() == n + 1, "Load didn't save the rules it replaced")
-- A second click straight after (a double-click) hits a shifted row and must be ignored.
Click(target.load)
assert(W.IsCurrent(wanted) and #W.History() == n + 1, "a double-click loaded a second save")
Wait(1)
-- Tags: the loaded save is Active; the save Load just made (the rules before) is Previous.
local activeRows, previousRows = 0, 0
for _, r in ipairs(HistoryRows()) do
	local info = Plain(r.info.text)
	if info:match("^Active") then activeRows = activeRows + 1; assert(W.IsCurrent(r.entry), "Active on the wrong save") end
	if info:match("^Previous") then previousRows = previousRows + 1; assert(r.entry == W.History()[1], "Previous on the wrong save") end
end
assert(activeRows == 1 and previousRows == 1, ("tags: %d Active, %d Previous"):format(activeRows, previousRows))
-- Pin the last row: it moves to the top (one pin: any other is unpinned); titles are "kind — time".
hrows = HistoryRows()
local toPin = hrows[#hrows].entry
assert(hrows[#hrows].pin.text == "Pin", "unpinned row's button: " .. hrows[#hrows].pin.text)
Click(hrows[#hrows].pin)
hrows = HistoryRows()
assert(hrows[1].entry == toPin and toPin.pinned and hrows[1].pin.text == "Unpin", "pinning didn't move it to the top")
local pinCount = 0
for _, e in ipairs(W.History()) do if e.pinned then pinCount = pinCount + 1 end end
assert(pinCount == 1, "more than one pinned entry")
assert(Plain(hrows[1].title.text):match(" — %a%a%a %d+, %d+:%d+$"), "title: " .. hrows[1].title.text)
assert(not Plain(hrows[1].info.text):find("%d%d%d%d%-"), "the date is still in the summary line")
Click(hrows[1].pin) -- Unpin
assert(not toPin.pinned, "Unpin didn't")
-- x greys the row with Undo; Undo restores; closing the window makes it final.
hrows = HistoryRows()
local victim = hrows[1].entry
Click(hrows[1].remove)
hrows = HistoryRows()
assert(victim.deleted and hrows[1].entry == victim and hrows[1].undo.shown and not hrows[1].remove.shown
	and not hrows[1].load.enabled, "x didn't grey the row with Undo")
Click(hrows[1].undo)
assert(not victim.deleted, "Undo didn't undo")
Click(HistoryRows()[1].remove)
DisorderItemManagerSettings:Hide()
for _, e in ipairs(W.History()) do assert(e ~= victim, "closing the window didn't delete") end
assert(StaticPopupDialogs.SEDIMENT_RESTORE_RULES == nil, "Restore previous rules is still there")
print("history section OK")

-- Options: Timing, and Class Bags only with a class bag. Profession Bags is a section of its own now (2026-12-04):
-- nothing of it is left in Options.
local function TextObj(text)
	for _, t in ipairs(allTexts) do if t.text == text and t.shown then return t end end
end
local realSpecialBags = ns.Bags.SpecialBags
local function OptionsWith(bags)
	ns.Bags.SpecialBags = function() return bags end
	S.Open("Options")
	S.Refresh()
end
OptionsWith({})
assert(not TextObj("Class Bags"), "Class Bags shows with no class bag")
OptionsWith({ { name = "Quiver of the Night Watch", kind = "class" } })
assert(TextObj("Class Bags") and TextObj("Quiver of the Night Watch"), "Class Bags doesn't show the quiver")
for _, f in ipairs(allFrames) do
	assert(not (f.label and f.label.text == "Fill automatically"), "Options still has the fill switch")
end
ns.Bags.SpecialBags = realSpecialBags
print("options section OK")

-- Profession Bags (2026-12-04): what's held out of profession bags, worked like Ordering. Held out on the left,
-- everything a profession bag would take on the right; drag an item onto Held out to hold it out (a menu: the item,
-- or its group/part), an entry onto Items to let it go.
local H = ns.HoldOut
local HP = H.pane
local function NavEntry(label)
	for _, f in ipairs(allFrames) do if f.selected and f.text and f.text.text == label then return f end end
end
-- Greyed out with no profession bag and nothing held out; it can't be opened then.
DisorderItemManagerDB.keepOut = nil
S.Open("Order")
local navEntry = NavEntry("Profession Bags")
assert(navEntry, "no Profession Bags in the section list")
assert(not navEntry.enabled, "Profession Bags isn't greyed out with no profession bag")
S.Open("HoldOut")
assert(S.currentTab == "Order", "a greyed-out section opened")
-- A class bag alone doesn't count: nothing is held out of one.
ns.Bags.SpecialBags = function() return { { name = "Quiver", kind = "class" } } end
S.Refresh()
assert(not navEntry.enabled, "a quiver made Profession Bags pickable")
ns.Bags.SpecialBags = realSpecialBags
-- Something held out, with no profession bag: it opens, so it can be let go.
DisorderItemManagerDB.keepOut = { items = {}, subclasses = { ["7:7"] = true } }
S.Refresh()
assert(navEntry.enabled, "held-out rules without a profession bag left the section greyed out")
DisorderItemManagerDB.keepOut = nil
-- With a reagent bag (a herb in it): it opens.
reagentBag = { Item(2450, 7, 9, { isCraftingReagent = true }), false }
S.Refresh()
assert(navEntry.enabled, "a reagent bag didn't make Profession Bags pickable")
Click(navEntry)
assert(S.currentTab == "HoldOut" and HP.shown, "Profession Bags didn't open")
assert(HP.listBox.title.text == "Held out" and HP.itemsBox.title.text == "Items", "the boxes' titles")
assert(HP.none.shown, "an empty Held out list doesn't say so")
-- The grid: everything the reagent bag would take, wherever it is (the cloth and ore in the backpack, the herb in the
-- bag); nothing else.
local function HoldSlots()
	local out = {}
	for _, f in ipairs(allFrames) do
		if f.edges and f.shown and f.item and f.parent and f.parent.parent == HP.itemsBox then out[#out + 1] = f end
	end
	table.sort(out, function(a, b)
		local ay, by = a.lastPoint[3], b.lastPoint[3]
		if ay ~= by then return ay > by end
		return a.lastPoint[2] < b.lastPoint[2]
	end)
	return out
end
local function HoldIds()
	local ids = {}
	for _, f in ipairs(HoldSlots()) do ids[#ids + 1] = f.item.itemID end
	return table.concat(ids, " ")
end
assert(HoldIds() == "2450 2589 2589 2592 2770", "the grid: " .. HoldIds()) -- by name
assert(HoldSlots()[1].lastPoint[2] == 0 and HoldSlots()[1].lastPoint[3] == 0, "the grid doesn't start top left")
assert(HoldSlots()[1].tint.color[1] == VB.SAND[1], "an item that isn't held out isn't sand")
-- Dragging an item onto Held out: the box lights while it's held there, the menu opens on letting go, with the item
-- and its group/part; the box stays lit until it closes.
local overList, overHoldItems = false, false
HP.listBox.IsMouseOver = function() return overList end
HP.itemsBox.IsMouseOver = function() return overHoldItems end
local hx, hy, hDown = 0, 0, false
local function HoldDrag(handle, onto)
	GetCursorPosition = function() return hx, hy end
	IsMouseButtonDown = function() return hDown end
	hx, hy, hDown = 0, 300, true
	overList, overHoldItems = false, false
	handle.scripts.OnMouseDown(handle, "LeftButton")
	local update = HP.scripts.OnUpdate
	if not update then return false end
	hx = 40
	overList, overHoldItems = onto == "list", onto == "items"
	update(HP)
	if onto == "list" then assert(HP.listBox.lit and not HP.itemsBox.lit, "Held out didn't light while held over it") end
	if onto == "items" then assert(HP.itemsBox.lit and not HP.listBox.lit, "Items didn't light while held over it") end
	hDown = false
	update(HP)
	assert(not HP.scripts.OnUpdate, "the drag didn't end")
	return true
end
local function HoldSlot(itemID)
	for _, f in ipairs(HoldSlots()) do if f.item.itemID == itemID then return f end end
end
assert(HoldDrag(HoldSlot(2589), "list"), "pressing an item didn't start a drag")
assert(VB.menu.shown and VB.menu.head.text == "Hold out:", "no Hold out menu after letting go over Held out")
choices = {}
for _, b in ipairs(MenuChoices()) do choices[#choices + 1] = b.label.text .. "=" .. b.kind.text end
assert(table.concat(choices, "|") == "item2589=this item|Trade Goods/Cloth=group/part", "the menu: " .. table.concat(choices, "|"))
assert(HP.listBox.lit, "Held out went dark while the menu is open")
assert(not ns.Bags.KeepOutRule("subclass", "7:5"), "held out before choosing")
-- Escape cancels: nothing held out, the box dark again.
VB.menu.scripts.OnKeyDown(VB.menu, "ESCAPE")
assert(not VB.menu.shown and not HP.listBox.lit and not DisorderItemManagerDB.keepOut, "Escape didn't cancel")
-- Choosing the group/part holds it out: one entry, its items first in the grid, in its colour; one Undo step.
HoldDrag(HoldSlot(2589), "list")
MenuChoices()[2].scripts.OnClick(MenuChoices()[2], "LeftButton")
assert(ns.Bags.KeepOutRule("subclass", "7:5") and not VB.menu.shown and not HP.listBox.lit, "choosing didn't hold it out")
local function HoldRows()
	local out = {}
	for _, f in ipairs(allFrames) do if f.rule and f.shown and f.label and f.parent and f.parent.parent and f.parent.parent.parent == HP.listBox then out[#out + 1] = f end end
	table.sort(out, function(a, b) return a.y < b.y end)
	return out
end
local function HoldLabels()
	local out = {}
	for _, r in ipairs(HoldRows()) do out[#out + 1] = r.label.text end
	return table.concat(out, "|")
end
assert(HoldLabels() == "Trade Goods/Cloth" and not HP.none.shown, "Held out: " .. HoldLabels())
assert(HoldIds() == "2589 2589 2592 2450 2770", "held-out cloth isn't first: " .. HoldIds())
assert(HoldSlots()[1].tint.color[1] ~= VB.SAND[1] and HoldSlots()[4].tint.color[1] == VB.SAND[1],
	"the held-out run isn't coloured, or the rest isn't sand")
assert(W.CanUndo() and HP.undo.enabled, "holding out wasn't a step for Undo")
-- Its tooltip says so; a cloth item has nothing left to choose, so it doesn't drag.
instructions = {}
local tipLines = {}
local realNormal = GameTooltip_AddNormalLine
GameTooltip_AddNormalLine = function(_, line) tipLines[#tipLines + 1] = line end
HoldSlot(2592).scripts.OnEnter(HoldSlot(2592))
GameTooltip_AddNormalLine = realNormal
assert(tipLines[1] == "Held out by Trade Goods/Cloth: it stays in your normal bags.", "tooltip: " .. tostring(tipLines[1]))
assert(#instructions == 0, "a held-out item still says to drag it")
assert(HoldRows()[1].locked, "hovering a held-out item didn't light its entry")
HoldSlot(2592).scripts.OnLeave(HoldSlot(2592))
assert(not HoldDrag(HoldSlot(2592), "list"), "an item with nothing to choose started a drag")
-- The ore: just the item, as an entry of its own (grey, a single item).
HoldDrag(HoldSlot(2770), "list")
MenuChoices()[1].scripts.OnClick(MenuChoices()[1], "LeftButton")
assert(HoldLabels() == "Trade Goods/Cloth|item2770", "groups/parts first, then items: " .. HoldLabels())
assert(HoldSlots()[4].item.itemID == 2770 and HoldSlots()[4].tint.color[1] == VB.GREY[1], "a held-out item isn't grey")
-- Hovering an entry lights its run: gold over its items (2026-12-04), the rest not.
local cloth = HoldRows()[1]
assert(not HoldSlots()[1].mark.shown, "lit before hovering")
cloth.scripts.OnEnter(cloth)
assert(HoldSlots()[1].mark.shown and not HoldSlots()[4].mark.shown, "hovering an entry didn't light just its run")
cloth.scripts.OnLeave(cloth)
assert(not HoldSlots()[1].mark.shown, "still lit after hovering")
-- Dragging an entry: let go off Items does nothing; onto Items lets it go.
HoldDrag(cloth, "nowhere")
assert(ns.Bags.KeepOutRule("subclass", "7:5"), "letting go off Items let it go")
HoldDrag(HoldRows()[1], "items")
assert(not ns.Bags.KeepOutRule("subclass", "7:5") and HoldLabels() == "item2770", "dropping onto Items didn't let it go")
assert(not HP.itemsBox.lit, "Items stayed lit")
-- Undo, from this section's header, brings it back.
Click(HP.undo)
assert(ns.Bags.KeepOutRule("subclass", "7:5") and HoldLabels() == "Trade Goods/Cloth|item2770", "Undo didn't bring it back")
-- History names them as the entries are: no "all".
DisorderItemManagerDB.keepOut = { items = {}, subclasses = { ["7:5"] = true } }
assert(Plain(select(1, ns.Settings.UI.KeepOutLabel({ kind = "subclass", key = "7:5" }))) == "Trade Goods/Cloth", "the held-out name")
-- A locked item is red here too, once the game says so.
reagentBag[1].isLocked = true
VB.lockWatch.scripts.OnEvent(VB.lockWatch, "ITEM_LOCK_CHANGED", 5, 1)
RunTimers()
assert(HoldSlot(2450).lock.shown, "a locked item in Profession Bags isn't red")
reagentBag[1].isLocked = nil
-- Fill Profession Bags, in the header: off and back on (it used to save "off" either way).
assert(Plain(HP.fill.label.text) == "Fill Profession Bags" and HP.fill.checked, "the fill switch")
HP.fill.checked = false
HP.fill.scripts.OnClick(HP.fill)
assert(DisorderItemManagerDB.fillSpecialBags == false, "unticking didn't turn filling off")
HP.fill.checked = true
HP.fill.scripts.OnClick(HP.fill)
assert(DisorderItemManagerDB.fillSpecialBags == nil, "ticking didn't turn filling back on")
S.Refresh()
assert(HP.fill.checked, "the box shows unticked after turning filling on")
-- Leaving the section ends a drag and closes the menu.
HoldDrag(HoldSlot(2770) or HoldSlot(2450), "list")
S.Open("Order")
assert(not VB.menu.shown and not HP.listBox.lit, "leaving Profession Bags left its menu open")
DisorderItemManagerDB.keepOut, reagentBag = nil, nil
print("profession bags section OK")

-- The Debug group exists only with the debug addon: without it, its sections fall back to Ordering.
S.Open("Files")
assert(S.currentTab == "Order", "a Debug section opened without the debug addon")
-- The debug addon's sections, when its repo is checked out beside this one (../disorder-itemmanager-debug, or
-- DISORDER_DEBUG).
local DEBUG = (os.getenv("DISORDER_DEBUG") or "../disorder-itemmanager-debug") .. "/"
local debugToc = io.open(DEBUG .. "Disorder_ItemManager_Debug.toc")
if debugToc then
	debugToc:close()
	-- Installing the debug addon (the window's already built: its group joins it). It loads after the Item Manager, works
	-- on it through DisorderItemManager, and on its first load moves the debug data out of the Item Manager's save.
	DisorderItemManager = ns
	DisorderItemManagerDB.sortTrace, DisorderItemManagerDB.lastScan = { "1.00 start auto" }, { rows = {} }
	DisorderItemManagerDB.swapLanes = { hurry = 3 }
	local D = {}
	for _, file in ipairs({ "Debug.lua", "Bench.lua", "SlotProbe.lua" }) do
		assert(loadfile(DEBUG .. file))("Disorder_ItemManager_Debug", D)
	end
	DisorderItemManagerDebugDB = nil
	D.loader.scripts.OnEvent(D.loader, "ADDON_LOADED", "Disorder_ItemManager_Debug")
	local DDB = DisorderItemManagerDebugDB
	assert(DDB and DDB.sortTrace and DDB.sortTrace[1] == "1.00 start auto" and DDB.lastScan,
		"the debug data didn't move into the debug addon's save")
	assert(DisorderItemManagerDB.sortTrace == nil and DisorderItemManagerDB.lastScan == nil
		and DisorderItemManagerDB.swapLanes == nil, "debug data left in the Item Manager's save")
	assert(ns.Sort.testLanes and ns.Sort.testLanes.hurry == 3, "the saved test lanes weren't applied")
	DDB.swapLanes, ns.Sort.testLanes = nil, nil
	ns.SortTrace("a line")
	assert(DDB.sortTrace[2]:find("a line$"), "the trace didn't record into the debug addon's save")
	print("debug addon install OK")

	-- Debug > Tools: the old /sed commands as buttons.
	S.Open("Tools")
	assert(S.currentTab == "Tools", "Tools didn't open with the debug addon")
	local printed = {}
	local realPrint = ns.Print
	ns.Print = function(msg) printed[#printed + 1] = msg end
	for _, f in ipairs(allFrames) do
		if f.text == "Auto-sort status" then Click(f) end
		if f.text == "Cancel sort" then Click(f) end
	end
	ns.Print = realPrint
	assert(printed[1] == "auto-sort: sort pending. Blocked by: bags are open." and ns.cancelled,
		"the Tools buttons didn't run status and cancel: " .. tostring(printed[1]))
	-- Swap lanes per kind of sort: typing a number sets that kind's lanes, kept to 1-10; the switch sets one per frame.
	local lanePage
	for _, f in ipairs(allFrames) do
		if f.lanes then lanePage = f end
	end
	assert(lanePage and lanePage.lanes.hurry and lanePage.lanes.auto and lanePage.onePerFrame,
		"Tools has no swap lanes boxes or switch")
	assert(not lanePage.lanes.edit and not lanePage.lanes.button, "Tools still lists edit or button sorts")
	local hurryBox = lanePage.lanes.hurry
	hurryBox.text = "4"
	hurryBox.scripts.OnEditFocusLost(hurryBox)
	assert(ns.Sort.testLanes.hurry == 4 and not ns.Sort.testLanes.auto and DDB.swapLanes.hurry == 4,
		"the bags-opened box didn't set its lanes")
	hurryBox.text = "40"
	hurryBox.scripts.OnEditFocusLost(hurryBox)
	assert(ns.Sort.testLanes.hurry == 10 and hurryBox.text == "10", "lanes weren't kept to 10 at most")
	hurryBox.text = "6"
	hurryBox.scripts.OnEditFocusLost(hurryBox)
	assert(DDB.swapLanes == nil and ns.Sort.testLanes == nil, "the players' number didn't clear the test lanes")
	lanePage.onePerFrame.checked = false
	lanePage.onePerFrame.scripts.OnClick(lanePage.onePerFrame)
	assert(DDB.onePerFrame == false and ns.Sort.testOnePerFrame == false, "the one-per-frame switch didn't stick")
	DDB.onePerFrame, ns.Sort.testOnePerFrame = nil, nil
	print("tools section OK")

	-- Debug > Files: the version, a summary, and each expected file loaded or missing (Missing.lua here).
	S.Open("Files")
	assert(S.currentTab == "Files", "Files section didn't open with the debug addon")
	local seen = {}
	for _, t in ipairs(allTexts) do
		if type(t.text) == "string" then seen[#seen + 1] = Plain(t.text) end
	end
	local function Has(pattern)
		for _, line in ipairs(seen) do if line:find(pattern) then return true end end
	end
	assert(Has("^Version in the %.toc: 0%.17%.1$"), "no version line")
	assert(Has("^1 of 5 files missing%.$"), "no missing summary")
	assert(Has("^Missing%.lua   missing$") and Has("^Ordering%.lua   loaded$"), "file lines wrong")
	-- The debug addon's red overlay on the real bags is gone (2026-12-03): Items shows locked items for everyone.
	assert(not D.lockWatch and not D.RefreshLockMarks, "the debug addon still has its red overlay")
	print("files section OK")
	-- Debug > Tools > Tooltip probe (2026-12-04, for Custom rules): every item ID in the bags once, both ways, timed,
	-- with the lines; again at 2 and 10 seconds. An item with a use spell whose "Use:" line hasn't loaded gets its
	-- spell's data asked for, and arrives by the third pass here.
	GetBuildInfo = function() return "1.16.1", "123", "Dec 1 2026", 11601 end
	debugprofilestop = debugprofilestop or function() return os.clock() * 1000 end
	local spellLoaded, requested = false, {}
	C_TooltipInfo = { GetItemByID = function(id)
		local lines = { { leftText = "item" .. id } }
		if id ~= HS or spellLoaded then
			lines[2] = { leftText = "Use: Restores 61 health", rightText = "" }
		end
		return { lines = lines }
	end }
	C_Item.GetItemSpell = function(id) if id == HS then return "Hearthstone", 8690 end end
	C_Spell = { GetSpellDescription = function() return spellLoaded and "Returns you home." or "" end,
		IsSpellDataCached = function() return spellLoaded end,
		RequestLoadSpellData = function(spellID) requested[#requested + 1] = spellID end }
	D.TooltipProbe()
	local probe = DDB.tooltipProbe
	local distinct = {}
	for _, it in ipairs(contents) do if it then distinct[it.itemID] = true end end
	local nDistinct = 0
	for _ in pairs(distinct) do nDistinct = nDistinct + 1 end
	assert(probe and probe.hasTooltipInfo and probe.build == "1.16.1" and probe.count == nDistinct
		and probe.hasItemSpell and probe.hasRequestSpell, "the probe's summary: " .. tostring(probe and probe.count))
	local first
	for _, row in ipairs(probe.first.items) do
		if row.id ~= HS then first = first or row end
	end
	assert(first.info[2] == "Use: Restores 61 health" and first.name and type(first.tip) == "table" and first.infoMs,
		"the probe's first item")
	assert(probe.first.noUse == 1 and #probe.requested == 1 and requested[1] == 8690, "the missing Use line not asked for")
	assert(not probe.second, "the second pass ran at once")
	spellLoaded = true
	RunTimers()
	assert(probe.second and #probe.second.items == nDistinct and probe.second.items[1].info
		and not probe.second.items[1].tip, "the second pass's lines")
	assert(probe.third and probe.third.noUse == 0, "no third pass, or the Use line still missing")
	C_TooltipInfo, C_Spell, C_Item.GetItemSpell = nil, nil, nil
	print("tooltip probe OK")
	-- Debug > Tools > Slot probe (2026-12-11, for REDESIGN.md's next idea): after Blizzard lays the Combined Backpack
	-- out, its buttons are laid out again in reverse, no item moved; switched off, Blizzard's order comes back.
	local laid
	AnchorUtil = { GridLayout = function(list)
		laid = {}
		for i, b in ipairs(list) do
			b.at, laid[i] = i, b.bag .. "/" .. b.slot
		end
	end }
	local function ProbeButton(bag, slot)
		return { bag = bag, slot = slot, GetBagID = function(b) return b.bag end, GetID = function(b) return b.slot end,
			IsShown = function() return true end, GetPoint = function(b) return "BOTTOMRIGHT", nil, nil, b.at, 0 end }
	end
	local realCombined, realHook, realPrint2 = ContainerFrameCombinedBags, hooksecurefunc, ns.Print
	local combined = { shown = true, Items = { ProbeButton(1, 2), ProbeButton(1, 1), ProbeButton(0, 2), ProbeButton(0, 1) },
		IsVisible = function(f) return f.shown end, GetInitialItemAnchor = function() end,
		GetAnchorLayout = function() end }
	function combined:UpdateItemLayout() AnchorUtil.GridLayout(self.Items) end -- Blizzard's: highest bag and slot first
	ContainerFrameCombinedBags = combined
	hooksecurefunc = function(t, name, fn)
		local orig = t[name]
		t[name] = function(...) orig(...) fn(...) end
	end
	ns.Print = function() end
	local switch = lanePage.slotProbe
	assert(switch, "Tools has no Slot probe switch")
	switch:SetChecked(true)
	switch.scripts.OnClick(switch)
	local REVERSED, BLIZZARD = "0/1 0/2 1/1 1/2", "1/2 1/1 0/2 0/1"
	assert(DDB.slotProbe.on and laid and table.concat(laid, " ") == REVERSED,
		"the probe didn't reverse the open bag: " .. tostring(laid and table.concat(laid, " ")))
	laid = nil
	combined:UpdateItemLayout() -- the bags opened again
	assert(laid and table.concat(laid, " ") == REVERSED, "the probe didn't follow Blizzard's next layout")
	assert(DDB.slotProbe.log[2] and DDB.slotProbe.log[2]:find("layout: 4 buttons reversed", 1, true),
		"the probe didn't log the layout: " .. tostring(DDB.slotProbe.log[2]))
	switch:SetChecked(false)
	switch.scripts.OnClick(switch)
	assert(not DDB.slotProbe.on and table.concat(laid, " ") == BLIZZARD, "switching off didn't put Blizzard's order back")
	-- In Disorder's order: each place gets the button of the slot whose item Sort.Preview puts there, the empty places
	-- the empty slots' buttons; GridLayout fills from the bottom right, so it gets the list from the last place back.
	-- Here 1/2 is empty, and the preview puts 1/1's item first, then 0/1's, then a gap, then 0/2's.
	local realPreview = ns.Sort.Preview
	local places = { { bag = 0, slot = 1 }, { bag = 0, slot = 2 }, { bag = 1, slot = 1 }, { bag = 1, slot = 2 } }
	ns.Sort.Preview = function()
		return { { bag = 1, slot = 1 }, { bag = 0, slot = 1 }, nil, { bag = 0, slot = 2 } }, 4, places
	end
	local orderSwitch = lanePage.slotProbeOrder
	assert(orderSwitch, "Tools has no switch for Disorder's order")
	orderSwitch:SetChecked(true)
	orderSwitch.scripts.OnClick(orderSwitch)
	assert(DDB.slotProbe.mode == "disorder", "the mode wasn't saved")
	switch:SetChecked(true)
	switch.scripts.OnClick(switch)
	assert(laid and table.concat(laid, " ") == "0/2 1/2 0/1 1/1",
		"not laid out in Disorder's order: " .. tostring(laid and table.concat(laid, " ")))
	assert(DDB.slotProbe.log[#DDB.slotProbe.log]:find("in Disorder's order, 4 places, 0 not normal bags", 1, true),
		"the log doesn't say Disorder's order: " .. tostring(DDB.slotProbe.log[#DDB.slotProbe.log]))
	orderSwitch:SetChecked(false)
	orderSwitch.scripts.OnClick(orderSwitch)
	assert(table.concat(laid, " ") == REVERSED, "switching the mode back didn't reverse the open bag")
	switch:SetChecked(false)
	switch.scripts.OnClick(switch)
	ns.Sort.Preview = realPreview
	ContainerFrameCombinedBags, hooksecurefunc, ns.Print, AnchorUtil = realCombined, realHook, realPrint2, nil
	print("slot probe OK")
	-- Debug > Tools > Pause auto-sort: sets AutoSort.testPaused, kept in the debug save; off, a sort is made pending.
	local pause = lanePage.pauseAutoSort
	assert(pause, "Tools has no Pause auto-sort switch")
	local resumed = 0
	local realResume = ns.AutoSort.Resume
	ns.AutoSort.Resume = function() resumed = resumed + 1 end
	pause:SetChecked(true)
	pause.scripts.OnClick(pause)
	assert(ns.AutoSort.testPaused and DDB.pauseAutoSort, "Pause auto-sort didn't pause it")
	pause:SetChecked(false)
	pause.scripts.OnClick(pause)
	assert(not ns.AutoSort.testPaused and not DDB.pauseAutoSort and resumed == 1, "unpausing didn't make a sort pending")
	ns.AutoSort.Resume = realResume
	print("pause auto-sort OK")
	-- Debug: the copy box (WoW can't write the clipboard): shows the text, ready for Ctrl+C.
	D.Bench.ShowCopyBox("Auto sort at 09:42:45: 12 moves")
	assert(DisorderItemManagerCopy and DisorderItemManagerCopy.shown and DisorderItemManagerCopy.box.text == "Auto sort at 09:42:45: 12 moves",
		"the copy box didn't show the text")
	DisorderItemManagerCopy:Hide()
	print("copy box OK")
else
	print("debug addon sections: skipped (not found at " .. DEBUG .. ")")
end
