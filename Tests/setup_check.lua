-- Clicks through the addon against mocked frames (no game needed): the order and its edits, undo, profiles, the bag
-- panel's views (sorting, settings, profiles) and the palette, the bag view, category borders and the game's quest borders.
-- It checks the logic and that nothing errors, not how anything looks.
-- Run: lua Tests/setup_check.lua (from the addon folder).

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
function Methods.SetHitRectInsets(o, l, r, t, b) o.hitInsets = { l, r, t, b } end
function Methods.IsShown(o) return o.shown end
function Methods.IsVisible(o) return o.shown end
function Methods.SetText(o, t) o.text = t end
function Methods.SetAtlas(o, a) o.atlas = a end
function Methods.GetText(o) return o.text end
function Methods.SetScript(o, n, f) o.scripts[n] = f end
function Methods.GetScript(o, n) return o.scripts[n] end
function Methods.HookScript(o, n, f)
	local was = o.scripts[n]
	o.scripts[n] = was and function(...) was(...) f(...) end or f
end
local allTexts = {}
function Methods.CreateFontString() local t = NewObj() allTexts[#allTexts + 1] = t return t end
function Methods.CreateTexture() return NewObj() end
-- The game's lines (the 45 degree corners): their two ends kept.
function Methods.CreateLine()
	local l = NewObj()
	l.SetStartPoint = function(o, p, x, y) o.from = { p, x, y } end
	l.SetEndPoint = function(o, p, x, y) o.to = { p, x, y } end
	l.SetThickness = function(o, t) o.thick = t end
	return l
end
function Methods.GetStringHeight() return 12 end
function Methods.GetStringWidth() return 50 end
function Methods.GetTextWidth(o) return #o.text * 6 end -- a button's label: wider with more letters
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
function Methods.GetTexture(o) return o.texture end
-- A texture's alpha is one value in the game: SetVertexColor's alpha and SetAlpha both set it.
function Methods.SetVertexColor(o, r, g, b, a) o.vertex, o.tint, o.alpha = r, { r, g, b, a }, a or 1 end
function Methods.SetDesaturated(o, on) o.desaturated = on end
function Methods.GetHighlightTexture(o) o.glow = o.glow or NewObj() return o.glow end
function Methods.SetAlpha(o, a) o.alpha = a end
function Methods.SetSize(o, w, h) o.width, o.height = w, h end
function Methods.SetHeight(o, h) o.height = h end
function Methods.SetBackdrop(o, b) o.backdrop = b end
function Methods.SetTexCoord(o, a, b, c, d) o.coords = { a, b, c, d } end
function Methods.SetWidth(o, w) o.width = w end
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
-- Text without colour codes (Our nouns and button names are coloured).
local function Plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Click(o) assert(o.enabled, "clicked a disabled button: " .. tostring(o.text)) o.scripts.OnClick(o, "LeftButton") end

local allFrames = {}
function Methods.GetParent(o) return o.parent end
function CreateFrame(_, name, parent, template)
	local o = NewObj(name)
	o.parent, o.template = parent, template
	if template == "UIPanelScrollFrameTemplate" then o.ScrollBar = NewObj() end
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
local bagsClosed = 0 -- the panel leaves the real bags alone
CloseAllBags = function() bagsClosed = bagsClosed + 1 end
tinsert, date, unpack = table.insert, os.date, table.unpack
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
InCombatLockdown = function() return false end
local function EmptyCursor() end -- nothing held on the cursor
GetCursorInfo, ClearCursor = EmptyCursor, EmptyCursor
-- The pointer and the mouse button, until a test moves them (the panel's drags set their own).
GetCursorPosition = function() return 0, 0 end
IsMouseButtonDown = function() return false end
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
	ReadSlot = function(_, slot) return contents[slot] or nil end,
	Icon = function(bag) return "bag icon " .. bag end,
}
-- Sorts started: none may start from the window (auto-sort is the only sort, and it waits for the window to close).
local sorts = 0
ns.Sort = { Start = function() sorts = sorts + 1 end, Cancel = function() ns.cancelled = true end,
	IsRunning = function() return false end, Watch = function() end }
-- The bag's layout: the bags as they are, in place of BagView.Arrange (set once BagView.lua is loaded, below).
local function ArrangeAsTheBagsAre()
	local out = {}
	for i, slot in ipairs(ns.Bags.Read()) do
		if slot.zone == "main" then out[i] = slot.item end -- with their bag and slot, as the real one
	end
	return out, #contents, ns.Bags.Read()
end
-- Auto-sort is told when the window opens and closes.
local windowOpened, windowClosed, mergeResumed = 0, 0, 0
ns.AutoSort = { Resume = function() mergeResumed = mergeResumed + 1 end, Delay = function() return 1.1 end,
	MergeOn = function() return DisorderItemManagerDB.mergeStacks ~= false end,
	Blockers = function() return { "bags are open" } end, IsPending = function() return true end,
	WindowOpened = function() windowOpened = windowOpened + 1 end,
	WindowClosed = function() windowClosed = windowClosed + 1 end }
C_AddOns = {}
-- (Our file list, as it would be with one file missing.)
ns.FILES = { "Core/Text.lua", "Order/Rules.lua", "UI/Look.lua", "Panel/Entries.lua", "Missing.lua" }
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

-- Tooltips for custom rules: the name, then "Use: ..." for a consumable, "Crafting Reagent" for a reagent.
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
date = date or os.date
for _, file in ipairs({ "Core/Errors.lua", "Core/Trace.lua", "Core/Text.lua", "Order/Custom.lua", "Order/Rules.lua", "Order/Names.lua", "Order/Place.lua", "Order/Undo.lua",
	"Order/Profiles.lua", "UI/Look.lua", "UI/PressDrag.lua", "UI/Tooltip.lua", "UI/Pages.lua", "Panel/Entries.lua", "Panel/List.lua", "View/Borders/Groups.lua", "View/Borders/Shape.lua", "View/Borders/Colours.lua", "View/Borders/Kit.lua", "View/Borders/Looks.lua",
	"View/Looks/Glow.lua", "View/Looks/Glass.lua", "View/Looks/BorderedGlass.lua", "View/Looks/Tray.lua",
	"View/Effects/Brighten.lua", "View/Effects/Breathe.lua", "View/Effects/Glint.lua",
	"Panel/Adding/Popup.lua",
	"Panel/Adding/Choices.lua", "Panel/Adding/Menu.lua", "Panel/Adding/CustomEditor.lua", "Panel/Options.lua", "Panel/SortButton.lua", "View/Display.lua", "View/QuestBorders.lua", "View/NewItems.lua", "View/BagBorders.lua",
	"View/BagView.lua", "View/BagLive.lua", "View/Motion.lua", "Panel/DragCopy.lua", "Panel/Carry.lua",
	"Panel/SortingView.lua", "Panel/BagPanel.lua", "Panel/Palette.lua",
	"Panel/Profiles/CharacterIcons.lua", "Panel/Profiles/Preview.lua", "Panel/Profiles/ProfilesView.lua" }) do
	assert(loadfile(file))("Disorder_ItemManager", ns)
end
ns.BagView.Arrange = ArrangeAsTheBagsAre
DisorderItemManagerDB = {}
ns.Rules.Init()
local W = ns.Rules
local S, U, P = ns.Profiles, ns.Undo, ns.Place
-- ns.Safe (Errors.lua): pcall's answers, and what it catches kept, newest first, the same one counted, at most 20.
do
	local ok, a, b = ns.Safe(function(x, y) return x + y, x * y end, 2, 3)
	assert(ok and a == 5 and b == 6, "ns.Safe didn't pass on the arguments and results")
	local bad, err = ns.Safe(function() error("first", 0) end)
	assert(bad == false and err == "first", "ns.Safe didn't hand back the error as pcall does")
	ns.Safe(function() error("first", 0) end)
	for i = 1, 25 do
		ns.Safe(function() error("many " .. i, 0) end)
	end
	local kept = ns.Errors()
	assert(#kept == 20 and kept[1].message == "many 25" and kept[20].message == "many 6",
		"ns.Safe didn't keep the newest 20, newest first")
	ns.Safe(function() error("many 10", 0) end)
	assert(#kept == 20 and kept[1].message == "many 10" and kept[1].count == 2, "the same error again wasn't counted")
	ns.ClearErrors()
	assert(#ns.Errors() == 0, "ClearErrors left errors")
end
-- A look from outside the addon, as a drop-in file or addon would add one (Borders/Looks.lua): it must show up
-- in the settings and draw on the bag.
local stripesDrawn = {}
local stripes = { id = "stripes", name = "Stripes", blurb = "Stripes stripes them.", order = 30 }
function stripes.Make(frame)
	local p = {}
	for k = 1, 4 do p[k] = frame:CreateTexture() end
	return p
end
function stripes.Hide(p) for k = 1, 4 do p[k]:Hide() end end
function stripes.Draw(p, shape, c, how)
	stripesDrawn[#stripesDrawn + 1] = how.lit
	for k = 1, 4 do
		p[k]:SetColorTexture(c[1], c[2], c[3], 1)
		p[k]:SetShown(shape.edge[k])
	end
end
ns.Borders.AddLook(stripes)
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
local function Weight(it) return (P.Resolve(it)) end

-- The settings' Merge partial stacks, on by default; off saves mergeStacks = false, on clears it and makes a merge
-- pending.
local function TextObj(text)
	for _, t in ipairs(allTexts) do if t.text == text and t.shown then return t end end
end
-- Built on its own page, as the bag panel's settings view builds it.
local optionsPage = NewObj()
ns.Options.Build(optionsPage)
ns.Options.RefreshPage(optionsPage)
local merge = optionsPage.merge
assert(merge and merge:GetChecked() and ns.AutoSort.MergeOn(), "Merge partial stacks isn't on by default")
local resumedBefore = mergeResumed
merge:SetChecked(false)
merge.scripts.OnClick(merge)
assert(DisorderItemManagerDB.mergeStacks == false and not ns.AutoSort.MergeOn(), "switching merging off didn't save")
merge:SetChecked(true)
merge.scripts.OnClick(merge)
assert(DisorderItemManagerDB.mergeStacks == nil and ns.AutoSort.MergeOn() and mergeResumed == resumedBefore + 1,
	"switching merging on didn't clear the setting or make a merge pending")
-- The looks: a grid, a row per look after off, a radio button at rest (always) and one for the group pointed at
-- (hover). One per column: picking one puts the rest out; picked again it stays; off for none. Each saves and redoes
-- the open bag's borders.
do
	local OFF = ns.L("LookNone")
	local always, hover = optionsPage.lookAlways, optionsPage.lookHover
	for _, name in ipairs({ OFF, "Glow", "Glass", "Bordered glass", "Tray" }) do
		assert(always and always[name] and hover and hover[name], "the looks' grid has no row for " .. name)
		assert(always[name].template == "UIRadioButtonTemplate" and hover[name].template == "UIRadioButtonTemplate",
			"the looks' grid isn't radio buttons: " .. name)
	end
	assert(not always.Frame, "the looks' grid has an old look")
	local function On(col)
		local list = {}
		for _, name in ipairs({ OFF, "Glow", "Glass", "Bordered glass", "Tray" }) do
			if col[name] and col[name]:GetChecked() then list[#list + 1] = name end
		end
		return table.concat(list, " ")
	end
	assert(On(always) == OFF and On(hover) == OFF and not ns.Display.ShowBorders(), "a look is on by default")
	local realRefreshBorders, redone = ns.BagBorders.Refresh, 0
	ns.BagBorders.Refresh = function() redone = redone + 1 end
	local function Pick(col, name)
		col[name]:SetChecked(not col[name]:GetChecked()) -- what a click does to a check button
		col[name].scripts.OnClick(col[name])
	end
	Pick(always, "Glow")
	assert(DisorderItemManagerDB.categoryBorders == "glow" and ns.Display.BorderStyle() == "glow"
		and On(always) == "Glow" and On(hover) == OFF, "Glow at rest not saved, or not the only one: " .. On(always))
	Pick(always, "Bordered glass")
	assert(DisorderItemManagerDB.categoryBorders == "glass" and On(always) == "Bordered glass",
		"Bordered glass at rest not saved, or Glow still on: " .. On(always))
	Pick(always, "Bordered glass") -- picked again: stays
	assert(DisorderItemManagerDB.categoryBorders == "glass" and On(always) == "Bordered glass",
		"Bordered glass picked again went off: " .. On(always))
	Pick(always, "Glass") -- the pane alone, saved apart from the bordered one
	assert(DisorderItemManagerDB.categoryBorders == "pane" and On(always) == "Glass", "Glass not saved: " .. On(always))
	Pick(hover, "Bordered glass") -- the other column: its own look, the one at rest kept
	assert(DisorderItemManagerDB.hoverLook == "glass" and ns.Display.HoverLook() == "glass"
		and DisorderItemManagerDB.categoryBorders == "pane" and On(always) == "Glass" and On(hover) == "Bordered glass",
		"a hover look not saved, or it moved the one at rest")
	assert(ns.Display.BorderShow() == "always" and ns.Display.LitStyle() == "glass", "the hover look isn't the lit one")
	Pick(always, OFF) -- none at rest, the hover look alone
	assert(DisorderItemManagerDB.categoryBorders == nil and On(always) == OFF and ns.Display.BorderShow() == "hover",
		"off at rest didn't leave the borders on hover only")
	Pick(hover, OFF)
	assert(DisorderItemManagerDB.hoverLook == nil and On(hover) == OFF and not ns.Display.ShowBorders(),
		"off on hover not saved")
	assert(redone == 7, "the bag's borders weren't redone on each pick: " .. redone)
	-- The rows in the looks' order, one from outside among them. One saved but not installed any more is none.
	assert(always.Stripes and hover.Stripes, "a look added from outside isn't in the grid")
	local made = {}
	for i, f in ipairs(allFrames) do made[f] = i end
	assert(made[always[OFF]] < made[always.Glow] and made[always.Glow] < made[always.Glass]
		and made[always.Glass] < made[always["Bordered glass"]]
		and made[always["Bordered glass"]] < made[always.Tray] and made[always["Bordered glass"]] < made[always.Stripes],
		"the looks aren't in their order")
	Pick(always, "Stripes")
	assert(DisorderItemManagerDB.categoryBorders == "stripes" and ns.Display.BorderStyle() == "stripes",
		"a look from outside not saved")
	DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.hoverLook = "neon", "neon"
	assert(ns.Display.BorderStyle() == nil and ns.Display.HoverLook() == nil and not ns.Display.ShowBorders(),
		"a look not installed isn't none")
	-- The effects: a grid too, a row per effect, a box for each of its lists (on the group pointed at; now and then on
	-- one group of the resting bag); any number ticked. Brighten is ticked on hover by default (saved nil); idles
	-- start with none. Each saves a fresh set: profiles may hold the old one.
	DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.hoverLook = nil, nil
	ns.Options.RefreshPage(optionsPage)
	local eh, ei = optionsPage.effectHover, optionsPage.effectIdle
	for _, name in ipairs({ "Brighten", "Breathe", "Glint" }) do
		assert(eh and eh[name] and ei and ei[name], "the effects' grid has no boxes for " .. name)
		assert(eh[name].template == "UICheckButtonTemplate", "the effects' grid isn't checkboxes: " .. name)
	end
	assert(made[eh.Brighten] < made[eh.Breathe] and made[eh.Breathe] < made[eh.Glint], "the effects' order")
	assert(made[ei.Brighten] < made[eh.Brighten], "the effects' columns aren't idle, then hover")
	local function Ticked(col)
		local list = {}
		for _, name in ipairs({ "Brighten", "Breathe", "Glint" }) do
			if col[name]:GetChecked() then list[#list + 1] = name end
		end
		return table.concat(list, " ")
	end
	assert(Ticked(eh) == "Brighten" and Ticked(ei) == "" and ns.Display.LitBrighter(),
		"the effects aren't brighten on hover, nothing idle, by default: " .. Ticked(eh) .. " / " .. Ticked(ei))
	redone = 0
	Pick(eh, "Glint")
	local first = DisorderItemManagerDB.hoverEffects
	assert(first and first.brighten and first.glint and Ticked(eh) == "Brighten Glint",
		"a second hover effect didn't add to the first: " .. Ticked(eh))
	Pick(eh, "Brighten")
	local now = DisorderItemManagerDB.hoverEffects
	assert(now ~= first and first.brighten and not now.brighten
		and Ticked(eh) == "Glint" and not ns.Display.LitBrighter(), "unticking brighten: changed in place, or still bright")
	Pick(eh, "Glint")
	assert(next(DisorderItemManagerDB.hoverEffects) == nil and Ticked(eh) == "", "no hover effect not kept as none")
	Pick(eh, "Brighten")
	assert(DisorderItemManagerDB.hoverEffects == nil and Ticked(eh) == "Brighten", "brighten alone not the default (nil)")
	Pick(ei, "Glint")
	Pick(ei, "Breathe")
	assert(DisorderItemManagerDB.idleEffects.glint and DisorderItemManagerDB.idleEffects.breathe
		and Ticked(ei) == "Breathe Glint" and Ticked(eh) == "Brighten", "idle effects not saved, or mixed with hovers")
	Pick(ei, "Glint")
	Pick(ei, "Breathe")
	assert(DisorderItemManagerDB.idleEffects == nil, "no idle effect leaves a setting saved")
	assert(redone == 8, "the bag's borders weren't redone on each effect tick: " .. redone)
	ns.BagBorders.Refresh = realRefreshBorders
	realRefreshBorders() -- no layout yet: nothing to draw, no error
end
-- The game's highlights, a section of their own, every box on by default; switched off saves false, on again clears
-- it. Each redoes the bag. The addon's new-item glow sits under the game's, greyed out while the game's shows, and
-- keeps its own setting meanwhile.
assert(TextObj(ns.L("GameHighlights")), "no heading over the game's highlights")
local hideGameQuest, hideGameNew, newItemGlow = optionsPage.hideGameQuest, optionsPage.hideGameNew, optionsPage.newItemGlow
assert(hideGameQuest and hideGameNew and newItemGlow, "a box of the game's highlights is missing")
assert(hideGameQuest:GetChecked() and hideGameNew:GetChecked() and newItemGlow:GetChecked() and newItemGlow:IsEnabled(),
	"the game's highlights aren't all on by default")
assert(newItemGlow.label.text == ns.L("NewItemGlow"):format(ns.L("AddonName")), "the new-item glow's label")
local realRefresh, refreshed = ns.QuestBorders.Refresh, 0
local realNewRefresh, newRefreshed = ns.NewItems.Refresh, 0
ns.QuestBorders.Refresh = function() refreshed = refreshed + 1 end
ns.NewItems.Refresh = function() newRefreshed = newRefreshed + 1 end
local function Flip(check, on)
	check:SetChecked(on)
	check.scripts.OnClick(check)
end
Flip(hideGameQuest, false)
assert(DisorderItemManagerDB.hideGameQuestBorders == false and not ns.Display.HideGameQuest(),
	"showing the game's quest borders not saved")
Flip(hideGameQuest, true)
assert(DisorderItemManagerDB.hideGameQuestBorders == nil and ns.Display.HideGameQuest(),
	"hiding the game's quest borders not back to the default")
assert(refreshed == 2, "the bag's quest borders weren't redone on each switch")
Flip(hideGameNew, false)
assert(DisorderItemManagerDB.hideGameNewItems == false and not ns.Display.HideGameNew() and not ns.Display.NewItemGlow(),
	"showing the game's new-item glow not saved, or the addon's still on")
assert(not newItemGlow:IsEnabled() and newItemGlow:GetChecked(), "the addon's glow not greyed out, or its choice lost")
Flip(hideGameNew, true)
assert(newItemGlow:IsEnabled() and ns.Display.NewItemGlow(), "the addon's glow not back with the game's hidden")
Flip(newItemGlow, false)
assert(DisorderItemManagerDB.newItemGlow == false and not ns.Display.NewItemGlow() and ns.Display.HideGameNew(),
	"switching the addon's glow off not saved")
Flip(newItemGlow, true)
assert(DisorderItemManagerDB.newItemGlow == nil and DisorderItemManagerDB.hideGameNewItems == nil,
	"the new-item settings not back to their defaults")
assert(newRefreshed == 4, "the bag's new-item glow wasn't redone on each switch: " .. newRefreshed)
ns.QuestBorders.Refresh, ns.NewItems.Refresh = realRefresh, realNewRefresh
ns.NewItems.Refresh() -- no Combined Backpack buttons here: nothing to do, no error
realRefresh() -- no Combined Backpack buttons here: nothing to do, no error
for _, gone in ipairs({ "Timing", "Class Bags", "Wait after changes", "Smoothness" }) do
	assert(not TextObj(gone), "Options still shows " .. gone)
end
print("options section OK")

-- Category border colours (Borders/Colours.lua): random bags of runs, 10 across after a short top row. No two groups that touch
-- side by side or above and below share a colour, ever; corner to corner neither, unless that can't be done. Free
-- Space is sand, the first entry holding a quest rule gold, an entry of one item grey; the palette has none of those.
do
	local B = ns.Borders
	local special = { [ns.Look.SAND] = true, [B.GOLD] = true, [B.GREY] = true }
	for _, c in ipairs(B.PALETTE) do
		for sp in pairs(special) do
			assert(not (c[1] == sp[1] and c[2] == sp[2] and c[3] == sp[3]), "the palette has sand, gold or grey")
		end
	end
	local function Touch(groups, n, lead, corners, fn)
		for i = 1, n do
			local col = (i + lead - 1) % B.COLS
			if col < B.COLS - 1 and i + 1 <= n then fn(i, i + 1) end
			if i + B.COLS <= n then
				fn(i, i + B.COLS)
				if corners and col < B.COLS - 1 and i + B.COLS + 1 <= n then fn(i, i + B.COLS + 1) end
				if corners and col > 0 then fn(i, i + B.COLS - 1) end
			end
		end
	end
	math.randomseed(12)
	local cornersKept, bags = 0, 400
	for _ = 1, bags do
		local entries = { { rules = { { kind = "flag", key = "quest" }, { kind = "class", key = 12 } } },
			{ rules = { { kind = "item", key = 6948 } } } }
		local nEntries = math.random(3, 30)
		for k = 3, nEntries do
			entries[k] = { rules = { { kind = "subclass", key = "0:" .. k } } }
		end
		local n = math.random(16, 120)
		local lead = (B.COLS - n % B.COLS) % B.COLS
		local groups, i = {}, 1
		local order = {}
		for k = 1, nEntries do order[k] = k end
		for k = nEntries, 2, -1 do
			local j = math.random(k)
			order[k], order[j] = order[j], order[k]
		end
		local gapAt = math.random(0, nEntries)
		for k, e in ipairs(order) do
			local run = math.random(1, 12)
			for _ = 1, run do
				if i <= n then groups[i], i = e, i + 1 end
			end
			if k == gapAt then
				for _ = 1, math.random(0, 15) do
					if i <= n then groups[i], i = "gap", i + 1 end
				end
			end
		end
		while i <= n do groups[i], i = "gap", i + 1 end
		local colours = B.Colours(groups, n, lead, entries)
		for q = 1, n do
			local g = groups[q]
			assert(colours[g], "a group with no colour")
			if g == "gap" then assert(colours[g] == ns.Look.SAND, "Free Space isn't sand") end
			if g == 1 then assert(colours[g] == B.GOLD, "Quest Items isn't gold") end
			if g == 2 then assert(colours[g] == B.GREY, "one item isn't grey") end
		end
		Touch(groups, n, lead, false, function(a, b)
			local ga, gb = groups[a], groups[b]
			assert(ga == gb or special[colours[ga]] or colours[ga] ~= colours[gb],
				"two touching groups share a colour: " .. tostring(ga) .. ", " .. tostring(gb))
		end)
		local clash = false
		Touch(groups, n, lead, true, function(a, b)
			local ga, gb = groups[a], groups[b]
			if ga ~= gb and not special[colours[ga]] and colours[ga] == colours[gb] then clash = true end
		end)
		cornersKept = cornersKept + (clash and 0 or 1)
		-- Opened again as it was: the same colours.
		local again = B.Colours(groups, n, lead, entries)
		for g, c in pairs(colours) do
			assert(again[g] == c, "a group changed colour with nothing changed")
		end
	end
	assert(cornersKept == bags, ("corners kept apart in %d of %d bags"):format(cornersKept, bags))
	-- By place in the order: runs that don't clash take the palette in turn, round again after the
	-- last, Quest Items and a single item not counted; the bag's contents don't change an entry's colour.
	local entries = { { rules = { { kind = "subclass", key = "7:1" } } },
		{ rules = { { kind = "flag", key = "quest" }, { kind = "class", key = 12 } } },
		{ rules = { { kind = "item", key = 6948 } } } }
	for k = 4, 10 do entries[k] = { rules = { { kind = "subclass", key = "7:" .. k } } } end
	local cols = B.Colours({ 1, 4, 5 }, 3, 7, entries) -- three side by side: their own colours already differ
	assert(cols[1] == B.PALETTE[1] and cols[4] == B.PALETTE[2] and cols[5] == B.PALETTE[3],
		"not by place in the order")
	local spread = B.Colours({ 1, "gap", 4, "gap", 5, "gap", 6, "gap", 7, "gap", 8, "gap", 9, "gap", 10 }, 15, 5,
		entries)
	for q, g in ipairs({ 1, 4, 5, 6, 7, 8, 9 }) do
		assert(spread[g] == B.PALETTE[(q - 1) % #B.PALETTE + 1], "entry " .. g .. " not its own colour")
	end
	assert(spread[10] == B.PALETTE[2], "not round the palette again")
	-- A group keeps its colour when the bag changes elsewhere: one run of three, a long way from a new one.
	entries = {}
	for k = 1, 6 do entries[k] = { rules = { { kind = "subclass", key = "7:" .. k } } } end
	local groups = { 3, 3, 3, "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap",
		"gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", "gap", 4 }
	local before = B.Colours(groups, #groups, 9, entries)[3]
	groups[#groups + 1] = 5
	local lead = (B.COLS - #groups % B.COLS) % B.COLS
	assert(B.Colours(groups, #groups, lead, entries)[3] == before, "a group's colour changed for nothing near it")
	-- Shape: 10 across, no lead, two rows. Cells 1-3 are group a, 4-20 group b. Cell 4 (b) has a on its left and b
	-- below it and diagonally below left: an inner corner, so its left piece runs on down across the gap.
	local g = { "a", "a", "a" }
	for q = 4, 20 do g[q] = "b" end
	local function Sides(q)
		local e = B.Shape(g, 20, 0, q).edge
		return (e[1] and "T" or "") .. (e[2] and "R" or "") .. (e[3] and "B" or "") .. (e[4] and "L" or "")
	end
	assert(Sides(1) == "TBL" and Sides(2) == "TB" and Sides(3) == "TRB" and Sides(4) == "TL", "a run's sides: "
		.. Sides(1) .. " " .. Sides(2) .. " " .. Sides(3) .. " " .. Sides(4))
	assert(Sides(12) == "TB" and Sides(10) == "TR" and Sides(20) == "RB" and Sides(11) == "TBL",
		"the second run's sides: " .. Sides(12) .. " " .. Sides(10) .. " " .. Sides(20) .. " " .. Sides(11))
	-- Cell 4's top left is an outer corner: the corner piece, both sides stopping short of it. Its top carries straight
	-- on into cell 5's: across the gap. Its left meets cell 13's top at an inner corner (13 and 14 are b, under it):
	-- both run across the gap and the other's width.
	local G = B.Look("glow")
	local W = G.LINE_W
	local s4, s5, s13 = B.Shape(g, 20, 0, 4), B.Shape(g, 20, 0, 5), B.Shape(g, 20, 0, 13)
	assert(s4.kind[1][1] == "outer" and s4.kind[1][2] == "on" and s4.kind[4][2] == "inner" and s13.kind[1][2] == "inner",
		"the ends' kinds")
	-- The line sits LINE_OUT outside the icon, LINE_W wide. At the outer corner the two lines stop short of each other
	-- (touching only diagonally: rounded); straight on, they cross the gap once; at the inner corner each reaches the
	-- turning line's far side, no further: GAP - LINE_OUT past the slot.
	local at = G.LINE_OUT + W
	local function Ends(shape) return B.LineEnds(shape, W, at) end
	-- Corners at 45 degrees: both lines 3 short, a line joining them, from where the top
	-- stops to where the side does.
	local e4, e5, e13 = Ends(s4), Ends(s5), Ends(s13)
	assert(s4.corner[1] and e4[1][1] == at - 3 and e4[4][1] == at - 3, "45 degree corners' sides")
	do
		local f = NewObj()
		local lines = B.MakeCorners(f, 0)
		B.DrawCorners(lines, s4, W, at, ns.Look.SAND, 0.9)
		local l = lines[1]
		-- From where the top stops (3 in, mid-line) to where the side does, exactly: no pixel drawn twice.
		assert(l.shown and l.from[1] == "TOPLEFT" and l.from[2] == 3 - at and l.from[3] == -(W / 2 - at)
			and l.to[2] == W / 2 - at and l.to[3] == -(3 - at) and l.thick == W
			and not lines[2].shown, "the 45 degree piece: not at the outer corner, or not from the top's end to the side's")
	end
	assert(e4[1][2] == B.GAP and e5[1][1] == 0, "a straight run isn't bridged across the gap once")
	-- The glows: at an outer corner the top's runs into the corner as the side's does (they overlap: no seam).
	assert(G.Ends(s4, "glowTB")[1][1] == G.LINE_OUT and G.Ends(s4, "glowLR")[4][1] == G.LINE_OUT,
		"the glows don't both run into the outer corner")
	assert(e4[4][2] == B.GAP - G.LINE_OUT and e13[1][2] == B.GAP - G.LINE_OUT,
		"an inner corner's lines don't just meet")
	-- Drawing a slot in another look hides the pieces of the one before (Borders.Draw).
	local holder = B.MakeEdges(NewObj(), 0)
	local shape = B.Shape(g, 20, 0, 4)
	B.Draw(holder, shape, ns.Look.SAND, 0.9, "glow")
	local glowPieces = B.Pieces(holder)
	assert(glowPieces[1].shown and glowPieces.glow[1].shown, "glow didn't draw")
	-- Both looks draw the 45 degree pieces at outer corners.
	for _, look in ipairs({ "glow", "glass" }) do
		B.Draw(holder, shape, ns.Look.SAND, 0.9, look)
		local corner = B.Pieces(holder).corners[1]
		assert(corner.shown and corner.from, look .. ": no 45 degree piece")
	end
	B.Draw(holder, shape, ns.Look.SAND, 0.9, "glow")
	B.Draw(holder, shape, ns.Look.SAND, 0.9, "glass")
	local glassPieces, id = B.Pieces(holder)
	assert(id == "glass" and glassPieces.fill.shown, "glass didn't draw")
	for k = 1, 4 do
		assert(not glowPieces[k].shown and not glowPieces.glow[k].shown, "the look before still shows")
	end
	B.HideEdges(holder)
	assert(not glassPieces.fill.shown and not B.Pieces(holder), "hiding left the look showing")
	print("category border colours and shapes OK")
end

do
	debugprofilestop = debugprofilestop or function() return os.clock() * 1000 end -- the game's timer
	-- The bag view (BagView.lua): after Blizzard lays the Combined Backpack out, its buttons
	-- are laid out again in the addon's order, nothing moved. Each place gets the button of the slot whose item
	-- BagView.Arrange puts there, the empty places the empty slots' buttons; GridLayout fills from the bottom right, so it
	-- gets the list from the last place back. Here 1/2 is empty, and Arrange puts 1/1's item first, then 0/1's, then a
	-- gap, then 0/2's.
	local laid
	AnchorUtil = { GridLayout = function(list)
		laid = {}
		for i, b in ipairs(list) do
			b.at, laid[i] = i, b.bag .. "/" .. b.slot
		end
	end }
	local function ProbeButton(bag, slot)
		return { bag = bag, slot = slot, GetBagID = function(b) return b.bag end, GetID = function(b) return b.slot end,
			IsShown = function() return true end, GetPoint = function(b) return "BOTTOMRIGHT", nil, nil, b.at, 0 end,
			CreateTexture = function() return NewObj() end,
			HookScript = function(b, name, fn) b[name] = fn end,
			GetTop = function() return 0 end, GetLeft = function(b) return -(b.at or 0) end } -- one row, top left first
	end
	local realCombined, realHook, realArrange = ContainerFrameCombinedBags, hooksecurefunc, ns.BagView.Arrange
	local combined = { shown = true, Items = { ProbeButton(1, 2), ProbeButton(1, 1), ProbeButton(0, 2), ProbeButton(0, 1) },
		IsVisible = function(f) return f.shown end, GetInitialItemAnchor = function() end,
		GetAnchorLayout = function() end, HookScript = function(f, name, fn) -- chained, as the game's
			local before = f[name]
			f[name] = before and function(...) before(...) fn(...) end or fn
		end,
		IsShown = function(f) return f.shown end, GetEffectiveScale = function() return 1 end,
		GetBottom = function() return 100 end, GetLeft = function() return 900 end,
		GetWidth = function() return 430 end }
	-- Blizzard's: highest bag and slot first. Each call a frame later, unless sameFrame (its second call in an open).
	local sameFrame
	function combined:UpdateItemLayout()
		if not sameFrame then Wait(0.02) end
		AnchorUtil.GridLayout(self.Items)
	end
	ContainerFrameCombinedBags = combined
	hooksecurefunc = function(t, name, fn)
		local orig = t[name]
		t[name] = function(...) orig(...) fn(...) end
	end
	local places = { { bag = 0, slot = 1 }, { bag = 0, slot = 2 }, { bag = 1, slot = 1 }, { bag = 1, slot = 2 } }
	ns.BagView.Arrange = function()
		return { { bag = 1, slot = 1 }, { bag = 0, slot = 1 }, nil, { bag = 0, slot = 2 } }, 4, places
	end
	ns.BagView.Setup()
	combined:UpdateItemLayout() -- the bags open
	assert(laid and table.concat(laid, " ") == "0/2 1/2 0/1 1/1",
		"not laid out in Disorder's order: " .. tostring(laid and table.concat(laid, " ")))
	ns.BagView.Setup() -- a second call doesn't hook twice
	laid = nil
	combined:UpdateItemLayout()
	assert(laid and table.concat(laid, " ") == "0/2 1/2 0/1 1/1", "not laid out again")
	-- Blizzard lays out twice in one open, in the same frame: the second time the order is reused, not worked out
	-- again, and the buttons still end in the addon's order. Another frame, or other buttons: worked out afresh.
	local arranged, realArrangeMock = 0, ns.BagView.Arrange
	ns.BagView.Arrange = function(...) arranged = arranged + 1 return realArrangeMock(...) end
	combined:UpdateItemLayout() -- an open: the first call
	sameFrame = true
	combined:UpdateItemLayout() -- and the second
	assert(arranged == 1 and table.concat(laid, " ") == "0/2 1/2 0/1 1/1",
		"the second layout of an open was worked out again, or left in Blizzard's order")
	local fourth = table.remove(combined.Items) -- other buttons, the same frame
	combined:UpdateItemLayout()
	table.insert(combined.Items, fourth)
	assert(arranged == 2, "a layout of other buttons in the same frame was reused")
	sameFrame = false
	combined:UpdateItemLayout() -- the next open
	assert(arranged == 3 and table.concat(laid, " ") == "0/2 1/2 0/1 1/1", "the next open reused the last one")
	-- BagView.LayOutNow (for the bag customizer: laid out live): worked out afresh, even in the same frame.
	sameFrame = true
	ns.BagView.LayOutNow()
	assert(arranged == 4 and table.concat(laid, " ") == "0/2 1/2 0/1 1/1", "LayOutNow reused the last layout")
	sameFrame = false
	-- Kept in order while open (BagLive.lua): the bags settling after a change lay the open bag out again at once, and
	-- the panel follows. Not while the pointer is over the bag, an item is on the cursor, or in combat: then once, when
	-- that ends, however many changes came. A closed bag waits for its open.
	do
		local over, held, fighting = false, nil, false
		combined.IsMouseOver = function() return over end
		local realCursor, realCombat, realRefresh = GetCursorInfo, InCombatLockdown, ns.BagPanel.Refresh
		GetCursorInfo = function() return held end
		InCombatLockdown = function() return fighting end
		local refreshed = 0
		ns.BagPanel.Refresh = function() refreshed = refreshed + 1 end
		timers = {}
		local function Settle() ns.BagLive.OnBagUpdateDelayed() end
		local function Tick()
			assert(#timers == 1, "waiting without looking again, or looking twice: " .. #timers)
			table.remove(timers, 1)()
		end
		local before = arranged
		Settle()
		assert(arranged == before + 1 and refreshed == 1 and #timers == 0,
			"a change didn't lay the open bag out, or the panel didn't follow")
		for _, case in ipairs({ { "the pointer over the bag", function(on) over = on end },
			{ "an item on the cursor", function(on) held = on and "item" or nil end },
			{ "combat", function(on) fighting = on end } }) do
			local name, Set = case[1], case[2]
			before, refreshed = arranged, 0
			Set(true)
			Settle()
			Settle() -- a second change while waiting
			Tick()
			assert(arranged == before and refreshed == 0 and ns.BagLive.Waiting(), "laid out with " .. name)
			Set(false)
			Tick()
			assert(arranged == before + 1 and refreshed == 1 and #timers == 0 and not ns.BagLive.Waiting(),
				"not laid out once after " .. name)
		end
		-- The bag closed while waiting: dropped (it's laid out when it opens); a change with it closed does nothing.
		over = true
		Settle()
		combined.shown = false
		before = arranged
		Tick()
		assert(arranged == before and #timers == 0 and not ns.BagLive.Waiting(), "a closed bag still waited")
		Settle()
		assert(arranged == before and #timers == 0, "a closed bag was laid out")
		combined.shown, over = true, false
		-- Right after the game's sort button: its moves laid out at once, the pointer still on the bag; once, then the
		-- pointer counts again. A sort that changed nothing is forgotten after a few seconds.
		over = true
		ns.BagLive.Sorted()
		before = arranged
		Settle()
		assert(arranged == before + 1 and #timers == 0, "a sort's moves waited for the pointer to leave the bag")
		Settle()
		assert(arranged == before + 1 and #timers == 1, "after the sort's layout, the pointer on the bag didn't count")
		over = false
		Tick()
		ns.BagLive.Sorted()
		Wait(6)
		over = true
		before = arranged
		Settle()
		assert(arranged == before and #timers == 1, "a sort long past still let the bag move under the pointer")
		over = false
		Tick()
		GetCursorInfo, InCombatLockdown, ns.BagPanel.Refresh = realCursor, realCombat, realRefresh
		combined.IsMouseOver = nil
	end
	-- An outside tool's layout hook that errors: kept (Errors.lua), never raised; the layout stands.
	ns.ClearErrors()
	ns.BagView.OnLayout = function() error("a broken layout hook", 0) end
	combined:UpdateItemLayout()
	local hookKept = false
	for _, e in ipairs(ns.Errors()) do hookKept = hookKept or e.message == "a broken layout hook" end
	assert(table.concat(laid, " ") == "0/2 1/2 0/1 1/1" and hookKept,
		"a layout hook's error wasn't kept, or broke the layout")
	ns.BagView.OnLayout = nil
	ns.ClearErrors()
	ns.BagView.Arrange = realArrangeMock
	-- If working out the order fails, Blizzard's layout stays.
	ns.BagView.Arrange = function() error("no bags") end
	combined:UpdateItemLayout()
	assert(table.concat(laid, " ") == "1/2 1/1 0/2 0/1", "a failed order didn't leave Blizzard's layout")
	print("bag view OK")
	-- Category borders on the real bag (View/Borders/): drawn with each layout when switched on. The layout above, top
	-- left first after 6 empty cells: 1/1 and 0/1 (group 1), 1/2 empty (the free space), 0/2 (group 3).
	local function ArrangeAsAbove()
		return { { bag = 1, slot = 1 }, { bag = 0, slot = 1 }, nil, { bag = 0, slot = 2 } }, 4, places
	end
	ns.BagView.Arrange = ArrangeAsAbove
	local B = ns.Borders
	local realGroups, realGroupOf, realHas = B.Groups, B.GroupOf, ns.Rules.HasEntries
	local groupAt = { ["1:1"] = 1, ["0:1"] = 1, ["0:2"] = 3 }
	B.Groups = function()
		local e = {}
		for k = 1, 3 do e[k] = { rules = { { kind = "subclass", key = "9:" .. k } } } end
		return e, {}
	end
	B.GroupOf = function(item) return groupAt[item.bag .. ":" .. item.slot] end
	ns.Rules.HasEntries = function() return true end
	local function BorderOf(bag, slot)
		for _, b in ipairs(combined.Items) do
			if b.bag == bag and b.slot == slot then
				local e = b.DisorderEdges
				if not e then return "none" end
				local function AllHidden(q)
					for k = 1, 4 do
						assert(not (q[k] and q[k].shown), "a line left showing")
						assert(not (q.glow and q.glow[k].shown), "a glow left showing")
					end
					assert(not (q.fill and q.fill.shown), "a glass pane left showing")
				end
				local p, id = B.Pieces(e)
				for other, q in pairs(e.pieces) do
					if other ~= id then AllHidden(q) end -- a look drawn before: hidden
				end
				if not p then return "none" end
				local sides = ""
				for k, letter in ipairs({ "T", "R", "B", "L" }) do
					if p[k] and p[k].shown then sides = sides .. letter end
				end
				if id == "tray" and p.fill.shown then return "tray" end -- no sides: a plate under the slot
				if sides == "" then AllHidden(p) return "none" end
				assert(id == ns.Display.ActiveStyle(), "drawn in " .. tostring(id) .. ", not the look in force")
				local L = B.Look(id)
				if id == "glass" or id == "pane" then
					assert(not p.glow and p.fill.shown, id .. ": a glow, or no pane")
				elseif id == "glow" then
					-- Quiet (the sorting view's white, no look chosen): no glow at rest, so a side's glow may be off.
					local quiet = ns.Display.Neutral()
					for k = 1, 4 do
						assert(p.glow[k].shown == p[k].shown or (quiet and not p.glow[k].shown), "glow: a side without its glow")
					end
					assert(not p.fill, "glow: a glass pane")
					assert(p.glow[1].lastPoint[3] == L.LINE_OUT, "the glow isn't just inside the line")
				end
				-- On the icon's edge: the top line LINE_OUT + LINE_W above it (Glow's and bordered glass's line).
				assert(not L.LINE_W or not p[1].shown or p[1].lastPoint[3] == L.LINE_OUT + L.LINE_W,
					"the line isn't on the icon's edge")
				return sides, p[1].color
			end
		end
	end
	local function AllBorders()
		return table.concat({ (BorderOf(1, 1)), (BorderOf(0, 1)), (BorderOf(1, 2)), (BorderOf(0, 2)) }, " ")
	end
	combined:UpdateItemLayout()
	assert(AllBorders() == "none none none none", "borders drawn while switched off: " .. AllBorders())
	DisorderItemManagerDB.categoryBorders = "glass" -- a pane over each run: the same sides as its rim
	ns.BagBorders.Refresh()
	assert(AllBorders() == "TBL TRB TRBL TRBL", "glass: the rim's sides: " .. AllBorders())
	-- 1/1 and 0/1 are one run, side by side: 1/1's pane reaches across the gap to 0/1, 0/1's stops at its own edge.
	for _, b in ipairs(combined.Items) do
		local f = (B.Pieces(b.DisorderEdges)).fill
		local across = f.lastPoint[2]
		if b.bag == 1 and b.slot == 1 then
			assert(across == B.GAP and f.color[4] > 0 and f.color[4] < 0.5, "glass: the pane doesn't reach across the gap, "
				.. "or isn't see-through")
		else
			assert(across == 0, "glass: a pane reaches past its run")
		end
	end
	DisorderItemManagerDB.categoryBorders = "glow"
	ns.BagBorders.Refresh()
	assert(AllBorders() == "TBL TRB TRBL TRBL", "the borders' sides: " .. AllBorders())
	local _, c11 = BorderOf(1, 1)
	local _, c01 = BorderOf(0, 1)
	local _, c12 = BorderOf(1, 2)
	local _, c02 = BorderOf(0, 2)
	assert(c11[1] == c01[1] and c11[2] == c01[2] and c11[3] == c01[3], "one group in two colours")
	local sand = B.Soft(ns.Look.SAND)
	assert(c12[1] == sand[1] and c12[2] == sand[2], "Free Space isn't sand")
	local function InPalette(c)
		for _, pc in ipairs(B.PALETTE) do
			pc = B.Soft(pc)
			if pc[1] == c[1] and pc[2] == c[2] and pc[3] == c[3] then return true end
		end
	end
	assert(InPalette(c11) and InPalette(c02), "a group's colour isn't from the palette") -- apart: the free space between
	combined:UpdateItemLayout() -- the bags open again: drawn again
	assert(AllBorders() == "TBL TRB TRBL TRBL", "the borders not drawn with the next layout: " .. AllBorders())
	ns.BagView.Arrange = function() error("no bags") end -- a failed order: Blizzard's layout, and no borders
	combined:UpdateItemLayout()
	assert(AllBorders() == "none none none none", "borders left after a failed order: " .. AllBorders())
	ns.BagView.Arrange = ArrangeAsAbove
	combined:UpdateItemLayout()
	B.GroupOf = function() error("no rules") end -- the borders failing leave the layout alone
	laid = nil
	combined:UpdateItemLayout()
	assert(laid and table.concat(laid, " ") == "0/2 1/2 0/1 1/1", "a border error stopped the layout")
	B.GroupOf = function(item) return groupAt[item.bag .. ":" .. item.slot] end
	-- Pointing. Shown always: every group shows, the one pointed at brighter. On hover: only that one. Another
	-- button of the same group or the gaps change nothing; another group's switches at once; pointing at none puts it
	-- out after a wait, and so does the bag closing.
	local function Button(bag, slot)
		for _, b in ipairs(combined.Items) do if b.bag == bag and b.slot == slot then return b end end
	end
	local function Pane(bag, slot) return (B.Pieces(Button(bag, slot).DisorderEdges)).fill.color[4] end
	local GL = B.Look("glass")
	DisorderItemManagerDB.categoryBorders = "glass"
	combined:UpdateItemLayout()
	assert(Button(1, 1).OnEnter and Button(1, 1).OnLeave, "the buttons aren't watched for pointing")
	assert(Pane(1, 1) == GL.GLASS_A and Pane(0, 2) == GL.GLASS_A, "Always: a group lit before pointing")
	timers = {}
	-- Pointing redraws, but each cell's outline was worked out with the layout: none worked out again.
	local shaped, realShape = 0, B.Shape
	B.Shape = function(...) shaped = shaped + 1 return realShape(...) end
	Button(1, 1):OnEnter()
	B.Shape = realShape
	assert(shaped == 0, "pointing worked out " .. shaped .. " outlines again")
	assert(Pane(1, 1) == GL.LIT_GLASS_A and Pane(0, 1) == GL.LIT_GLASS_A and Pane(0, 2) == GL.GLASS_A
		and Pane(1, 2) == GL.GLASS_A, "Always: pointing doesn't brighten just that group")
	Button(1, 1):OnLeave()
	Button(0, 1):OnEnter() -- the same group, crossing the gap
	RunTimers()
	assert(Pane(1, 1) == GL.LIT_GLASS_A, "moving within a group put it out")
	Button(0, 1):OnLeave()
	Button(1, 2):OnEnter() -- an empty slot: the free space, at once
	assert(Pane(1, 2) == GL.LIT_GLASS_A and Pane(1, 1) == GL.GLASS_A, "an empty slot didn't light Free Space at once")
	Button(1, 2):OnLeave()
	assert(Pane(1, 2) == GL.LIT_GLASS_A, "put out without the wait")
	RunTimers()
	assert(Pane(1, 2) == GL.GLASS_A, "pointing at nothing didn't put it out")
	-- No look at rest, a hover look: only the group pointed at, in it; lit as brighten is ticked, or not.
	DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.hoverLook = nil, "glass"
	DisorderItemManagerDB.hoverEffects = {}
	ns.BagBorders.Refresh()
	assert(AllBorders() == "none none none none", "On hover: borders before pointing: " .. AllBorders())
	Button(0, 2):OnEnter()
	assert(AllBorders() == "none none none TRBL" and Pane(0, 2) == GL.GLASS_A,
		"On hover: not just the group pointed at, at its usual strength: " .. AllBorders())
	DisorderItemManagerDB.hoverEffects = nil -- brighten
	ns.BagBorders.Refresh()
	assert(Pane(0, 2) == GL.LIT_GLASS_A, "On hover with brighten ticked: not lit")
	Button(1, 1):OnEnter()
	assert(AllBorders() == "TBL TRB none none", "On hover: didn't switch group: " .. AllBorders())
	combined.OnHide(combined) -- the bag closes
	assert(AllBorders() == "none none none none", "On hover: still lit after the bag closed: " .. AllBorders())
	Button(1, 1):OnEnter()
	DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.hoverLook = "glass", nil
	-- A look from outside draws on the bag, the look before it hidden; one that errors is put out and noted, and the
	-- layout stands.
	DisorderItemManagerDB.categoryBorders = "stripes"
	ns.BagBorders.Refresh()
	assert(AllBorders() == "TBL TRB TRBL TRBL" and #stripesDrawn >= 4, "a look from outside didn't draw: " .. AllBorders())
	local realStripes = stripes.Draw
	stripes.Draw = function() error("a broken look") end
	ns.ClearErrors()
	laid = nil
	combined:UpdateItemLayout()
	assert(laid and table.concat(laid, " ") == "0/2 1/2 0/1 1/1", "a broken look stopped the layout")
	assert(AllBorders() == "none none none none" and stripes.failed, "a broken look left pieces showing, or wasn't noted")
	-- Caught and kept (Errors.lua): once, however many slots it failed on, and in the save.
	local caught, broken = ns.Errors(), {}
	for _, e in ipairs(caught) do
		if e.message:find("a broken look", 1, true) then
			broken[#broken + 1] = e
		end
	end
	assert(#broken == 1 and broken[1].count >= 2 and DisorderItemManagerDB.errors == caught,
		"a broken look's error wasn't kept once, counted, in the save")
	stripes.Draw, stripes.failed = realStripes, nil
	-- Glass: a pane over each run as bordered glass's, no rim, and opaque dark lead filling the gaps on the run's edges, reaching
	-- across the crossings; inside a run, no lead. Lit: the pane brighter, the lead the same.
	do
		local SG = B.Look("pane")
		Button(1, 1):OnLeave() -- nothing lit
		RunTimers()
		DisorderItemManagerDB.categoryBorders = "pane"
		ns.BagBorders.Refresh()
		assert(AllBorders() == "TBL TRB TRBL TRBL", "glass, the pane alone: the lead's sides: " .. AllBorders())
		local p = B.Pieces(Button(1, 1).DisorderEdges)
		assert(p.fill.lastPoint[2] == B.GAP and p.fill.color[4] == SG.PANE_A, "glass, the pane alone: the pane doesn't reach "
			.. "across the gap inside its run, or isn't see-through")
		local lead = p[3]
		assert(lead.color[1] == SG.LEAD[1] and lead.color[4] == 1, "glass, the pane alone: the lead isn't dark and opaque")
		assert(lead.lastPoint[1] == "BOTTOMRIGHT" and lead.lastPoint[4] == B.GAP and lead.lastPoint[5] == -B.GAP,
			"glass, the pane alone: the lead doesn't fill the gap below and reach across the crossing")
		Button(1, 1):OnEnter()
		assert(p.fill.color[4] == SG.LIT_PANE_A and p[3].color[4] == 1, "glass, the pane alone: lit, the pane isn't brighter, "
			.. "or the lead changed")
		Button(1, 1):OnLeave()
		RunTimers()
	end
	-- Tray: a plate under each slot, across the gaps inside its run and a little past its edges, so neighbouring trays
	-- stay apart; behind the icons.
	do
		local TR = B.Look("tray")
		DisorderItemManagerDB.categoryBorders = "tray"
		ns.BagBorders.Refresh()
		assert(AllBorders() == "tray tray tray tray", "tray: not a plate under every slot: " .. AllBorders())
		local p = B.Pieces(Button(1, 1).DisorderEdges)
		assert(p.fill.lastPoint[1] == "BOTTOMRIGHT" and p.fill.lastPoint[2] == B.GAP and p.fill.lastPoint[3] == -TR.MARGIN,
			"tray: the plate doesn't cross the gap inside its run, or reach just past its edge")
		assert(p.fill.color[4] == TR.TRAY_A and TR.MARGIN * 2 < B.GAP, "tray: its strength, or trays touching")
		Button(1, 1):OnEnter()
		assert(p.fill.color[4] == TR.LIT_TRAY_A, "tray: lit, the plate isn't stronger")
		Button(1, 1):OnLeave()
		RunTimers()
	end
	-- Motion (Motion.lua), each effect on any look. Breathe: the group pointed at swells toward the strong lit strength
	-- and back, one breath a period; pointing away stills it. Glint: a band of light crosses the group once. Ticked
	-- together, both. Brighten: nothing moves. Idle: one ticked effect on one group of the resting bag, only when one
	-- is ticked, nothing lit, nothing else moving, not in combat, the pointer out of the bag.
	do
		local M = ns.Motion
		local realAfter = C_Timer.After
		C_Timer.After = function() end -- the idle round, which repeats for good, not queued here
		M.Setup()
		C_Timer.After = realAfter
		local function Tick(seconds)
			Wait(seconds)
			if M.frame.scripts.OnUpdate then M.frame.scripts.OnUpdate(M.frame) end
		end
		local function Strength() return (B.Pieces(Button(1, 1).DisorderEdges)).fill.color[4] end
		local GA, PERIOD = B.Look("pane"), B.Hover("breathe").PERIOD
		DisorderItemManagerDB.categoryBorders = "pane"
		DisorderItemManagerDB.hoverEffects = { brighten = true, breathe = true }
		ns.BagBorders.Refresh()
		Button(1, 1):OnEnter()
		local breathing, glinting = M.Moving()
		assert(breathing and not glinting and M.frame.scripts.OnUpdate, "breathe: no breath, or a glint")
		assert(Strength() == GA.LIT_PANE_A, "breathe: it doesn't start as it lights")
		Tick(PERIOD / 4) -- a quarter breath: halfway up
		assert(Strength() > GA.LIT_PANE_A + 0.01 and Strength() < 0.6, "a quarter breath in, not halfway: " .. Strength())
		assert((B.Pieces(Button(0, 2).DisorderEdges)).fill.color[4] == GA.PANE_A, "another group breathes")
		Tick(PERIOD / 4) -- half a breath: full
		assert(math.abs(Strength() - 0.6) < 0.001, "half a breath in, not full")
		Button(1, 1):OnLeave()
		RunTimers()
		assert(not M.Moving() and Strength() == GA.PANE_A, "pointing away left it breathing, or not at rest")
		Tick(0.1)
		assert(M.frame.scripts.OnUpdate == nil, "the frame still runs with nothing moving")
		-- Glint, on a look without glass too: no breath, a band crossing the group, then gone.
		DisorderItemManagerDB.categoryBorders = "tray"
		DisorderItemManagerDB.hoverEffects = { brighten = true, glint = true }
		ns.BagBorders.Refresh()
		Button(1, 1):OnEnter()
		breathing, glinting = M.Moving()
		assert(glinting and not breathing, "glint: no glint, or a breath")
		Tick(0.05)
		local lightOn = false
		for _, b in ipairs({ Button(1, 1), Button(0, 1) }) do
			local h = b.DisorderGlint
			if h and (h[1].shown or h[2].shown) then lightOn = true end
		end
		assert(lightOn, "no glint showing on the group as it's crossed")
		Tick(3)
		assert(not select(2, M.Moving()) and not Button(1, 1).DisorderGlint[1].shown
			and not Button(1, 1).DisorderGlint[2].shown, "the glint didn't end")
		Button(1, 1):OnLeave()
		RunTimers()
		-- Breathe and glint ticked together: both.
		DisorderItemManagerDB.hoverEffects = { brighten = true, breathe = true, glint = true }
		Button(1, 1):OnEnter()
		breathing, glinting = M.Moving()
		assert(breathing and glinting, "breathe and glint ticked: not both")
		Button(1, 1):OnLeave()
		RunTimers()
		Tick(3)
		-- A hover look over another look at rest: the group pointed at in the hover's look, lit; the rest as they rest.
		DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.hoverLook = "glow", "pane"
		DisorderItemManagerDB.hoverEffects = nil
		ns.BagBorders.Refresh()
		Button(1, 1):OnEnter()
		local litPieces, litLook = B.Pieces(Button(1, 1).DisorderEdges)
		local _, restLook = B.Pieces(Button(0, 2).DisorderEdges)
		assert(litLook == "pane" and restLook == "glow" and litPieces.fill.color[4] == GA.LIT_PANE_A,
			"a look's hover: the group pointed at not in it, lit, or the rest not as they rest")
		Button(1, 1):OnLeave()
		RunTimers()
		assert(select(2, B.Pieces(Button(1, 1).DisorderEdges)) == "glow", "pointing away left the hover's look")
		-- Brighten: nothing moves.
		DisorderItemManagerDB.hoverLook = nil
		ns.BagBorders.Refresh()
		Button(1, 1):OnEnter()
		breathing, glinting = M.Moving()
		assert(not breathing and not glinting, "brighten moves")
		Button(1, 1):OnLeave()
		RunTimers()
		-- The idle.
		local realRandom = M.random
		M.random = function(n) return n and 1 or 0.5 end
		combined.IsMouseOver = function() return false end
		M.Idle()
		assert(not select(2, M.Moving()), "an idle glint with none ticked")
		DisorderItemManagerDB.idleEffects = { glint = true }
		InCombatLockdown = function() return true end
		M.Idle()
		assert(not select(2, M.Moving()), "an idle glint in combat")
		InCombatLockdown = function() return false end
		combined.IsMouseOver = function() return true end
		M.Idle()
		assert(not select(2, M.Moving()), "an idle glint with the pointer in the bag")
		combined.IsMouseOver = function() return false end
		M.Idle()
		breathing, glinting = M.Moving()
		assert(glinting and not breathing, "no idle glint on the resting bag, or it breathes")
		M.Idle()
		assert(not select(3, M.Moving()), "an idle moment while a glint crosses")
		Tick(3)
		-- Brighten, idle: one group lights up and fades back, the rest as they rest; then nothing moves.
		local BR = B.Idle("brighten")
		DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.idleEffects = "glass", { brighten = true }
		ns.BagBorders.Refresh()
		M.Idle()
		local g = ns.BagBorders.Swelling()
		local g = ns.BagBorders.Swelling()
		assert(g and g ~= "gap" and select(3, M.Moving()), "brighten, idle: no group swelling, or the free space")
		local cells = ns.BagBorders.Cells(g)
		local function Fill(b) return (B.Pieces(b.DisorderEdges)).fill.color[4] end
		Tick(BR.RISE)
		assert(math.abs(Fill(cells[1].button) - B.Look("glass").STRONG_GLASS_A) < 0.001,
			"brighten, idle: not lit up at its peak: " .. Fill(cells[1].button))
		Tick(0.5)
		local mid = Fill(cells[1].button)
		assert(mid > B.Look("glass").GLASS_A and mid < B.Look("glass").STRONG_GLASS_A, "brighten, idle: not fading back")
		Tick(1)
		assert(Fill(cells[1].button) == B.Look("glass").GLASS_A and not select(3, M.Moving())
			and ns.BagBorders.Swelling() == nil, "brighten, idle: not back at rest, or still moving")
		-- Breathe, idle: one breath, then over.
		DisorderItemManagerDB.idleEffects = { breathe = true }
		M.Idle()
		Tick(PERIOD / 2)
		assert(math.abs(Fill(cells[1].button) - B.Look("glass").STRONG_GLASS_A) < 0.001, "breathe, idle: no full breath")
		Tick(PERIOD)
		assert(Fill(cells[1].button) == B.Look("glass").GLASS_A and not select(3, M.Moving()),
			"breathe, idle: more than one breath")
		-- No look at rest, a hover look: the group fades into view in it and out again, the rest unseen.
		DisorderItemManagerDB.categoryBorders, DisorderItemManagerDB.hoverLook = nil, "pane"
		DisorderItemManagerDB.idleEffects = { brighten = true }
		ns.BagBorders.Refresh()
		M.Idle()
		Tick(0.15)
		local p = B.Pieces(cells[1].button.DisorderEdges)
		assert(p and math.abs(p.fill.color[4] - GA.LIT_PANE_A) < 0.001 and p[1].color[4] > 0.999,
			"brighten, idle, on hover only: the group not in the hover look, lit")
		local shown = 0
		for _, b in ipairs({ Button(0, 1), Button(1, 1), Button(0, 2), Button(1, 2) }) do
			if B.Pieces(b.DisorderEdges) and select(2, B.Pieces(b.DisorderEdges)) then shown = shown + 1 end
		end
		assert(shown == #cells, "brighten, idle, on hover only: other groups showing")
		Tick(0.5)
		assert(p.fill.color[4] < GA.LIT_PANE_A and p.fill.color[4] > 0 and p[1].color[4] < 1 and p[1].color[4] > 0,
			"brighten, idle, on hover only: not fading out, the lead with it")
		-- Pointing in the bag stops it at once.
		cells[1].button:OnEnter()
		assert(ns.BagBorders.Swelling() == nil and not select(3, M.Moving()), "pointing didn't stop the idle moment")
		cells[1].button:OnLeave()
		RunTimers()
		Tick(3)
		DisorderItemManagerDB.idleEffects, DisorderItemManagerDB.hoverLook = nil, nil
		combined.IsMouseOver, M.random = nil, realRandom
		DisorderItemManagerDB.categoryBorders = "glass"
		ns.BagBorders.Refresh()
	end
	DisorderItemManagerDB.categoryBorders = nil
	ns.BagBorders.Refresh()
	assert(AllBorders() == "none none none none", "borders left after switching off: " .. AllBorders())
	-- The bag panel (BagPanel.lua), beside the bag. Here the order is 9:1, 9:2, the free-space line, 9:3 (the groups above: 1/1 and 0/1 are 9:1's, 0/2 is 9:3's, nothing is 9:2's).
	local savedOrder = W.CopyOrder()
	local function E(key) return { rules = { { kind = "subclass", key = key } } } end
	W.SetOrder({ E("9:1"), E("9:2"), { divider = true }, E("9:3") })
	local arrangedNow = 0
	ns.BagView.Arrange = function()
		arrangedNow = arrangedNow + 1
		return { { bag = 1, slot = 1, itemID = 11, classID = 9, subclassID = 1, count = 3 },
			{ bag = 0, slot = 1, itemID = 12, classID = 9, subclassID = 1, count = 2 }, nil,
			{ bag = 0, slot = 2, itemID = 13, classID = 9, subclassID = 3, count = 1 } }, 4, places
	end
	combined:UpdateItemLayout()
	assert(AllBorders() == "none none none none", "borders before the panel, with them off")
	timers = {}
	do
		local readAgain, realReadAgain = 0, ns.Custom.ReadAgain
		ns.Custom.ReadAgain = function() readAgain = readAgain + 1 return 0 end
		-- Opening does each job once: the bag's borders painted, the list drawn, the palette's chips worked out.
		local work = {}
		local real = { B = ns.BagBorders.Refresh, S = ns.SortingView.Refresh, P = ns.Palette.Refresh }
		ns.BagBorders.Refresh = function(...) work.B = (work.B or 0) + 1 return real.B(...) end
		ns.SortingView.Refresh = function(...) work.S = (work.S or 0) + 1 return real.S(...) end
		ns.Palette.Refresh = function(...) work.P = (work.P or 0) + 1 return real.P(...) end
		-- The pointer crossed an item on its way to the gear: that group still lit, about to go out. Opening puts it out
		-- at once, or the bag would show it strong and the rest faded until it did.
		ns.BagBorders.Point(1)
		ns.BagBorders.Unpoint()
		ns.Undo.Bind(nil) -- a fresh history: undo is the profile's, and outlives the panel
		ns.BagPanel.Open()
		assert(ns.BagBorders.Lit() == nil, "the panel opened with a group still lit from the bag")
		ns.BagBorders.Refresh, ns.SortingView.Refresh, ns.Palette.Refresh = real.B, real.S, real.P
		ns.Custom.ReadAgain = realReadAgain
		assert(readAgain == 1, "the panel opened without reading the tooltips again")
		assert(work.B == 1 and work.S == 1 and work.P == 1, ("opening repeated work: borders %s, list %s, palette %s")
			:format(tostring(work.B), tostring(work.S), tostring(work.P)))
	end
	local PF = ns.BagPanel.frame
	assert(PF and PF.shown and ns.Display.Editing() and ns.Undo.CanUndo() == false,
		"the panel didn't open, or the bag isn't being edited")
	-- The header's buttons are as wide as their labels, the tabs in a row with even gaps; undo and redo sit on the
	-- title's line, not the tabs'.
	do
		local order, settings, profiles = PF.tabs.order, PF.tabs.settings, PF.tabs.profiles
		for _, b in ipairs({ order, settings, profiles, PF.undo, PF.redo }) do
			assert(b.width == #b.text * 6 + 24, "a header button isn't sized to its label: " .. b.text)
		end
		assert(settings.lastPoint[2] == order.lastPoint[2] + order.width + 4
			and profiles.lastPoint[2] == settings.lastPoint[2] + settings.width + 4, "the tabs' gaps aren't even")
		assert(PF.redo.lastPoint[1] == "TOPRIGHT" and PF.redo.lastPoint[3] > -20
			and PF.undo.lastPoint[2] == PF.redo, "undo and redo aren't on the title's line")
	end
	-- While it's open every group's borders show, though they're off: in a white glow (no look that reads as a
	-- setting), the rows white to match.
	do
		local line = B.Pieces(Button(1, 1).DisorderEdges)[1].color
		-- Quiet: a dim line, no glow, at rest (nothing lit: the earlier pointing
		-- put out first).
		ns.BagBorders.Unpoint()
		RunTimers()
		line = B.Pieces(Button(1, 1).DisorderEdges)[1].color
		local glow1 = B.Pieces(Button(1, 1).DisorderEdges).glow[1]
		assert(AllBorders() == "TBL TRB TRBL TRBL" and ns.Display.ActiveStyle() == "glow" and ns.Display.Neutral()
			and line[1] == 1 and line[2] == 1 and line[3] == 1 and line[4] == 0.3 and not glow1.shown,
			"no quiet white Glow while sorting with borders off: "
			.. AllBorders())
		local w = ns.BagBorders.Colours()[1]
		assert(w[1] == 1 and w[2] == 1 and w[3] == 1, "the rows' colour isn't white with no look")
	end
	-- From here a look is chosen, Glass, as the colours are what's tested; off again before the panel closes.
	DisorderItemManagerDB.categoryBorders = "glass"
	ns.BagBorders.Refresh()
	local function PanelRows()
		local out = {}
		for _, f in ipairs(allFrames) do if f.panelRow and f.shown and f.id then out[#out + 1] = f end end
		table.sort(out, function(a, b) return a.y < b.y end)
		return out
	end
	local function PanelIds()
		local ids = {}
		for _, r in ipairs(PanelRows()) do ids[#ids + 1] = r.id end
		return table.concat(ids, " ")
	end
	local function PanelRow(id)
		for _, r in ipairs(PanelRows()) do if r.id == id then return r end end
	end
	assert(PanelIds() == "subclass:9:1 subclass:9:2 gap subclass:9:3", "the panel's rows: " .. PanelIds())
	-- Each row: up to three of its items' icons from the bag; none, and dimmed, when the bag holds none of its items.
	local r1, r2, r3, gapRow = PanelRow("subclass:9:1"), PanelRow("subclass:9:2"), PanelRow("subclass:9:3"),
		PanelRow("gap")
	assert(r1.pics[1].shown and r1.pics[1].texture == "icon11" and r1.pics[2].texture == "icon12"
		and not r1.pics[3].shown and not r1.dim, "9:1's icons")
	assert(r3.pics[1].texture == "icon13" and not r3.dim, "9:3's icon")
	assert(r2.dim and not r2.pics[1].shown, "an entry with nothing in the bag isn't dimmed")
	assert(gapRow.label.text:find(ns.L("LootGap"), 1, true) and not r1.remove, "the free-space row, or a row still has its x")
	-- Titled. Four rows fit: no scroll bar, the rows take its width.
	assert(PF.title.text == ns.L("OrderPanel"), "the panel's title: " .. tostring(PF.title.text))
	assert(PF.fits and not PF.scroll.ScrollBar.shown and r1.width == 310,
		"the list fits, but the scroll bar shows or the rows didn't widen")
	-- A short screen: it doesn't fit, the bar shows and the rows give it its width; room again, it goes.
	UIParent.GetTop = function() return 300 end
	ns.BagPanel.Refresh()
	assert(not PF.fits and PF.scroll.ScrollBar.shown and r1.width == 286,
		"the list doesn't fit, but no scroll bar, or the rows didn't make room for it")
	UIParent.GetTop = nil
	ns.BagPanel.Refresh()
	assert(PF.fits and not PF.scroll.ScrollBar.shown and r1.width == 310, "room again, but the scroll bar stayed")
	-- Each row in its group's colour and look, as the bag draws it (Glass here); an entry with nothing in the bag
	-- none. One highlight: hovering a row lights its group in the bag, and pointing in the bag lights the row; out
	-- after the wait. Dragging keeps the dragged entry's group lit.
	do
		local function RowFill(r)
			local pieces, id = B.Pieces(r.look)
			return id == "glass" and pieces.fill.shown and pieces.fill.color
		end
		local function BagFill(bag, slot) return (B.Pieces(Button(bag, slot).DisorderEdges)).fill.color end
		ns.BagBorders.Unpoint() -- the earlier pointing left 9:1 lit
		RunTimers()
		local f1, b1 = RowFill(r1), BagFill(1, 1)
		assert(f1 and f1[1] == b1[1] and f1[2] == b1[2] and f1[3] == b1[3] and f1[4] == GL.GLASS_A,
			"9:1's row isn't in its group's colour and look")
		local f3, b3 = RowFill(r3), BagFill(0, 2)
		assert(f3 and f3[1] == b3[1] and f3[2] == b3[2] and f3[3] == b3[3],
			"9:3's row isn't in its own group's colour")
		-- Here both groups are teal (they don't touch); given different colours, each row takes its own.
		local realColours = B.Colours
		B.Colours = function() return { [1] = { 1, 0, 0 }, [3] = { 0, 0, 1 }, gap = ns.Look.SAND } end
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
		local red, blue = B.Soft({ 1, 0, 0 }), B.Soft({ 0, 0, 1 })
		assert(RowFill(r1)[1] == red[1] and RowFill(r1)[3] == red[3] and RowFill(r3)[1] == blue[1]
			and RowFill(r3)[3] == blue[3], "a row isn't in its own group's colour")
		B.Colours = realColours
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
		assert(not B.Pieces(r2.look) and not r1.rim[1].shown and r2.rim[1].shown,
			"an entry with nothing in the bag has a colour, or a coloured row kept its grey rim")
		-- Hovered or lit, a row washes in its own colour, not the game's gold; one with no colour, neutral.
		local w1 = r1:GetHighlightTexture().tint
		local own = B.Soft(ns.BagBorders.Colours()[1])
		local function Near(a, b) return math.abs(a - b * 0.16) < 1e-9 end
		assert(w1 and Near(w1[1], own[1]) and Near(w1[3], own[3]) and Near(r2:GetHighlightTexture().tint[1], 0.85)
			and Near(gapRow:GetHighlightTexture().tint[1], ns.Look.SAND[1]), "a row's wash isn't its own colour")
		r1.scripts.OnEnter(r1)
		-- With the panel open, lit is stronger and the other groups fade.
		assert(ns.BagBorders.Lit() == 1 and Pane(1, 1) == GL.STRONG_GLASS_A and Pane(0, 1) == GL.STRONG_GLASS_A
			and Pane(0, 2) == GL.FADED_GLASS_A and Pane(1, 2) == GL.FADED_GLASS_A
			and RowFill(r1)[4] == GL.STRONG_GLASS_A and r1.locked, "hovering a row didn't light its group in the bag, "
			.. "stronger, the others faded")
		r1.scripts.OnLeave(r1)
		assert(Pane(1, 1) == GL.STRONG_GLASS_A, "leaving the row put it out without the wait")
		RunTimers()
		assert(ns.BagBorders.Lit() == nil and Pane(1, 1) == GL.GLASS_A and Pane(0, 2) == GL.GLASS_A
			and RowFill(r1)[4] == GL.GLASS_A and not r1.locked, "the light stayed after leaving the row, or the rest faded")
		-- Only the rows whose light changed are drawn again (a row's name is worked out once per draw).
		local labels, realLabel = 0, ns.Entries.EntryLabel
		ns.Entries.EntryLabel = function(...) labels = labels + 1 return realLabel(...) end
		Button(0, 2):OnEnter()
		ns.Entries.EntryLabel = realLabel
		assert(labels == 1, "lighting one row drew " .. labels .. " rows")
		assert(RowFill(r3)[4] == GL.STRONG_GLASS_A and r3.locked and RowFill(r1)[4] == GL.GLASS_A
			and Pane(1, 1) == GL.FADED_GLASS_A, "pointing in the bag didn't light the row")
		Button(1, 2):OnEnter() -- an empty slot: the free-space row
		assert(gapRow.locked and not r3.locked and RowFill(r3)[4] == GL.GLASS_A, "an empty slot didn't light the free space")
		Button(1, 2):OnLeave()
		RunTimers()
		assert(not gapRow.locked, "Free Space stayed lit")
		-- Glow the same way: the lit group's line full and its glow stronger, the others' lines faded.
		DisorderItemManagerDB.categoryBorders = "glow"
		ns.BagBorders.Refresh()
		r1.scripts.OnEnter(r1)
		local lit1, other = B.Pieces(Button(1, 1).DisorderEdges), B.Pieces(Button(0, 2).DisorderEdges)
		assert(lit1[1].color[4] == 1 and other[1].color[4] == 0.3, "Glow: lit not full, or the others not faded")
		r1.scripts.OnLeave(r1)
		RunTimers()
		assert(other[1].color[4] == 0.9, "Glow: the others stayed faded")
		-- No look: a white glow, the hovered group full, the others faded, all white; the row white too (the setting
		-- changes on the settings view; back on the sorting view the panel redraws).
		DisorderItemManagerDB.categoryBorders = nil
		ns.BagBorders.Refresh()
		ns.BagPanel.Refresh()
		r1.scripts.OnEnter(r1)
		lit1, other = B.Pieces(Button(1, 1).DisorderEdges), B.Pieces(Button(0, 2).DisorderEdges)
		assert(lit1[1].color[4] == 0.85 and other[1].color[4] == 0.1 and lit1[1].color[1] == 1 and other[1].color[3] == 1
			and B.Pieces(r1.look)[1].color[2] == 1, "no look: the hovered group not full white, the rest not faded white")
		r1.scripts.OnLeave(r1)
		RunTimers()
		-- The sorting view follows where borders show too: with a look and on hover, nothing at rest, only the group pointed at; a chip's marks still show, alone.
		local db = DisorderItemManagerDB
		db.categoryBorders, db.hoverLook = nil, "glow"
		ns.BagBorders.Refresh()
		ns.BagPanel.Refresh()
		assert(AllBorders() == "none none none none", "On hover on Sorting: borders at rest: " .. AllBorders())
		-- The rows too: plain at rest; the hovered one in its colour and look.
		assert(not B.Pieces(r1.look) and not B.Pieces(r3.look) and r1.rim[1].shown,
			"On hover on Sorting: a row keeps its colour at rest")
		r1.scripts.OnEnter(r1)
		assert(AllBorders() == "TBL TRB none none", "On hover on Sorting: not just the hovered group: " .. AllBorders())
		assert(B.Pieces(r1.look) and not B.Pieces(r3.look), "On hover on Sorting: the hovered row not coloured, or another")
		r1.scripts.OnLeave(r1)
		RunTimers()
		ns.BagBorders.Mark(function(item) return item.itemID == 13 end)
		assert(AllBorders() == "none none none TRBL", "On hover on Sorting: a mark hidden, or others shown: "
			.. AllBorders())
		ns.BagBorders.Mark(nil)
		-- No look at rest nor on hover: the quiet white shows every group.
		db.hoverLook = nil
		ns.BagBorders.Refresh()
		assert(AllBorders() == "TBL TRB TRBL TRBL", "no look at all: not every group in white: " .. AllBorders())
		DisorderItemManagerDB.categoryBorders = "glass"
		ns.BagBorders.Refresh()
		ns.BagPanel.Refresh()
	end
	-- Right-click: remove (no split, it isn't combined), the entry lit while the menu asks; a frame later the bag is
	-- laid out again and the list redrawn. An undo brings it back. The free-space line has no menu.
	local before = arrangedNow
	do
		local VB0 = ns.Adding
		local function Choice(label)
			for _, b in ipairs(ns.Menu.frame.buttons) do if b.shown and b.label.text == label then return b end end
		end
		gapRow.scripts.OnMouseDown(gapRow, "RightButton")
		assert(not (ns.Menu.frame and ns.Menu.frame.shown), "Free Space has a right-click menu")
		r2.scripts.OnMouseDown(r2, "RightButton")
		assert(ns.Menu.frame and ns.Menu.frame.shown and Choice(ns.L("RemoveEntry")) and not Choice(ns.L("SplitEntry"))
			and r2.locked,
			"right-click: no menu with Remove, Split for an entry that isn't combined, or the entry not lit")
		Choice(ns.L("RemoveEntry")).scripts.OnClick(Choice(ns.L("RemoveEntry")), "LeftButton")
	end
	RunTimers()
	assert(PanelIds() == "subclass:9:1 gap subclass:9:3" and arrangedNow == before + 1,
		"right-click Remove didn't remove the entry, or the bag wasn't laid out again: " .. PanelIds())
	Click(PF.undo)
	RunTimers()
	assert(PanelIds() == "subclass:9:1 subclass:9:2 gap subclass:9:3" and arrangedNow == before + 2,
		"Undo in the panel didn't bring it back")
	-- Dragging: a copy of the row follows the pointer and its place shows empty. Let go in the middle of 9:3: 9:3 lit
	-- gold, its name as it was, and the menu asks; back over its own place, that's lit; cancel changes nothing,
	-- combine joins 9:1 into 9:3; an undo splits them. Near a row's top or bottom (outside its middle 60%) means the gap
	-- there: a move. Below the free-space line moves it.
	local savedCursor, savedDown = GetCursorPosition, IsMouseButtonDown
	local py, pdown = 600, false
	GetCursorPosition = function() return 0, py end
	IsMouseButtonDown = function() return pdown end
	local function InRow(k) return 600 - 5 - (k - 1) * 42 - 10 end
	local function PanelDrag(id, toY, during)
		local row = PanelRow(id)
		py, pdown = InRow(row.position), true
		row.scripts.OnMouseDown(row, "LeftButton")
		PF.scripts.OnUpdate(PF)
		py = toY
		PF.scripts.OnUpdate(PF)
		PF.scripts.OnUpdate(PF)
		if during then during() end
		pdown = false
		PF.scripts.OnUpdate(PF)
		RunTimers()
	end
	local VBm = ns.Adding
	local function MenuChoice(label)
		for _, b in ipairs(ns.Menu.frame.buttons) do
			if b.shown and b.label.text == label then return b end
		end
	end
	-- The drag in the dragged entry's colour, 9:1's here: the copy, its empty place (an outline,
	-- full with the pointer back over it), the entry it would join, the line between entries.
	local DC = B.Soft(ns.BagBorders.Colours()[1])
	local function Is(t, a)
		return t.shown ~= false and t.color and t.color[1] == DC[1] and t.color[2] == DC[2] and t.color[3] == DC[3]
			and t.color[4] == a
	end
	-- A wash adds at most a soft light, its colour times the texture's one alpha, which the list turns off and on
	-- in a drag (or the drop colour would be far too bright).
	local function Bright(row)
		local g = row:GetHighlightTexture()
		local t = g.tint or { 1, 1, 1 }
		return math.max(t[1], t[2], t[3]) * (g.alpha or 1)
	end
	PanelDrag("subclass:9:1", InRow(4), function()
		assert(Bright(PanelRow("subclass:9:3")) <= 0.2, "the drop target's wash is too bright: "
			.. Bright(PanelRow("subclass:9:3")))
		local ghost
		for _, f in ipairs(allFrames) do if f.strata == "TOOLTIP" and f.shown and f.pics then ghost = f end end
		assert(ghost and ghost.pics[1].texture == "icon11", "no copy of the row follows the pointer")
		local lifted = PanelRow("subclass:9:1")
		assert(lifted.label.shown == false and not lifted.pics[1].shown,
			"the dragged row's place doesn't show empty")
		assert(ns.BagBorders.Lit() == 1, "the dragged entry's group isn't lit in the bag")
		local target = PanelRow("subclass:9:3")
		assert(Is(target.rim[1], 1) and target.label.text == "Recipe/sub9:3",
			"the entry a drop would join isn't in the dragged colour, or its name changed: " .. tostring(target.label.text))
		assert(Is(lifted.rim[1], 0.55), "the empty place isn't outlined in the dragged colour")
		assert(PF.dropLine.color[1] == DC[1] and PF.dropLine.color[3] == DC[3], "the drop line isn't the dragged colour")
		py = InRow(1)
		PF.scripts.OnUpdate(PF)
		assert(Is(lifted.rim[1], 1) and not target.rim[1].shown,
			"back over its own place: not lit, or the other entry still lit")
		py = InRow(4)
		PF.scripts.OnUpdate(PF)
		assert(Is(lifted.rim[1], 0.55) and Is(target.rim[1], 1), "its own place stayed lit")
	end)
	local function Copy()
		for _, f in ipairs(allFrames) do if f.pics and f.label and not f.panelRow and f.shown then return f end end
	end
	assert(Copy() and Copy().strata == "HIGH" and PanelRow("subclass:9:1").label.shown == false,
		"while the menu asks, the copy should stay where it was let go and its place stay empty")
	assert(PanelIds() == "subclass:9:1 subclass:9:2 gap subclass:9:3" and ns.Menu.frame and ns.Menu.frame.shown
		and ns.Menu.frame.head.text:find("into") and Is(PanelRow("subclass:9:3").rim[1], 1),
		"dropping onto an entry didn't ask first, or combined at once: " .. PanelIds())
	MenuChoice("Cancel").scripts.OnClick(MenuChoice("Cancel"), "LeftButton")
	RunTimers()
	assert(PanelIds() == "subclass:9:1 subclass:9:2 gap subclass:9:3" and not ns.Menu.frame.shown
		and not PanelRow("subclass:9:3").rim[1].shown, "Cancel combined, or left 9:3 lit")
	-- Dragged off the panel: the copy turns red and reads L("RemoveEntry"), back to its name over the panel again; let
	-- go off it, the entry is removed. The free-space line dragged off stays.
	do
		local function Off(v) -- off the panel is off its list too
			PF.IsMouseOver = function() return not v end
			PF.scroll.IsMouseOver = PF.IsMouseOver
		end
		PanelDrag("subclass:9:2", InRow(1), function()
			local ghost
			for _, f in ipairs(allFrames) do if f.strata == "TOOLTIP" and f.shown and f.pics then ghost = f end end
			Off(true)
			PF.scripts.OnUpdate(PF)
			assert(ghost.label.text == ns.L("RemoveEntry") and ghost.out, "off the panel, the copy doesn't read Remove")
			Off(false)
			PF.scripts.OnUpdate(PF)
			assert(ghost.label.text == "Recipe/sub9:2" and not ghost.out,
				"back over the panel, the copy doesn't read its name: " .. tostring(ghost.label.text))
			Off(true)
		end)
		PF.IsMouseOver, PF.scroll.IsMouseOver = nil, nil
		assert(PanelIds() == "subclass:9:1 gap subclass:9:3", "dragged off, not removed: " .. PanelIds())
		Click(PF.undo)
		RunTimers()
		PanelDrag("gap", InRow(1), function() Off(true) end)
		PF.IsMouseOver, PF.scroll.IsMouseOver = nil, nil
		assert(PanelIds() == "subclass:9:1 subclass:9:2 gap subclass:9:3", "Free Space dragged off moved or went")
	end
	assert(PanelRow("subclass:9:1").label.shown ~= false and not Copy(), "the dragged row stayed empty, or the copy")
	for _, r in ipairs({ PanelRow("subclass:9:1"), PanelRow("subclass:9:2"), PanelRow("subclass:9:3") }) do
		assert(Bright(r) <= 0.2, "after a drag a row's wash is too bright: " .. Bright(r))
	end
	-- Just inside 9:3's top, outside its middle: the gap above it, a move, no menu.
	PanelDrag("subclass:9:1", 600 - 5 - 3 * 42 - 3)
	assert(PanelIds() == "subclass:9:2 gap subclass:9:1 subclass:9:3" and not ns.Menu.frame.shown and not Copy(),
		"a drop near a row's top combined, or the copy stayed: " .. PanelIds())
	Click(PF.undo)
	RunTimers()
	PanelDrag("subclass:9:1", InRow(4))
	MenuChoice("Combine").scripts.OnClick(MenuChoice("Combine"), "LeftButton")
	RunTimers()
	assert(PanelIds() == "subclass:9:2 gap subclass:9:3" and not Copy(), "Combine didn't combine: " .. PanelIds())
	-- Right-click a combined entry: split, each part its own entry in its place; an undo joins them again.
	ns.Menu.frame.head.GetStringWidth = function(h) return #h.text * 10 end -- a long name: the menu as wide as it
	PanelRow("subclass:9:3").scripts.OnMouseDown(PanelRow("subclass:9:3"), "RightButton")
	ns.Menu.frame.head.GetStringWidth = nil
	assert(MenuChoice(ns.L("SplitEntry")) and MenuChoice(ns.L("RemoveEntry")), "a combined entry's menu lacks Split or Remove")
	assert(ns.Menu.frame.width >= #ns.Menu.frame.head.text * 10 + 20, "the menu is narrower than its heading: "
		.. tostring(ns.Menu.frame.width) .. " for " .. ns.Menu.frame.head.text)
	MenuChoice(ns.L("SplitEntry")).scripts.OnClick(MenuChoice(ns.L("SplitEntry")), "LeftButton")
	RunTimers()
	assert(PanelIds() == "subclass:9:2 gap subclass:9:3 subclass:9:1", "Split didn't split: " .. PanelIds())
	Click(PF.undo)
	RunTimers()
	assert(PanelIds() == "subclass:9:2 gap subclass:9:3", "Undo didn't join them again: " .. PanelIds())
	do
		-- Hovering an entry: a tooltip with its parts, each with how many of its items the bag holds, and the total.
		local tip = { lines = {} }
		local savedTip = GameTooltip
		GameTooltip = setmetatable({
			SetOwner = function(_, o) tip.owner, tip.lines, tip.shown = o, {}, false end,
			GetOwner = function() return tip.owner end,
			SetText = function(_, t) tip.title = t end,
			AddLine = function(_, t) tip.lines[#tip.lines + 1] = t end,
			AddDoubleLine = function(_, a, b) tip.lines[#tip.lines + 1] = a .. "=" .. b end,
			Show = function() tip.shown = true end,
			Hide = function() tip.shown = false end,
		}, { __index = function() return function() end end })
		-- The bag's groups here are fixed: for this, every group is the combined entry.
		local fixedGroups = B.Groups
		local joinedEntry
		for _, e in ipairs(W.CopyOrder()) do if e.rules and #e.rules == 2 then joinedEntry = e end end
		B.Groups = function() return { joinedEntry, joinedEntry, joinedEntry }, {} end
		-- and item 12 in two slots: still 3 in the bag, different items.
		local arrangeBefore, groupOfBefore = ns.BagView.Arrange, B.GroupOf
		B.GroupOf = function() return 1 end
		ns.BagView.Arrange = function()
			local held4, n4, places4 = arrangeBefore()
			held4[3] = { bag = 1, slot = 2, itemID = 12, classID = 9, subclassID = 1, count = 5 }
			return held4, n4, places4
		end
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
		local both = PanelRow("subclass:9:3")
		both.scripts.OnEnter(both)
		assert(tip.shown and tip.owner == both and table.concat(tip.lines, "|") == "Recipe/sub9:3=1|Recipe/sub9:1=2|3 in your bag.|Drag off to remove; right-click to split.",
			"the combined entry's tooltip: " .. table.concat(tip.lines, "|"))
		both.scripts.OnLeave(both)
		assert(not tip.shown, "the tooltip stayed after leaving the row")
		local none = PanelRow("subclass:9:2")
		none.scripts.OnEnter(none)
		assert(tip.shown and table.concat(tip.lines, "|") == "None in your bag.|Drag off to remove.", "an empty entry's tooltip: "
			.. table.concat(tip.lines, "|"))
		none.scripts.OnLeave(none)
		PanelRow("gap").scripts.OnEnter(PanelRow("gap"))
		assert(not tip.shown, "Free Space has a tooltip")
		-- One item in one slot.
		ns.BagView.Arrange = function()
			return { { bag = 0, slot = 2, itemID = 13, classID = 9, subclassID = 3, count = 1 } }, 4, places
		end
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
		both.scripts.OnEnter(both)
		assert(tip.lines[#tip.lines - 1] == "1 in your bag.", "one item's line: " .. tostring(tip.lines[#tip.lines - 1]))
		both.scripts.OnLeave(both)
		ns.BagView.Arrange, B.GroupOf = arrangeBefore, groupOfBefore
		GameTooltip = savedTip
		B.Groups = fixedGroups
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
	end
	-- Quest Items' two rules show as one name; anything combined into it follows, after a comma.
	local ql = ns.Entries.EntryLabel({ rules = { { kind = "flag", key = "quest" }, { kind = "class", key = 12 },
		{ kind = "subclass", key = "9:1" } } })
	assert(ql == "Quest Items, Recipe/sub9:1", "a combined Quest Items' name: " .. tostring(ql))
	assert(ns.Entries.EntryLabel({ rules = { { kind = "flag", key = "quest" }, { kind = "class", key = 12 } } })
		== "Quest Items", "Quest Items' own name")
	local joined
	for _, e in ipairs(W.CopyOrder()) do
		if e.rules and #e.rules == 2 then joined = e.rules[1].key .. "+" .. e.rules[2].key end
	end
	assert(joined == "9:3+9:1", "not combined into 9:3: " .. tostring(joined))
	Click(PF.undo)
	RunTimers()
	PanelDrag("subclass:9:1", 600 - 5 - 3 * 42 + 2) -- the gap above 9:3: below the free-space line
	assert(PanelIds() == "subclass:9:2 gap subclass:9:1 subclass:9:3", "dragging didn't move it: " .. PanelIds())
	do
		-- An item from the bag: held over the list it shows where it would land, in its group's colour, its
		-- group lit; let go there it goes back to its slot and the menu asks; let go anywhere else on the panel it
		-- only goes back. The order here: 9:2, the free-space line, 9:1, 9:3; the item held is 13, 9:3's, from 0/2.
		local cur, clears = {}, 0
		GetCursorInfo = function() return cur[1], cur[2] end
		ClearCursor = function() clears = clears + 1 cur = {} end
		local realApi = C_Container
		C_Container = setmetatable({ GetContainerItemInfo = function(bag, slot)
			return { isLocked = cur[1] ~= nil and bag == 0 and slot == 2 }
		end }, { __index = realApi })
		local items, groups = ns.BagView.LaidOut()
		local g13
		for i, it in ipairs(items) do if it.itemID == 13 then g13 = groups[i] end end
		local C13 = B.Soft(ns.BagBorders.Colours()[g13])
		local function Watch() PF.watch.scripts.OnUpdate(PF.watch) end
		local function Menu()
			local out = {}
			for _, b in ipairs(ns.Menu.frame and ns.Menu.frame.buttons or {}) do
				if b.shown and ns.Menu.frame.shown then out[#out + 1] = b end
			end
			return out
		end
		local function Choose(kind)
			for _, b in ipairs(Menu()) do
				if b.rule.kind == kind then b.scripts.OnClick(b, "LeftButton") return true end
			end
		end
		cur = { "item", 13 }
		py = 600 - 5 - 2 -- just inside 9:2's top: the gap above it
		Watch()
		assert(PF.dropLine.shown and PF.dropLine.color[1] == C13[1] and PF.dropLine.color[3] == C13[3]
			and ns.BagBorders.Lit() == g13, "a held item doesn't show where it would land in its colour, or its group isn't lit")
		py = InRow(3)
		Watch()
		local r91 = PanelRow("subclass:9:1")
		assert(not PF.dropLine.shown and r91.rim[1].color[1] == C13[1] and r91.rim[1].color[4] == 1,
			"held over an entry's middle, it isn't lit in the item's colour")
		r91.scripts.OnMouseDown(r91, "LeftButton")
		assert(not PF.list.Dragging() and not PF.scripts.OnUpdate, "a click with an item held started a row's drag")
		r91.scripts.OnReceiveDrag(r91)
		r91.scripts.OnMouseUp(r91) -- the same release: taken once
		assert(clears == 1 and #Menu() > 0 and ns.Menu.frame.head.text == "Add to this entry as:",
			"let go on an entry: not put back once, or no menu: " .. clears)
		-- While the menu asks, holding an item again changes nothing shown.
		cur = { "item", 13 }
		py = 600 - 5 - 2
		Watch()
		assert(not PF.dropLine.shown and r91.rim[1].color[1] == C13[1], "the menu's target changed while it asked")
		cur = {}
		Watch()
		assert(Choose("item"), "no choice of the item itself")
		RunTimers()
		local into
		for _, e in ipairs(W.CopyOrder()) do
			if e.rules and #e.rules == 2 then into = e.rules[1].key .. "+" .. e.rules[2].key end
		end
		assert(into == "9:1+13" and not PF.dropLine.shown, "the item wasn't added into 9:1: " .. tostring(into))
		Click(PF.undo)
		RunTimers()
		-- Between entries: a new entry there.
		cur = { "item", 13 }
		py = 600 - 5 - 2
		Watch()
		PF.list.rows[1].scripts.OnMouseUp(PF.list.rows[1]) -- picked up with a click, put down with one
		assert(clears == 2 and ns.Menu.frame.head.text == "New entry here, as:", "let go between entries: no menu")
		Choose("item")
		RunTimers()
		assert(PanelIds() == "item:13 subclass:9:2 gap subclass:9:1 subclass:9:3",
			"the item isn't a new entry at the top: " .. PanelIds())
		Click(PF.undo)
		RunTimers()
		-- Cancel: nothing added, nothing left lit.
		cur = { "item", 13 }
		Watch()
		PF.scripts.OnReceiveDrag(PF)
		ns.Popup.Close()
		assert(PanelIds() == "subclass:9:2 gap subclass:9:1 subclass:9:3" and not PF.dropLine.shown,
			"cancelling added it, or left the line")
		-- Let go on the panel off the list (the header): back in its slot, no menu.
		cur = { "item", 13 }
		Watch()
		local onList = PF.scroll.IsMouseOver
		PF.scroll.IsMouseOver = function() return false end
		Watch()
		assert(not PF.dropLine.shown, "the line stayed with the item off the list")
		pdown = true -- a drag's release over the header's buttons, which catch no drop: the watch sees it
		Watch()
		pdown = false
		Watch()
		assert(clears == 4 and not ns.Menu.frame.shown, "let go on the header: not put back, or a menu")
		PF.scroll.IsMouseOver = onList
		-- An item not from the bag: nothing shows, let go it's only put back.
		cur = { "item", 999 }
		Watch()
		assert(not PF.dropLine.shown, "an item from elsewhere shows a landing")
		PF.list.rows[1].scripts.OnReceiveDrag(PF.list.rows[1])
		assert(clears == 5 and not ns.Menu.frame.shown, "an item from elsewhere: not put back, or a menu")
		Watch()
		C_Container = realApi
		GetCursorInfo, ClearCursor = EmptyCursor, EmptyCursor
	end
	do
		-- The palette (Palette.lua): above the bag with the panel. A chip for each preset not in the order, then the
		-- custom rule chip; three across; a small row each: an icon of an item it would take, its name, dimmed when it
		-- would take nothing in the bag. Here the bag holds 11 and 12 (9:1's; 12 gray), 6948 (the Hearthstone, in no
		-- entry) and 13 (9:3's), and the real groups decide.
		local VB = ns.Adding
		local arrangeBefore, groupsBefore, groupOfBefore = ns.BagView.Arrange, B.Groups, B.GroupOf
		B.Groups, B.GroupOf = realGroups, realGroupOf
		ns.BagView.Arrange = function()
			return { { bag = 1, slot = 1, itemID = 11, classID = 9, subclassID = 1, count = 3 },
				{ bag = 0, slot = 1, itemID = 12, classID = 9, subclassID = 1, count = 2, quality = 0 },
				{ bag = 1, slot = 2, itemID = 6948, classID = 15, subclassID = 0, count = 1 },
				{ bag = 0, slot = 2, itemID = 13, classID = 9, subclassID = 3, count = 1 } }, 4, places
		end
		-- The bag's borders find each item's group without building Place.Explain's tables, and agree with it.
		local explained, realExplain = 0, ns.Place.Explain
		ns.Place.Explain = function(...) explained = explained + 1 return realExplain(...) end
		ns.BagView.LayOutNow()
		ns.Place.Explain = realExplain
		assert(explained == 0, "laying the bag out explained " .. explained .. " items")
		do
			local _, byRule = B.Groups()
			for i = 1, 4 do
				local item = select(1, ns.BagView.Arrange())[i]
				local levels, win = realExplain(item)
				local w = levels[win]
				local want = w.kind ~= "default" and byRule[ns.Rules.RuleKey(w.kind, w.key)] or "gap"
				assert(B.GroupOf(item, byRule) == want, "an item's group differs from Explain's: item " .. item.itemID)
			end
		end
		ns.BagPanel.Refresh()
		local PA = ns.Palette.frame
		assert(ns.Palette.IsOpen() and PA.shown, "the palette didn't open with the panel")
		local function Chips()
			local out = {}
			for _, f in ipairs(allFrames) do if f.paletteChip and f.shown then out[#out + 1] = f end end
			return out
		end
		local function Chip(name)
			for _, c in ipairs(Chips()) do if c.label.text == name then return c end end
		end
		local function Names()
			local out = {}
			for _, c in ipairs(Chips()) do out[#out + 1] = c.label.text end
			return table.concat(out, ",")
		end
		local all = {}
		for _, t in ipairs(VB.TYPES) do all[#all + 1] = VB.TypeLabel(t) end
		all[#all + 1] = ns.L("CustomRule")
		assert(Names() == table.concat(all, ","), "the palette's chips: " .. Names())
		local cs = Chips()
		assert(cs[1].lastPoint[2] == 8 and cs[2].lastPoint[2] > cs[1].lastPoint[2] and cs[4].lastPoint[2] == 8
			and cs[4].y > cs[1].y and cs[3].y == cs[1].y, "the chips aren't three across")
		local hearth, gray, recipe, custom = Chip(all[1]), Chip(VB.TypeLabel(VB.TYPES[14])), Chip(VB.TypeLabel(VB.TYPES[12])),
			Chip(ns.L("CustomRule"))
		assert(not hearth.dim and hearth.pic.shown ~= false and hearth.pic.texture == "icon6948" and not gray.dim
			and recipe.dim and recipe.pic.shown == false and not custom.dim,
			"a chip's icon, or dimmed when it would take nothing in the bag, is wrong")
		-- Hover: what it would take marked in the bag, the rest faded; a tooltip as an entry's.
		local tip = { lines = {} }
		local savedTip = GameTooltip
		GameTooltip = setmetatable({
			SetOwner = function(_, o) tip.owner, tip.lines = o, {} end,
			GetOwner = function() return tip.owner end,
			SetText = function(_, t) tip.title = t end,
			AddLine = function(_, t) tip.lines[#tip.lines + 1] = t end,
			AddDoubleLine = function(_, a, b) tip.lines[#tip.lines + 1] = a .. "=" .. b end,
			Show = function() tip.shown = true end,
			Hide = function() tip.shown = false tip.owner = nil end,
		}, { __index = savedTip })
		hearth.scripts.OnEnter(hearth)
		do
			local said = table.concat(tip.lines, "|")
			assert(tip.title == all[1] and said:find("1 in your bag.", 1, true)
				and Plain(said):find("Drag onto Disorder to give it a place.", 1, true),
				"the chip's tooltip: " .. tostring(tip.title) .. " " .. said)
			local box = BorderOf(1, 2)
			assert(ns.BagBorders.Marking() and box == "TRBL" and Pane(1, 2) == GL.STRONG_GLASS_A
				and Pane(1, 1) == GL.FADED_GLASS_A and Pane(0, 2) == GL.FADED_GLASS_A,
				"hovering a chip didn't mark what it would take, or fade the rest: " .. box)
		end
		hearth.scripts.OnLeave(hearth)
		assert(not ns.BagBorders.Marking() and not tip.shown, "leaving the chip left the bag marked, or its tooltip")
		recipe.scripts.OnEnter(recipe)
		assert(not ns.BagBorders.Marking() and table.concat(tip.lines, "|"):find("None in your bag.", 1, true),
			"a dimmed chip marked something, or its tooltip doesn't say none")
		recipe.scripts.OnLeave(recipe)
		custom.scripts.OnEnter(custom)
		assert(tip.title == ns.L("CustomRule") and not ns.BagBorders.Marking()
			and Plain(table.concat(tip.lines, "|")):find("Drag onto Disorder, then type", 1, true), "Custom's tooltip")
		custom.scripts.OnLeave(custom)
		-- Dragging a chip: shown as a row's drag is, neutral, the copy the row it would become; between entries it goes
		-- straight in and its chip goes; onto an entry, Combine or Cancel.
		local function ChipDrag(c, toY, during)
			py, pdown = 900, true
			c.scripts.OnEnter(c)
			c.scripts.OnMouseDown(c, "LeftButton")
			PA.scripts.OnUpdate(PA)
			py = toY
			PA.scripts.OnUpdate(PA)
			PA.scripts.OnUpdate(PA)
			if during then during() end
			pdown = false
			PA.scripts.OnUpdate(PA)
			c.scripts.OnLeave(c)
			RunTimers()
		end
		local function Copy()
			for _, f in ipairs(allFrames) do if f.pics and f.label and not f.panelRow and f.shown then return f end end
		end
		ChipDrag(hearth, 600 - 5 - 2, function()
			assert(Copy() and Copy().label.text == all[1] and Copy().pics[1].texture == "icon6948",
				"no copy of the chip, as a row, follows the pointer")
			assert(PF.dropLine.shown and PF.dropLine.color[1] == 0.85 and ns.BagBorders.Marking(),
				"held over the list, no neutral line, or what it would take isn't marked")
		end)
		assert(PanelIds() == "item:6948 subclass:9:2 gap subclass:9:1 subclass:9:3" and not Chip(all[1]) and not Copy()
			and not ns.BagBorders.Marking() and not PF.dropLine.shown,
			"between entries: not added at once, its chip still there, or something left: " .. PanelIds())
		Click(PF.undo)
		RunTimers()
		assert(Chip(all[1]), "Undo didn't bring the chip back")
		local grayName = gray.label.text
		ChipDrag(gray, InRow(3), function()
			assert(PanelRow("subclass:9:1").rim[1].color[1] == 0.85, "the entry it would join isn't lit")
		end)
		assert(ns.Menu.frame.shown and ns.Menu.frame.head.text == "Combine " .. grayName .. " into "
			.. ns.Entries.EntryLabel(PanelRow("subclass:9:1").entry) .. "?" and Copy(),
			"onto an entry: no Combine or Cancel, or the copy went: " .. tostring(ns.Menu.frame.head.text))
		MenuChoice("Cancel").scripts.OnClick(MenuChoice("Cancel"), "LeftButton")
		RunTimers()
		assert(PanelIds() == "subclass:9:2 gap subclass:9:1 subclass:9:3" and not Copy() and Chip(grayName),
			"Cancel added it, or left the copy")
		ChipDrag(Chip(grayName), InRow(3))
		MenuChoice("Combine").scripts.OnClick(MenuChoice("Combine"), "LeftButton")
		RunTimers()
		do
			local joined
			for _, e in ipairs(W.CopyOrder()) do
				if e.rules and #e.rules == 2 then joined = tostring(e.rules[1].key) .. "+" .. tostring(e.rules[2].key) end
			end
			assert(joined == "9:1+gray" and not Chip(grayName) and not Copy(), "Combine didn't add it: " .. tostring(joined))
		end
		Click(PF.undo)
		RunTimers()
		-- Custom: the editor where it lands, the landing kept shown; what it matches marked in the bag as it's typed.
		do
			local realMatches = ns.Custom.Matches
			ns.Custom.Matches = function(_, id) return id == 6948 end
			ChipDrag(Chip(ns.L("CustomRule")), 600 - 5 - 2)
			local ed = ns.CustomEditor.frame
			assert(ed and ed.shown and PF.dropLine.shown and Copy(), "Custom: no editor, or the landing or copy went")
			ed.boxes.contains:SetText("hearth")
			ed.boxes.contains.scripts.OnTextChanged(ed.boxes.contains)
			assert(ns.BagBorders.Marking() and BorderOf(1, 2) == "TRBL" and Pane(1, 1) == GL.FADED_GLASS_A,
				"what the Custom matches isn't marked in the bag")
			ns.Popup.Close()
			assert(not ed.shown and not ns.BagBorders.Marking() and not PF.dropLine.shown and not Copy(),
				"closing the editor left the bag marked, the landing or the copy")
			ns.Custom.Matches = realMatches
		end
		-- Adding. An item's choices:
		-- the ways to add it that would move it, most specific first.
		do
			local saved = W.CopyOrder()
			W.SetOrder({ { divider = true } })
			local linen
			for _, it in ipairs(contents) do if it and it.itemID == 2589 then linen = it end end
			local names = {}
			for _, m in ipairs(VBm.Movers(linen)) do names[#names + 1] = m.kind .. ":" .. tostring(m.key) end
			assert(table.concat(names, " ") == "item:2589 subclass:7:5 class:7", "Linen Cloth's choices: "
				.. table.concat(names, " "))
			-- With Trade Goods/Cloth ordered, only what's more specific moves it: the item itself.
			W.SetOrder({ { rules = { { kind = "subclass", key = "7:5" } } }, { divider = true } })
			names = {}
			for _, m in ipairs(VBm.Movers(linen)) do names[#names + 1] = m.kind end
			assert(table.concat(names, " ") == "item", "a broader level offered: " .. table.concat(names, " "))
			W.SetOrder(saved)
			RunTimers()
		end
		-- The menu closes, nothing done, by a click outside it, a right-click on a choice, or Escape (only the menu).
		do
			local ran, closed = 0, 0
			local function Ask()
				ns.Menu.ShowChoices("Pick one", { { label = "Go", run = function() ran = ran + 1 end } },
					function() closed = closed + 1 end)
			end
			Ask()
			ns.Popup.catcher.scripts.OnClick(ns.Popup.catcher)
			Ask()
			MenuChoice("Go").scripts.OnClick(MenuChoice("Go"), "RightButton")
			Ask()
			ns.Menu.frame.SetPropagateKeyboardInput = function() end
			ns.Menu.frame.scripts.OnKeyDown(ns.Menu.frame, "ESCAPE")
			assert(ran == 0 and closed == 3 and not ns.Menu.frame.shown and PF.shown,
				"a way of cancelling ran the choice, or didn't close just the menu")
			Ask()
			MenuChoice("Go").scripts.OnClick(MenuChoice("Go"), "LeftButton")
			assert(ran == 1 and closed == 4 and not ns.Menu.frame.shown, "a choice didn't run once and close")
		end
		-- The custom rule editor: empty, Name ticked; typing counts what it would take in the bag; its add button only for
		-- a new one;
		-- cancelled as the menu is; onto an entry it joins it.
		do
			local realMatches = ns.Custom.Matches
			ns.Custom.Matches = function(key, id) return key:find("hearth") and id == 6948 or false end
			local before = W.CopyOrder()
			ns.CustomEditor.Show({ type = "gap", at = 0 })
			local ed = ns.CustomEditor.frame
			assert(ed.shown and ed.head.text == "New Custom entry here:" and ed.name.checked and not ed.tooltip.checked
				and not ed.add.enabled and ed.count.text == "Type in a box to find items.", "the editor's start")
			ed.boxes.contains:SetText("hearth")
			ed.boxes.contains.scripts.OnTextChanged(ed.boxes.contains)
			assert(ed.count.text == "1 item matches." and ed.add.enabled, "a match not counted: " .. ed.count.text)
			ed.boxes.contains:SetText("nothing")
			ed.boxes.contains.scripts.OnTextChanged(ed.boxes.contains)
			assert(ed.count.text == "0 items match." and ed.add.enabled, "no match: " .. ed.count.text)
			ed.name:SetChecked(false)
			ed.name.scripts.OnClick(ed.name)
			assert(not ed.add.enabled and ed.count.text == "Type in a box to find items.", "nothing ticked, yet Add")
			-- Cancelled: a click outside, a right-click on it, Escape; nothing added.
			ns.Popup.catcher.scripts.OnClick(ns.Popup.catcher)
			assert(not ed.shown, "a click outside didn't cancel the editor")
			ns.CustomEditor.Show({ type = "gap", at = 0 })
			ed.scripts.OnMouseDown(ed, "RightButton")
			assert(not ed.shown, "right-click didn't cancel the editor")
			ns.CustomEditor.Show({ type = "gap", at = 0 })
			ed.SetPropagateKeyboardInput = function() end
			ed.scripts.OnKeyDown(ed, "ESCAPE")
			assert(not ed.shown and #W.CopyOrder() == #before, "Escape didn't cancel, or something was added")
			-- Add: a new entry at the top.
			ns.CustomEditor.Show({ type = "gap", at = 0 })
			ed.boxes.contains:SetText("hearth")
			ed.boxes.contains.scripts.OnTextChanged(ed.boxes.contains)
			Click(ed.add)
			RunTimers()
			local top = W.CopyOrder()[1]
			assert(not ed.shown and top.rules and top.rules[1].kind == "custom" and top.rules[1].key == "n::hearth:"
				and not ns.BagBorders.Marking(), "the Custom wasn't added at the top, or marks stayed: "
				.. tostring(top.rules and top.rules[1].key))
			-- The same one again: said, no Add.
			ns.CustomEditor.Show({ type = "gap", at = 3 })
			ed.boxes.contains:SetText("HEARTH")
			ed.boxes.contains.scripts.OnTextChanged(ed.boxes.contains)
			assert(not ed.add.enabled and Plain(ed.count.text) == "This one is already in Disorder.",
				"a second copy: " .. ed.count.text)
			ns.Popup.Close()
			-- Onto an entry: it joins it.
			ns.CustomEditor.Show({ type = "onto", pos = 1 })
			assert(ed.head.text == "Add a Custom to this entry:", "onto an entry: " .. ed.head.text)
			ed.boxes.starts:SetText("leather")
			ed.boxes.starts.scripts.OnTextChanged(ed.boxes.starts)
			Click(ed.add)
			RunTimers()
			local first = W.CopyOrder()[1].rules
			assert(#first == 2 and first[2].kind == "custom" and first[2].key == "n:leather::", "not combined into the entry")
			W.SetOrder(before)
			RunTimers()
			ns.Custom.Matches = realMatches
		end
		GameTooltip = savedTip
		ns.BagView.Arrange, B.Groups, B.GroupOf = arrangeBefore, groupsBefore, groupOfBefore
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
	end
	-- The views. The tabs switch the panel between sorting, the settings and the saves; the palette dims off sorting;
	-- the settings and the saves show the real settings on the bag (editing off), sorting every group.
	do
		local LV, PA = ns.ProfilesView, DisorderItemManagerPalette
		local pages = PF.pages
		DisorderItemManagerDB.categoryBorders = nil -- borders off again: the settings and the saves must show none
		ns.BagBorders.Refresh()
		assert(ns.BagPanel.View() == "order" and pages.order.shown and not pages.profiles.shown and not pages.settings.shown
			and PF.tabs.order.locked, "the panel didn't open on Order")
		assert((PF.height or 0) >= 380, "the panel is shorter than the Options view: " .. tostring(PF.height))
		-- The tabs' labels; undo and redo only on the sorting view.
		assert(PF.tabs.order.text == ns.L("SortingTab") and PF.tabs.settings.text == ns.L("OptionsTab")
			and PF.tabs.profiles.text == ns.L("ProfilesTab"),
			"the tabs' names")
		assert(PF.undo.shown and PF.redo.shown, "no Undo or Redo on Sorting")
		Click(PF.tabs.settings)
		assert(not PF.undo.shown and not PF.redo.shown and not pages.settings.reset,
			"undo shows on the settings, or resetting all settings is still there")
		assert(ns.BagPanel.View() == "settings" and pages.settings.shown
			and not pages.order.shown and PF.tabs.settings.locked and not PF.tabs.order.locked,
			"the Options tab didn't show Options")
		assert(not ns.Display.Editing() and PA.alpha == 0.4, "on Options the bag is still being edited, or the palette "
			.. "isn't dimmed")
		-- A switch on the panel's settings draws on the bag at once: borders were off, here Glow.
		assert(AllBorders() == "none none none none", "Options: borders show though they're off: " .. AllBorders())
		do
		local glow = pages.settings.lookAlways.Glow
		glow:SetChecked(true) -- what a click does to a check button
		glow.scripts.OnClick(glow)
		assert(DisorderItemManagerDB.categoryBorders == "glow" and AllBorders() ~= "none none none none"
			and glow.checked, "a switch on the panel didn't show on the bag")
		local off = pages.settings.lookAlways[ns.L("LookNone")]
		off:SetChecked(true)
		off.scripts.OnClick(off)
		assert(DisorderItemManagerDB.categoryBorders == nil and not glow.checked, "off didn't turn them off")
		-- Picking up a chip on Options: back to Order to drop it.
		local aChip
		for _, f in ipairs(allFrames) do if f.paletteChip and f.shown then aChip = f end end
		py, pdown = 900, true
		aChip.scripts.OnMouseDown(aChip, "LeftButton")
		pdown = false
		PA.scripts.OnUpdate(PA)
		assert(ns.BagPanel.View() == "order" and ns.Display.Editing() and PA.alpha == 1,
			"picking up a chip on Options didn't switch back to Order")
		end
		-- The profiles: this character's first, highlighted, then the most recently used; each row one class icon per
		-- class among its users, its name, when it last changed and its size.
		local db = DisorderItemManagerDB
		local saved = { profiles = db.profiles, profileOf = db.profileOf, characters = db.characters,
			char = ns.Profiles.Character() }
		local real = W.CopyOrder()[1].rules[1].key
		local p1 = { id = 901, name = "Main", changed = "2026-12-16 11:48", used = 9, order = W.CopyOrder(),
			options = {}, undo = { back = {}, ahead = {} } }
		local p2 = { id = 902, name = "Alts", changed = "2026-12-15 18:02", used = 5, order = { E("9:3"), { divider = true } },
			options = {}, undo = { back = {}, ahead = {} } }
		local p3 = { id = 903, name = "Spare", changed = "2026-12-14 10:00", used = 3, order = { E("9:1"), { divider = true } },
			options = { hoverLook = "glow" }, undo = { back = {}, ahead = {} } }
		db.profiles = { p3, p2, p1 }
		db.profileOf = { ["Alba Stone"] = 901, ["Bram Hill"] = 902, ["Cora Hill"] = 902 }
		db.characters = { ["Alba Stone"] = { class = "PRIEST" }, ["Bram Hill"] = { class = "MAGE" },
			["Cora Hill"] = { class = "MAGE" } }
		CLASS_ICON_TCOORDS = { PRIEST = { 0.5, 0.75, 0.25, 0.5 }, MAGE = { 0.25, 0.5, 0, 0.25 } }
		ns.Profiles.Login("Alba Stone", "PRIEST")
		RunTimers()
		pages.profiles.scroll.GetHeight = function() return 500 end
		Click(PF.tabs.profiles)
		-- The profiles view shows the real setup, not editing's.
		assert(ns.BagPanel.View() == "profiles" and pages.profiles.shown and not ns.Display.Editing() and PA.alpha == 0.4
			and AllBorders() == "none none none none", "the profiles tab: not shown, editing the bag, or the palette not dimmed")
		assert(pages.profiles.copy.text == ns.L("CopyProfile") and pages.profiles.new.text == ns.L("NewProfile"),
			"no copy or new button")
		local function SaveRows()
			local out = {}
			for _, f in ipairs(allFrames) do if f.profileRow and f.shown and f.entry then out[#out + 1] = f end end
			table.sort(out, function(a, b) return a.y < b.y end)
			return out
		end
		local function RowOf(p) for _, r in ipairs(SaveRows()) do if r.entry == p then return r end end end
		local sr = SaveRows()
		assert(#sr == 3 and sr[1].entry == p1 and sr[2].entry == p2 and sr[3].entry == p3,
			"the rows: this character's first, then the most recently used")
		assert(sr[1].title.text == "Main" and sr[1].info.text == "Dec 16, 11:48 · 3 ordered" and sr[1].rim[1].color[1] == 1
			and sr[1].pics[1].shown and sr[1].pics[1].coords[1] == 0.5 and not sr[1].pics[2].shown,
			"this character's profile: its title, size, gold rim, or its one class icon: " .. sr[1].info.text)
		assert(sr[2].pics[1].shown and sr[2].pics[1].coords[1] == 0.25 and not sr[2].pics[2].shown
			and not sr[3].pics[1].shown, "class icons: one per class, none for a profile nobody uses")
		assert(not pages.profiles.scroll.ScrollBar.shown and sr[2].width == 306, "three profiles fit: the bar shows")
		-- Its tooltip: who uses it, then what to do, a line each, only what works on it.
		do
			local savedTip = GameTooltip
			local function TipOf(row)
				local lines = {}
				GameTooltip = setmetatable({ AddLine = function(_, t) lines[#lines + 1] = t end,
					GetOwner = function() return nil end }, { __index = function() return function() end end })
				row.scripts.OnEnter(row)
				GameTooltip = savedTip
				row.scripts.OnLeave(row)
				RunTimers()
				return table.concat(lines, "|")
			end
			assert(TipOf(sr[1]) == "Alba Stone|Left click to rename", "this character's own: " .. TipOf(sr[1]))
			assert(TipOf(sr[2]) == "Bram Hill, Cora Hill|Hover to preview|Left click to load",
				"one other characters use: " .. TipOf(sr[2]))
			assert(TipOf(sr[3]) == "Hover to preview|Left click to load|Drag out to delete", "an unused one: " .. TipOf(sr[3]))
			p3.deleted = true
			assert(TipOf(sr[3]) == "Left click to keep", "a deleted one: " .. TipOf(sr[3]))
			p3.deleted = nil
		end
		-- Pointing at a profile lays the bag out by it, named; off it, the real order again.
		local seen
		local arrangeWas = ns.BagView.Arrange
		ns.BagView.Arrange = function(...)
			local o = W.CopyOrder()
			seen = o[1] and o[1].rules and o[1].rules[1].key or "gap"
			return arrangeWas(...)
		end
		-- No gap between rows to cross (in game, the bag flickered back to the real order there): each row's hit area
		-- reaches half the gap above and below it.
		for _, r in ipairs(sr) do
			local h = r.hitInsets
			assert(h and -h[3] - h[4] >= ns.Look.ROW.GAP and -h[3] * 2 >= ns.Look.ROW.GAP
				and -h[4] * 2 >= ns.Look.ROW.GAP, "a row's hit area leaves a gap to the next")
		end
		sr[3].scripts.OnEnter(sr[3])
		assert(seen == "9:1" and ns.ProfilePreview.Current() == p3, "pointing at a profile didn't lay the bag out by it")
		assert(W.CopyOrder()[1].rules[1].key == real, "the preview changed the order")
		-- Its options too: read in place of the player's, never written.
		assert(ns.Display.HoverLook() == "glow" and ns.Display.BorderShow() == "hover" and not ns.Display.Editing()
			and db.categoryBorders == nil and db.hoverLook == nil,
			"the preview didn't show the profile's options, or wrote them")
		local banner
		for _, f in ipairs(allFrames) do if f.plate and f.label and f.strata == "HIGH" then banner = f end end
		assert(banner and banner.shown and banner.label.text == "Preview: Spare",
			"no preview banner on the bag: " .. tostring(banner and banner.label.text))
		sr[3].scripts.OnLeave(sr[3])
		sr[2].scripts.OnEnter(sr[2]) -- straight onto another: its order, no stop at the real one between
		RunTimers()
		assert(seen == "9:3" and ns.ProfilePreview.Current() == p2, "moving to another profile didn't preview it")
		sr[2].scripts.OnLeave(sr[2])
		RunTimers()
		assert(seen == real and ns.ProfilePreview.Current() == nil and not banner.shown, "off the profiles, the bag isn't back")
		assert(ns.Display.BorderStyle() == nil and ns.Display.BorderShow() == "always" and not ns.Display.Editing()
			and AllBorders() == "none none none none", "off the profiles, the player's setup isn't what shows")
		-- This character's own: nothing to preview.
		sr[1].scripts.OnEnter(sr[1])
		assert(ns.ProfilePreview.Current() == nil, "pointing at this character's own previewed it")
		sr[1].scripts.OnLeave(sr[1])
		RunTimers()
		-- A profile whose look isn't installed any more: the player's look in the preview.
		p2.options = { categoryBorders = "nope" }
		db.categoryBorders = "glass"
		sr[2].scripts.OnEnter(sr[2])
		assert(ns.Display.BorderStyle() == "glass", "a missing look in the preview: " .. tostring(ns.Display.BorderStyle()))
		sr[2].scripts.OnLeave(sr[2])
		RunTimers()
		db.categoryBorders, p2.options = nil, {}
		ns.Profiles.Store()
		local function ClickRow(row)
			Wait(1)
			py, pdown = 500, true
			row.scripts.OnMouseDown(row, "LeftButton")
			pdown = false
			pages.profiles.scripts.OnUpdate(pages.profiles)
			RunTimers()
		end
		-- A click switches to it, shared with its users, at the top now; not an undo step.
		ClickRow(RowOf(p2))
		assert(W.CopyOrder()[1].rules[1].key == "9:3" and ns.Profiles.Current() == p2 and SaveRows()[1].entry == p2,
			"a click didn't switch to the profile, or it isn't at the top")
		assert(#ns.Profiles.Users(p2) == 3 and not ns.Undo.CanUndo() and not PF.undo.shown,
			"not shared, switching was an undo step, or undo shows on the profiles")
		ClickRow(RowOf(p1))
		assert(W.CopyOrder()[1].rules[1].key == real and ns.Profiles.Current() == p1, "switching back")
		-- A click on this character's own: its name made typeable, selected; Enter keeps the typed name, Escape the old.
		ClickRow(RowOf(p1))
		local edit = RowOf(p1).edit
		assert(edit.shown and edit.text == "Main" and not RowOf(p1).title.shown, "clicking its own didn't open the name")
		edit:SetText("Mains")
		edit.scripts.OnEnterPressed(edit)
		assert(p1.name == "Mains" and not edit.shown and RowOf(p1).title.text == "Mains", "Enter didn't rename it")
		ClickRow(RowOf(p1))
		edit:SetText("Oops")
		edit.scripts.OnEscapePressed(edit)
		assert(p1.name == "Mains", "Escape renamed it")
		-- Copy: the setup in use as a profile named after it, switched to, its name open to type in.
		Click(pages.profiles.copy)
		local c = ns.Profiles.Current()
		assert(c ~= p1 and c.name == ns.L("CopyOfName"):format("Mains") and W.CopyOrder()[1].rules[1].key == real,
			"a copy: not switched to, its name, or its setup")
		assert(SaveRows()[1].entry == c and SaveRows()[1].edit.shown, "the copy's name isn't open to type in")
		SaveRows()[1].edit.scripts.OnEnterPressed(SaveRows()[1].edit)
		-- New: blank, named after the character, switched to, its name open.
		Click(pages.profiles.new)
		RunTimers()
		local n = ns.Profiles.Current()
		assert(n.name == "Alba Stone" and #W.CopyOrder() == 1 and PanelIds() == "gap" and SaveRows()[1].edit.shown,
			"a new profile: its name, blank, or its name not open: " .. n.name)
		SaveRows()[1].edit.scripts.OnEnterPressed(SaveRows()[1].edit)
		ClickRow(RowOf(p1))
		-- Dragged off the panel: red, L("DeleteProfile"); let go there, deleted: greyed, a click brings it back. One
		-- any character uses: grey, who uses it on two lines in place of its icons, and it stays.
		local realWidth, realStringWidth = Methods.GetWidth, Methods.GetStringWidth
		Methods.GetWidth = function(o) return o.width or 300 end
		Methods.GetStringWidth = function(o) return #o.text * 6 end
		local lastCopy
		local function DragOff(p, off)
			local row = RowOf(p)
			py, pdown = 500, true
			row.scripts.OnMouseDown(row, "LeftButton")
			py = 400
			PF.IsMouseOver = function() return not off end
			pages.profiles.scripts.OnUpdate(pages.profiles)
			pages.profiles.scripts.OnUpdate(pages.profiles)
			local g
			for _, f in ipairs(allFrames) do if f.strata == "TOOLTIP" and f.shown and f.pics then g = f end end
			local word, state = g and g.label.text, g and g.out
			lastCopy = g
			pdown = false
			pages.profiles.scripts.OnUpdate(pages.profiles)
			PF.IsMouseOver = nil
			return word, state
		end
		Wait(1)
		assert(DragOff(p3, false) == "Spare" and not p3.deleted, "over the panel: not its name, or deleted")
		local word, state = DragOff(p3, true)
		assert(word == ns.L("DeleteProfile") and state == "out" and p3.deleted, "dragged off: not red Delete, or not deleted")
		assert(RowOf(p3).tag.text == "Deleted", "a deleted profile isn't marked")
		word, state = DragOff(p2, true)
		assert(word == ns.L("InUseBy"):format("Bram Hill, Cora Hill") and state == "refused" and not p2.deleted,
			"a profile in use: not grey, not who uses it, or deleted: " .. tostring(word))
		local shownPics = 0
		for _, pic in ipairs(lastCopy.pics) do if pic.shown then shownPics = shownPics + 1 end end
		assert(shownPics == 0 and lastCopy.second.shown and lastCopy.second.text == "",
			"a refused copy still shows its icons, or has no second line")
		word = DragOff(p1, true)
		assert(word == ns.L("InUseBy"):format("Alba Stone") and not p1.deleted, "this character's own was deleted")
		Methods.GetWidth, Methods.GetStringWidth = realWidth, realStringWidth
		-- Names that don't fit: whole names on the first line after the word, then the second, then "+N".
		do
			local Fit, names = ns.DragCopy.Fit, { "Alba Stone", "Bram Hill", "Cora Hill", "Dax Moor", "Edda Fen" }
			local word = ns.L("InUseBy")
			local function Width(t) return #t end
			local a, b = Fit(word, names, word:len() + 19, Width)
			assert(a == word:format("Alba Stone, Bram Hill") and b == "Cora Hill, Dax Moor, Edda Fen",
				"names over two lines: " .. a .. " / " .. b)
			a, b = Fit(word, names, word:len() + 12, Width)
			assert(a == word:format("Alba Stone") and b == "Bram Hill, Cora Hill +2", "the rest as +N: " .. a .. " / " .. b)
			a, b = Fit(word, names, word:len() - 3, Width)
			assert(a == word:format("") and b == "+5", "nothing fits: " .. a .. " / " .. b)
		end
		ClickRow(RowOf(p3))
		assert(not p3.deleted and ns.Profiles.Current() == p1, "a click didn't bring it back, or switched to it")
		DragOff(p3, true)
		LV.Close() -- as the panel closing: deleted profiles go for good
		do
			local left = {}
			for _, p in ipairs(db.profiles) do left[p.id] = true end
			assert(not left[903] and left[902] and left[901], "closing didn't drop the deleted profile")
		end
		-- An item picked up from the bag on the profiles view: back to sorting to drop it.
		Click(PF.tabs.profiles)
		GetCursorInfo = function() return "item", 11 end
		PF.watch.scripts.OnUpdate(PF.watch)
		GetCursorInfo = function() return nil end
		assert(ns.BagPanel.View() == "order" and PA.alpha == 1, "an item picked up on the profiles didn't switch to sorting")

		ns.BagView.Arrange = arrangeWas
		db.profiles, db.profileOf, db.characters = saved.profiles or {}, saved.profileOf or {}, saved.characters or {}
		CLASS_ICON_TCOORDS = nil
	end
	-- A view from outside (Panel.AddView, a hook for outside tools): no tab, opened by name; the real setup on the bag,
	-- the palette dimmed, no undo; the sorting tab leaves it.
	do
		local view
		ns.BagPanel.AddView("Outside", function(page) view = page end)
		assert(ns.BagPanel.HasView("Outside") and not ns.BagPanel.HasView("Elsewhere"), "the outside view wasn't added")
		ns.BagPanel.OpenView("Outside")
		assert(ns.BagPanel.View() == "Outside" and view and view.shown and not PF.pages.order.shown
			and not PF.tabs.Outside and not ns.Display.Editing() and not PF.undo.shown
			and DisorderItemManagerPalette.alpha == 0.4, "an outside view: not shown, or a tab, editing, or Undo")
		Click(PF.tabs.order)
		assert(ns.BagPanel.View() == "order" and not view.shown, "the Sorting tab didn't leave an outside view")
	end
	GetCursorPosition, IsMouseButtonDown = savedCursor, savedDown
	-- A change from anywhere else (here the rules directly, as the window would) redraws it too.
	W.SetOrder({ E("9:3"), { divider = true } })
	RunTimers()
	assert(PanelIds() == "subclass:9:3 gap", "a change elsewhere didn't redraw the panel: " .. PanelIds())
	-- The bag closing closes it: editing ends, the borders go back to the settings (off). The undo history is the
	-- profile's: it stays.
	local couldUndo = ns.Undo.CanUndo()
	combined.OnHide(combined)
	assert(not PF.shown and not ns.Display.Editing(), "the bag closed, the panel didn't")
	assert(couldUndo and ns.Undo.CanUndo(), "closing the panel lost the undo history")
	assert(not ns.Palette.IsOpen(), "the bag closed, the palette didn't")
	assert(AllBorders() == "none none none none", "borders left on after the panel closed: " .. AllBorders())
	-- In combat it doesn't open, and the toggle (the gear, /dim) says so.
	InCombatLockdown = function() return true end
	ns.lastPrint = nil
	ns.BagPanel.Toggle()
	assert(not PF.shown and ns.lastPrint and ns.lastPrint:find("closed during combat"), "opened in combat")
	InCombatLockdown = function() return false end
	ns.BagPanel.Toggle()
	assert(PF.shown, "the toggle didn't open the panel")
	ns.BagPanel.Toggle()
	assert(not PF.shown, "the toggle didn't close the panel")
	W.SetOrder(savedOrder)
	RunTimers()
	print("bag panel OK")
	B.Groups, B.GroupOf, ns.Rules.HasEntries = realGroups, realGroupOf, realHas
	ns.BagView.Arrange = realArrange
	print("category borders on the bag OK")
	-- Hiding the game's quest borders (BagView.lua). The game's UpdateQuestItem, as in its source: a "!"
	-- for an item that starts a quest, its gold border for a quest item. 0/1 is a quest item, 0/2 starts a quest, 0/3
	-- is of the Quest type but not marked by the game, 0/4 is something else, 0/5 is empty. One button was made before
	-- Setup hooked the mixin (its method is the game's own); the rest after (they copy the hooked one).
	local BANG, BORDER = "bang", "border"
	TEXTURE_ITEM_QUEST_BANG, TEXTURE_ITEM_QUEST_BORDER = BANG, BORDER
	local questOf = { { isQuestItem = true }, { questID = 5, isActive = false }, {}, {}, {} }
	local realContainer = C_Container
	C_Container = { GetContainerItemQuestInfo = function(_, slot) return questOf[slot] end }
	ContainerFrameItemButtonMixin = { UpdateQuestItem = function(self, isQuestItem, questID, isActive)
		if questID and not isActive then
			self.IconQuestTexture:SetTexture(TEXTURE_ITEM_QUEST_BANG)
			self.IconQuestTexture:Show()
		elseif questID or isQuestItem then
			self.IconQuestTexture:SetTexture(TEXTURE_ITEM_QUEST_BORDER)
			self.IconQuestTexture:Show()
		else
			self.IconQuestTexture:Hide()
		end
	end }
	local function QuestButton(slot)
		local b = NewObj()
		b.GetBagID, b.GetID = function() return 0 end, function() return slot end
		b.IconQuestTexture = NewObj()
		b.UpdateQuestItem = ContainerFrameItemButtonMixin.UpdateQuestItem
		return b
	end
	local qButtons = { QuestButton(1) }
	ns.BagView.hooked = nil
	ContainerFrameCombinedBags = { Items = qButtons, UpdateItemLayout = function() end }
	ns.BagView.Setup()
	for slot = 2, 5 do
		qButtons[slot] = QuestButton(slot)
	end
	local function GameUpdate() -- the bag updates: the game sets every button's quest texture
		for slot, b in ipairs(qButtons) do
			local q = questOf[slot]
			b:UpdateQuestItem(q.isQuestItem, q.questID, q.isActive)
		end
	end
	local function Seen()
		local out = {}
		for slot, b in ipairs(qButtons) do
			out[slot] = b.IconQuestTexture.shown and b.IconQuestTexture.texture or "-"
		end
		return table.concat(out, " ")
	end
	local function Expect(want, what)
		assert(Seen() == want, what .. ": " .. Seen())
	end
	DisorderItemManagerDB.hideGameQuestBorders = false -- switched off: the game's own
	ns.QuestBorders.Refresh() -- a layout: the button made before Setup gets its own hook
	GameUpdate()
	Expect("border bang - - -", "switched off: not the game's own borders")
	DisorderItemManagerDB.hideGameQuestBorders = nil -- the default: hidden
	ns.QuestBorders.Refresh()
	Expect("- bang - - -", "hiding the game's: the border not hidden, or the ! hidden")
	GameUpdate()
	Expect("- bang - - -", "hiding the game's: the game's next update shows its border again")
	DisorderItemManagerDB.hideGameQuestBorders = false
	ns.QuestBorders.Refresh()
	Expect("border bang - - -", "the game's border not back when switched off again")
	DisorderItemManagerDB.hideGameQuestBorders = nil
	for _, b in ipairs(qButtons) do
		assert(not b.DisorderQuestBorder, "a per-item border of Disorder's own")
	end
	print("hide the game's quest borders OK")
	-- What arrives glows until pointed at (NewItems.lua): a slot newly taken by an item whose count in the bags went up.
	-- Not at login, not a stack that grew, not a split, move or sale, not what a bag put in brings. The glow is the
	-- game's own texture and animations on the button; the game's redraw is followed by ours, and with the game's glow
	-- not hidden, the game's is left alone.
	do
		local contents, size = { [0] = { { 101, 5 } } }, { [0] = 4 }
		C_Container = { GetContainerNumSlots = function(bag) return size[bag] or 0 end,
			GetContainerItemInfo = function(bag, slot)
				local it = contents[bag] and contents[bag][slot]
				return it and { itemID = it[1], stackCount = it[2], quality = 1 }
			end }
		local function Anim()
			return { playing = false, Play = function(a) a.playing = true end, Stop = function(a) a.playing = false end,
				IsPlaying = function(a) return a.playing end }
		end
		local gameNew = {} -- slot -> the game calls it new
		ContainerFrameItemButtonMixin = { UpdateNewItem = function(self)
			if gameNew[self:GetID()] then
				self.NewItemTexture:Show() self.flashAnim:Play() self.newitemglowAnim:Play()
			else
				self.NewItemTexture:Hide() self.flashAnim:Stop() self.newitemglowAnim:Stop()
			end
		end }
		local function NewButton(slot)
			local b = NewObj()
			b.GetBagID, b.GetID = function() return 0 end, function() return slot end
			b.NewItemTexture, b.flashAnim, b.newitemglowAnim = NewObj(), Anim(), Anim()
			b.NewItemTexture.shown = false
			b.UpdateNewItem = ContainerFrameItemButtonMixin.UpdateNewItem -- made before Setup: its own hook comes later
			return b
		end
		local nb = { NewButton(1), NewButton(2), NewButton(3), NewButton(4) }
		ContainerFrameCombinedBags = { Items = nb, UpdateItemLayout = function() end,
			UpdateItems = function(f) for _, b in ipairs(f.Items) do b:UpdateNewItem() end end }
		ns.BagView.hooked = nil
		ns.BagView.Setup()
		local function Glows()
			local out = {}
			for i, b in ipairs(nb) do
				local on = b.NewItemTexture.shown and b.newitemglowAnim.playing and b.flashAnim.playing
				out[i] = on and "G" or "-"
			end
			return table.concat(out)
		end
		local function Bags(want, what)
			ns.NewItems.Scan()
			assert(Glows() == want, what .. ": " .. Glows())
		end
		Bags("----", "at login, what the bags hold glows")
		contents[0][2] = { 202, 1 }
		Bags("-G--", "a looted item in its own slot doesn't glow")
		contents[0][1] = { 101, 8 }
		Bags("-G--", "a stack that grew glows")
		contents[0][1], contents[0][3] = { 101, 20 }, { 101, 3 }
		Bags("-GG-", "topped up and the rest in a slot of its own: not just the new slot glowing")
		nb[2].scripts.OnEnter(nb[2])
		assert(Glows() == "--G-" and not ns.NewItems.IsNew(0, 2), "pointing at it didn't put it out: " .. Glows())
		contents[0][1], contents[0][4] = { 101, 10 }, { 101, 10 }
		Bags("--G-", "a split glows")
		contents[0][3] = nil
		Bags("----", "a slot sold from still glows")
		contents[0][2], contents[0][3] = nil, { 202, 1 }
		Bags("----", "an item moved glows")
		-- The game's redraw: its own glow hidden, ours shown again.
		contents[0][2] = { 303, 1 }
		Bags("-G--", "a second loot doesn't glow")
		gameNew[3] = true
		ContainerFrameCombinedBags:UpdateItems()
		assert(Glows() == "-G--", "after the game's redraw: its glow shows, or ours went: " .. Glows())
		-- A bag put in: what it brings isn't new; what glowed still does.
		size[1], contents[1] = 2, { { 404, 1 } }
		Bags("-G--", "a bag put in made its items new, or put out what glowed")
		-- Settings: the addon's glow off, then on; the game's not hidden: ours out, the game's own back on its redraw.
		DisorderItemManagerDB.newItemGlow = false
		ns.NewItems.Refresh()
		assert(Glows() == "----", "the addon's glow switched off still glows: " .. Glows())
		DisorderItemManagerDB.newItemGlow = nil
		ns.NewItems.Refresh()
		assert(Glows() == "-G--", "the addon's glow back on: " .. Glows())
		DisorderItemManagerDB.hideGameNewItems = false
		ns.NewItems.Refresh()
		assert(Glows() == "----", "the game's glow shown again, ours still on: " .. Glows())
		ContainerFrameCombinedBags:UpdateItems()
		assert(Glows() == "--G-", "the game's glow not left alone: " .. Glows())
		DisorderItemManagerDB.hideGameNewItems = nil
		ContainerFrameCombinedBags:UpdateItems()
		assert(Glows() == "-G--", "the game's hidden again: " .. Glows())
		-- While switched off, an arrival isn't kept.
		DisorderItemManagerDB.newItemGlow = false
		contents[0][4] = { 505, 1 }
		ns.NewItems.Scan()
		DisorderItemManagerDB.newItemGlow = nil
		ns.NewItems.Refresh()
		assert(Glows() == "-G--", "an item that came while switched off glows: " .. Glows())
	end
	print("new items glow OK")
	C_Container = realContainer
	ContainerFrameItemButtonMixin, TEXTURE_ITEM_QUEST_BANG, TEXTURE_ITEM_QUEST_BORDER = nil, nil, nil
	ContainerFrameCombinedBags, hooksecurefunc, AnchorUtil = realCombined, realHook, nil
end

-- The sort button is the game's own, untouched: its click, its tooltip and its art stay. The gear sits just left of it,
-- its size, a child of it (so it shows and moves with it), and opens the bag panel; red in combat, nothing opening.
do
	local blizzardSorts = 0
	local function blizzardSort() blizzardSorts = blizzardSorts + 1 end
	local sortButton = NewObj()
	sortButton.GetSize = function() return 28, 26 end
	sortButton.GetCenter = function() return 0, 0 end
	sortButton:SetScript("OnClick", blizzardSort)
	local art = NewObj()
	sortButton.GetNormalTexture = function() return art end
	sortButton.GetPushedTexture, sortButton.GetHighlightTexture = function() end, function() end
	sortButton.GetDisabledTexture = function() end
	BagItemAutoSortButton = sortButton
	local realToggle, toggled = ns.BagPanel.Toggle, 0
	ns.BagPanel.Toggle = function() toggled = toggled + 1 end
	local realSorted, sorted = ns.BagLive.Sorted, 0
	ns.BagLive.Sorted = function() sorted = sorted + 1 end
	ns.SortButton.Setup()
	local gear = ns.SortButton.Gear()
	assert(gear and gear.parent == sortButton, "no gear, or it isn't the sort button's")
	assert(not sortButton.scripts.OnEnter and art.alpha == nil,
		"the game's sort button was taken over: its click, its tooltip or its art")
	local p = gear.lastPoint
	assert(p and p[1] == "RIGHT" and p[2] == sortButton and p[3] == "LEFT" and gear.width == 28 and gear.height == 26,
		"the gear isn't just left of the sort button, its size")
	gear.scripts.OnClick(gear, "LeftButton")
	assert(toggled == 1, "the gear didn't open the panel")
	sortButton.scripts.OnClick(sortButton, "LeftButton")
	assert(blizzardSorts == 1 and sorted == 1 and toggled == 1,
		"the sort button's click didn't sort, wasn't noted for the bag, or opened the panel")
	InCombatLockdown = function() return true end
	ns.SortButton.OnCombat(true)
	gear.scripts.OnClick(gear, "LeftButton")
	assert(toggled == 1 and gear.combatTint and gear.combatTint.shown, "the gear opened in combat, or isn't red")
	InCombatLockdown = function() return false end
	ns.SortButton.OnCombat(false)
	assert(not gear.combatTint.shown, "the gear stayed red after combat")
	ns.BagPanel.Toggle, ns.BagLive.Sorted, BagItemAutoSortButton = realToggle, realSorted, nil
	print("the sort button and the gear OK")
end
