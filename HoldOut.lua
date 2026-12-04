-- HoldOut: the Profession Bags section (user, 2026-12-04): what's held out of profession bags (the reagent bag is
-- one), worked the way Ordering is. Held out on the left: one entry per rule, in no order (groups/parts first, then
-- items, by name). Items on the right: everything the profession bags you have would take, wherever it is now (in one,
-- or in your normal bags), held-out items gathered first and coloured by their entry, the rest sand.
--
-- Drag an item onto Held out: a menu of how much to hold out (the item, or its group/part: a whole group would nearly
-- switch a reagent bag off), and a click on one holds it out. Drag an entry onto Items to let it go. Each is one change
-- for Undo, which is in the header with Redo and the Fill Profession Bags switch.
-- Greyed out in the section list with no profession bag and nothing held out (user, 2026-12-04); with something held
-- out it still opens, so it can be let go.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["HoldOut.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local HoldOut = {}
ns.HoldOut = HoldOut
local N, L = ns.Noun, ns.L

local ROW_HEIGHT, ROW_GAP = 18, 8 -- as Sort Order's entries
local ROW_STEP = ROW_HEIGHT + ROW_GAP
local LIST_BOX_W, BOX_GAP, PAD = 380, 12, 10 -- as Ordering's boxes
local DRAG_START = 5 -- pixels the mouse moves, pressed, before it drags
local REST = "rest" -- the group of items not held out: they go into a profession bag

local pane, listBox, itemsBox, scroll, child, grid, emptyText
local rows, slots = {}, {}
local hot       -- the Held out entry under the mouse (its rule key): its run brightens
local hoverKey  -- the rule key of the item under the mouse: its entry lights up
local drag      -- { item = item } or { rule = rule, label }, with x, y, started

local function RuleKey(kind, key)
	return kind .. ":" .. tostring(key)
end

-- Every hold-out rule, named as its entry: groups/parts first, then items, each by name.
local function Rules()
	local list = {}
	for _, rule in ipairs(ns.Bags.KeepOutRules()) do
		local label, whole = ns.Settings.UI.KeepOutLabel(rule)
		list[#list + 1] = { kind = rule.kind, key = rule.key, label = label, whole = whole,
			icon = rule.kind == "item" and C_Item.GetItemIconByID(rule.key) or nil }
	end
	table.sort(list, function(a, b)
		if a.whole ~= b.whole then
			return a.whole
		end
		return a.label < b.label
	end)
	return list
end

-- The rule holding an item out, if any: its own before its group/part's.
local function HeldBy(item)
	if ns.Bags.KeepOutRule("item", item.itemID) then
		return RuleKey("item", item.itemID)
	elseif ns.Bags.KeepOutRule("subclass", item.subKey) then
		return RuleKey("subclass", item.subKey)
	end
end

-- The profession bags you have (the reagent bag is one; class bags take no part: nothing is held out of them), and
-- every item one of them would take, wherever it is.
local function Eligible()
	local bags, seen, items = {}, {}, {}
	local all = ns.Bags.Read()
	for _, s in ipairs(all) do
		local info = s.info
		if info and s.zone ~= "main" and info.kind ~= "class" and not seen[s.zone] then
			seen[s.zone] = true
			bags[#bags + 1] = info
		end
	end
	for _, s in ipairs(all) do
		if s.item and not (s.info and s.info.kind == "class") then
			for _, info in ipairs(bags) do
				if ns.Bags.Fits(s.item, info) then
					items[#items + 1] = s.item
					break
				end
			end
		end
	end
	return items, #bags
end

function HoldOut.Enabled()
	for _, b in ipairs(ns.Bags.SpecialBags()) do
		if b.kind ~= "class" then
			return true
		end
	end
	return #ns.Bags.KeepOutRules() > 0
end

-- Changing what's held out: one change (Undo steps back over it), then the window and auto-sort catch up.
local function SetHeld(kind, key, on, item)
	if on and kind == "item" and item then
		ns.Rules.RememberName(key, item.name)
	end
	ns.Bags.SetKeepOut(kind, key, on)
	ns.AutoSort.Resume()
	ns.Settings.Refresh()
end

-- The ways to hold an item out that would change something: its own entry unless its group/part already holds it
-- out, and its group/part unless that's held out already.
local function Choices(item)
	local out = {}
	local bySub = ns.Bags.KeepOutRule("subclass", item.subKey)
	if not bySub and not ns.Bags.KeepOutRule("item", item.itemID) then
		out[#out + 1] = { kind = "item", key = item.itemID, label = item.name or ns.Settings.RuleLabel("item", item.itemID) }
	end
	if not bySub and item.subKey then
		out[#out + 1] = { kind = "subclass", key = item.subKey, label = (ns.Settings.RuleLabel("subclass", item.subKey)) }
	end
	for _, c in ipairs(out) do
		c.run = function()
			SetHeld(c.kind, c.key, true, item)
		end
	end
	return out
end

-- The grid --------------------------------------------------------------------------------------------------

local SlotEnter, SlotLeave, SlotDown -- below

local function Slot(i)
	return ns.VirtualBag.NewSlot(slots, grid, i, SlotEnter, SlotLeave, SlotDown)
end

function HoldOut.RefreshGrid()
	if not pane or not pane:IsVisible() then
		return
	end
	local VB = ns.VirtualBag
	local items, nBags = Eligible()
	-- Held-out items first, in their entries' order, then the rest; within each, by name, then where they are.
	local rank = {}
	for i, r in ipairs(Rules()) do
		rank[RuleKey(r.kind, r.key)] = i
	end
	local cells = {}
	for _, item in ipairs(items) do
		local g = HeldBy(item) or REST
		cells[#cells + 1] = { item = item, group = g, rank = rank[g] or math.huge }
	end
	table.sort(cells, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		local an, bn = a.item.name or "", b.item.name or ""
		if an ~= bn then
			return an < bn
		end
		if a.item.bag ~= b.item.bag then
			return (a.item.bag or 0) < (b.item.bag or 0)
		end
		return (a.item.slot or 0) < (b.item.slot or 0)
	end)
	for _, c in ipairs(cells) do
		local single = c.group:match("^item:")
		c.colour = c.group == REST and VB.SAND or single and VB.GREY or VB.ColourFor(c.group)
		c.alpha = VB.TintAlpha(c.colour)
		c.bright = hot ~= nil and c.group == hot
	end
	VB.Paint(Slot, #cells, cells, 0)
	for p = #cells + 1, #slots do
		slots[p]:Hide()
		slots[p].item = nil
	end
	grid:SetHeight(math.max(1, math.ceil(#cells / VB.COLS)) * (VB.SLOT + VB.GAP) - VB.GAP)
	emptyText:SetShown(#cells == 0)
	emptyText:SetText(nBags == 0 and "You have no profession bags." or "Nothing in your bags goes into them.")
end

function SlotEnter(self)
	local item = self.item
	if drag or not item then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if item.link then
		GameTooltip:SetHyperlink(item.link)
	else
		GameTooltip_SetTitle(GameTooltip, item.name or ("item " .. item.itemID))
	end
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	if item.isLocked then
		GameTooltip_AddErrorLine(GameTooltip, "Locked right now: it moves once the game lets go of it.")
	end
	local by = HeldBy(item)
	if by then
		local kind, key = by:match("^(%a+):(.+)$")
		GameTooltip_AddNormalLine(GameTooltip, "Held out by " .. ns.Settings.UI.KeepOutLabel(
			{ kind = kind, key = kind == "item" and tonumber(key) or key }) .. ": it stays in your normal bags.")
	else
		GameTooltip_AddNormalLine(GameTooltip, "Goes into a profession bag.")
	end
	if #Choices(item) > 0 then
		GameTooltip_AddInstructionLine(GameTooltip, "Drag onto " .. L("KeepOutList") .. " to keep it in your normal bags.")
	end
	GameTooltip:Show()
	hoverKey = by
	HoldOut.RefreshList()
end

function SlotLeave()
	if drag then
		return
	end
	GameTooltip_Hide()
	hoverKey = nil
	HoldOut.RefreshList()
end

-- Dragging ----------------------------------------------------------------------------------------------------
-- An item onto Held out, or a Held out entry onto Items. While held over the box it would go to, that box lights up;
-- letting go anywhere else does nothing.

local function Target(d)
	if d.item then
		return listBox:IsMouseOver() == true and listBox or nil
	end
	return itemsBox:IsMouseOver() == true and itemsBox or nil
end

local function ShowTarget(box)
	ns.Settings.UI.LightBox(listBox, box == listBox)
	ns.Settings.UI.LightBox(itemsBox, box == itemsBox)
end

local function DragLook()
	for _, row in ipairs(rows) do
		row:SetAlpha(drag and drag.started and drag.rule and row.rule == drag.rule and 0.4 or 1)
	end
end

local function Drop()
	pane:SetScript("OnUpdate", nil)
	local d = drag
	drag = nil
	ns.VirtualBag.GhostHide()
	DragLook()
	if not d or not d.started then
		ShowTarget(nil)
		return
	end
	local box = Target(d)
	if not box then
		ShowTarget(nil)
		return
	end
	if d.rule then
		ShowTarget(nil)
		SetHeld(d.rule.kind, d.rule.key, false) -- let go: it goes into a profession bag again
		return
	end
	-- The menu, even with one choice (as Ordering's); Held out stays lit while it's open.
	ns.VirtualBag.ShowChoices("Hold out:", Choices(d.item), function()
		ShowTarget(nil)
	end)
end

local function DragUpdate()
	if not IsMouseButtonDown("LeftButton") then
		Drop()
		return
	end
	if not drag.started then
		local x, y = GetCursorPosition()
		if math.abs(x - drag.x) + math.abs(y - drag.y) < DRAG_START then
			return
		end
		drag.started = true
		GameTooltip_Hide()
		ns.VirtualBag.GhostShow(drag.item and C_Item.GetItemIconByID(drag.item.itemID), drag.label)
		DragLook()
	end
	ns.VirtualBag.GhostMove()
	ShowTarget(Target(drag))
end

local function StartPress(d)
	if drag or InCombatLockdown() or (ns.VirtualBag.menu and ns.VirtualBag.menu:IsShown()) then
		return
	end
	d.x, d.y = GetCursorPosition()
	drag = d
	pane:SetScript("OnUpdate", DragUpdate)
end

function SlotDown(self, button)
	if button ~= "LeftButton" or not self.item or #Choices(self.item) == 0 then
		return
	end
	StartPress({ item = self.item })
end

-- The Held out list -------------------------------------------------------------------------------------------

local function Row(i)
	local row = rows[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, child)
	row:SetSize(LIST_BOX_W - PAD * 2 - 24, ROW_HEIGHT)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 4, 0)
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.label:SetPoint("LEFT", 24, 0)
	row.label:SetPoint("RIGHT", -6, 0)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	row:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and self.rule then
			StartPress({ rule = self.rule, label = self.rule.label })
		end
	end)
	row:SetScript("OnMouseUp", function()
		if drag and drag.started then
			Drop()
		end
	end)
	-- Hovering an entry brightens its items' run.
	row:SetScript("OnEnter", function(self)
		if self.rule and not drag then
			hot = RuleKey(self.rule.kind, self.rule.key)
			HoldOut.RefreshGrid()
		end
	end)
	row:SetScript("OnLeave", function()
		if hot and not drag then
			hot = nil
			HoldOut.RefreshGrid()
		end
	end)
	rows[i] = row
	return row
end

function HoldOut.RefreshList()
	if not pane then
		return
	end
	local list = Rules()
	for i, r in ipairs(list) do
		local row = Row(i)
		row.rule = r
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(ROW_GAP + (i - 1) * ROW_STEP))
		row.label:SetText(r.label)
		row.label:SetTextColor(0.9, 0.9, 0.9)
		row.icon:SetShown(r.icon ~= nil)
		if r.icon then
			row.icon:SetTexture(r.icon)
		end
		if hoverKey and RuleKey(r.kind, r.key) == hoverKey then
			row:LockHighlight()
		else
			row:UnlockHighlight()
		end
		row:Show()
	end
	for i = #list + 1, #rows do
		rows[i]:Hide()
		rows[i].rule = nil
	end
	pane.none:SetShown(#list == 0)
	child:SetHeight(#list * ROW_STEP + ROW_GAP + 4)
	pane.undo:SetEnabled(ns.Rules.CanUndo())
	pane.redo:SetEnabled(ns.Rules.CanRedo())
	pane.fill:SetChecked(ns.Bags.FillSpecialBags())
	DragLook()
end

function HoldOut.Refresh()
	HoldOut.RefreshList()
	HoldOut.RefreshGrid()
end

-- Building ----------------------------------------------------------------------------------------------------

local function Button(parent, text, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetText(text)
	return b
end

local function StepUndo(redo)
	if InCombatLockdown() then
		return
	end
	if (redo and ns.Rules.Redo() or not redo and ns.Rules.Undo()) then
		ns.Settings.Refresh()
	end
end

-- The Fill Profession Bags switch: on unless switched off (Bags.FillSpecialBags). Off, nothing is moved into a
-- profession bag; what's already in one stays and is still sorted there, and held-out items still come out.
local function SetFill(on)
	if on then
		DisorderItemManagerDB.fillSpecialBags = nil -- the default: fill
	else
		DisorderItemManagerDB.fillSpecialBags = false
	end
	ns.AutoSort.Resume()
end

function HoldOut.Build(page, width)
	pane = page
	HoldOut.pane = page -- for dev/setup_check.lua
	local UI = ns.Settings.UI

	-- Held out, left, the page's full height, as Sort Order.
	listBox = UI.Box(pane, L("KeepOutList"))
	listBox:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
	listBox:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 0, 0)
	listBox:SetWidth(LIST_BOX_W)
	pane.listBox = listBox
	pane.help = listBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	pane.help:SetPoint("TOPLEFT", listBox.title, "BOTTOMLEFT", 0, -8)
	pane.help:SetWidth(LIST_BOX_W - PAD * 2)
	pane.help:SetJustifyH("LEFT")
	pane.help:SetText("Kept in your normal bags.\n"
		.. "Drag an entry onto " .. N("VirtualBag") .. " to let it go.")
	scroll = CreateFrame("ScrollFrame", nil, listBox, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", pane.help, "BOTTOMLEFT", 0, -10)
	scroll:SetPoint("BOTTOMRIGHT", listBox, "BOTTOMRIGHT", -PAD - 22, PAD)
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(LIST_BOX_W - PAD * 2 - 24, 100)
	scroll:SetScrollChild(child)
	pane.none = child:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	pane.none:SetPoint("TOPLEFT", 4, -ROW_GAP)
	pane.none:SetText("Nothing held out yet.")

	-- Items, right: the rest of the page.
	itemsBox = UI.Box(pane, L("VirtualBag"))
	itemsBox:SetPoint("TOPLEFT", pane, "TOPLEFT", LIST_BOX_W + BOX_GAP, 0)
	itemsBox:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", LIST_BOX_W + BOX_GAP, 0)
	itemsBox:SetWidth(width - LIST_BOX_W - BOX_GAP)
	pane.itemsBox = itemsBox
	local help = itemsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	help:SetPoint("TOPLEFT", itemsBox.title, "BOTTOMLEFT", 0, -8)
	help:SetWidth(width - LIST_BOX_W - BOX_GAP - PAD * 2)
	help:SetJustifyH("LEFT")
	help:SetText("Everything your profession bags would take, wherever it is now.\n"
		.. "Drag an item onto " .. N("KeepOutList") .. " to keep it in your normal bags.")
	pane.itemsHelp = help
	grid = CreateFrame("Frame", nil, itemsBox)
	grid:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 2, -12)
	grid:SetSize(ns.VirtualBag.COLS * (ns.VirtualBag.SLOT + ns.VirtualBag.GAP), ns.VirtualBag.SLOT)
	emptyText = itemsBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	emptyText:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -12)
	pane.emptyText = emptyText

	-- The header, level with the section's title: Fill Profession Bags, then Undo and Redo at the right (as Ordering's).
	pane.redo = Button(pane, L("RedoButton"), 70)
	pane.redo:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", -2, 18)
	pane.redo:SetScript("OnClick", function()
		StepUndo(true)
	end)
	pane.undo = Button(pane, L("UndoButton"), 70)
	pane.undo:SetPoint("RIGHT", pane.redo, "LEFT", -4, 0)
	pane.undo:SetScript("OnClick", function()
		StepUndo(false)
	end)
	pane.fill = CreateFrame("CheckButton", nil, pane, "UICheckButtonTemplate")
	pane.fill:SetSize(24, 24)
	pane.fill.label = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	pane.fill.label:SetText("Fill " .. L("HoldOutSection"))
	pane.fill.label:SetPoint("RIGHT", pane.undo, "LEFT", -24, 0)
	pane.fill:SetPoint("RIGHT", pane.fill.label, "LEFT", -2, 0)
	pane.fill:SetScript("OnClick", function(self)
		SetFill(self:GetChecked() and true or false)
	end)
	pane.fill:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip_SetTitle(GameTooltip, "Fill " .. L("HoldOutSection"))
		GameTooltip_AddNormalLine(GameTooltip, "Off: " .. N("AddonName") .. " never moves anything into them. What's "
			.. "already in them stays and is still sorted there.")
		GameTooltip:Show()
	end)
	pane.fill:SetScript("OnLeave", function()
		GameTooltip_Hide()
	end)
end

-- The section or the window closes: a drag or an open menu ends, nothing changed.
function HoldOut.OnHide()
	if not pane then
		return
	end
	pane:SetScript("OnUpdate", nil)
	if drag and drag.started then
		ns.VirtualBag.GhostHide()
	end
	drag, hot, hoverKey = nil, nil, nil
	if ns.VirtualBag.CloseMenu then
		ns.VirtualBag.CloseMenu()
	end
	ShowTarget(nil)
end

-- Bag changes: the grid, while it shows.
function HoldOut.OnBagUpdate()
	if pane and pane:IsVisible() then
		HoldOut.Refresh()
	end
end

ns.Settings.AddPage("HoldOut", {
	build = function(page)
		HoldOut.Build(page, ns.Settings.UI.CONTENT_W)
	end,
	enabled = HoldOut.Enabled,
	onShow = HoldOut.Refresh,
	onHide = HoldOut.OnHide,
	onWindowHide = HoldOut.OnHide,
	refresh = HoldOut.Refresh,
})
