-- Order: the settings window's Order section, the one place to arrange Sediment (user, 2026-11-25: it replaced
-- both the Weights page, where rules were numbers, and the separate Setup window).
--
-- The list shows every rule as a row, top to bottom the way the bags sort, with the Empty Space among them.
-- Drag a row to move it: press anywhere on it and move the mouse a little; Sediment watches the press itself
-- rather than WoW's drag start, which was hard to trigger (user, 2026-11-25; a grip at each row's left went
-- too, unneeded once this worked). Clicking a row outlines its items in the bags (gold) and lists ways to widen it in the right
-- column ("all Armor/Cloth", "all Armor", "all BoE Gear"; hovering a choice outlines what it would cover).
-- Items with nothing set are outlined orange and stay attached to the Empty Space (Rules.PinDefault);
-- selecting the Empty Space outlines them. While the section shows, edits only change the list: nothing in the bags
-- moves until Apply (user, 2026-11-28; Sort.HoldEdits). x removes a row: it stays greyed in
-- place with Undo until the list next changes or the section closes.
--
-- Select Mode is on whenever the list shows, until its button ("Select Mode: On") turns it off: hovering a bag
-- item lights up the row that sorts it; clicking one adds a row for it right above that row, selected.
--
-- Start Fresh (the bottom button; it asks first): save the rules to History, lay out the default order
-- (Rules.DefaultOrder), add a Created entry, and turn on Blizzard's Combined Backpack if it's off (the addon
-- sorts in its order). The first time the section opens with nothing ordered, it does that by itself (user,
-- 2026-11-27: no welcome screen). The numbers behind the rows are still stored; the page never shows them.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Ordering.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Order = {}
ns.Order = Order
local N, B, L = ns.Noun, ns.Btn, ns.L -- nouns, button names in sentences, plain words (see Text.lua)

-- Entries with gaps between them (user, 2026-12-01: adding to an entry and adding between entries were hard to tell
-- apart): on an entry adds to it, in a gap makes a new entry there. A gap above the first entry too.
local ROW_HEIGHT = 18 -- 24 left room inside each entry on top of the gap: double-spaced (in game, 2026-12-01)
local ROW_GAP = 8
local ROW_STEP = ROW_HEIGHT + ROW_GAP

-- The y offset of the line in the gap above shown row `slot + 1` (slot 0: above the first, n: below the last).
local function LineY(slot)
	return -(slot * ROW_STEP + ROW_GAP / 2)
end
local SIDE_W = 206 -- the column right of the list: the Select Mode button and the selected row's widen choices
local DRAG_START = 5 -- pixels the mouse moves, pressed on a row, before it drags
local GAP_ID = "gap" -- the Empty Space row's id
local UNSET_COLOR = { 1, 0.5, 0.1 } -- orange, like the outlines in the bags
local CLICK_GUARD = 0.3

local pane            -- the Settings page this was built into
local listW           -- the list's width
local selected        -- the selected row: a rule id, or GAP_ID
local orderList       -- the ranking list as last drawn
local rows, child = {}, nil
local ghosts = {}     -- rows removed with x, shown greyed with Undo until the section closes (see Remove)
local ghostCount = 0  -- for ghost ids
local picking = false -- Select Mode, with our click and hover handlers
local pickWanted = true -- on whenever the list shows, unless its button turned it off (until the section reopens)
local hoverRule       -- a widen choice under the mouse: outline what it would cover
local bagHover        -- the row lit up for the bag item under the mouse
local scrollToSelected = false -- after a pick or a move: bring the selected row into view
local press           -- a press on a row that may become a drag: { row, x, y }
local dragging        -- the row being dragged: its position among the shown rows
local dropTime = 0    -- the click that ends a drag isn't a click on the row
local notice          -- a one-off line under the list ("turned on Combined Backpack")
local lastDraw = 0    -- clicks on rows right after the rows changed are ignored (they may have moved)

local function RuleId(kind, key)
	return kind == "default" and "default" or (kind .. ":" .. tostring(key))
end

local function Shown()
	return pane ~= nil and pane:IsVisible()
end

-- A change to the rules: refresh what shows them, and sort now so the bags show the outcome.
local function AfterChange()
	lastDraw = GetTime() -- the rows are about to change under the mouse
	ns.Popup.Refresh()
	ns.Overlays.Refresh()
	ns.Sort.StartSoon()
end

local function UnsetCount()
	local n = 0
	for _, s in ipairs(ns.Bags.Read()) do
		if s.item and not ns.Rules.HasOwnRule(s.item) then
			n = n + 1
		end
	end
	return n
end

-- Rows ------------------------------------------------------------------------------------------------

local function RungLabel(e)
	for _, r in ipairs(e.rules) do
		if r.kind == "flag" and r.key == "quest" then
			return ns.Rules.FlagLabel("quest") -- the Quest Items row holds the quest flag and the Quest category
		end
	end
	local names, icon = {}, nil
	for _, r in ipairs(e.rules) do
		local label, ic = ns.Settings.RuleLabel(r.kind, r.key)
		names[#names + 1] = label
		icon = icon or ic
	end
	return table.concat(names, ", "), icon
end

local function IsUnsetRung(e)
	return e.rules and #e.rules == 1 and e.rules[1].kind == "default"
end

local function RowId(e)
	if e.divider then
		return GAP_ID
	end
	return RuleId(e.rules[1].kind, e.rules[1].key)
end

local function IndexOf(id)
	for i, e in ipairs(orderList or {}) do
		if not IsUnsetRung(e) and RowId(e) == id then
			return i
		end
	end
end

-- The row holding a rule (a row can hold two: Quest Items holds the quest flag and the Quest group); "not
-- set" is the Empty Space's, where those items are attached.
local function RowIdOfRule(kind, key)
	if kind == "default" then
		return GAP_ID
	end
	for _, e in ipairs(orderList or ns.Rules.PinDefault(ns.Rules.RankingList())) do
		if e.rules and not IsUnsetRung(e) then
			for _, r in ipairs(e.rules) do
				if r.kind == kind and r.key == key then
					return RowId(e)
				end
			end
		end
	end
end

-- The selected row's rule, when it holds just one (the Empty Space and two-rule rows: none).
local function SelectedRule()
	local i = selected and selected ~= GAP_ID and IndexOf(selected)
	local e = i and orderList[i]
	if e and e.rules and #e.rules == 1 then
		return e.rules[1]
	end
end

-- Would this rule decide the item? Only if nothing more specific does (ignoring the selected rule, which a
-- widen choice replaces).
local function WouldCover(rule, item)
	local sel = SelectedRule()
	for _, level in ipairs(ns.Rules.Explain(item)) do
		if level.kind == rule.kind and level.key == rule.key then
			return level.applies
		end
		local replaced = sel and level.kind == sel.kind and level.key == sel.key
		if level.applies and level.place ~= nil and not replaced then
			return false
		end
	end
	return false
end

-- Gold outlines: a hovered widen choice's items; else the selected row's items (for the Empty Space, the
-- items with nothing set, which are attached to it).
local function Focus(item)
	if hoverRule then
		return WouldCover(hoverRule, item)
	end
	if selected == GAP_ID then
		return not ns.Rules.HasOwnRule(item)
	end
	local i = selected and IndexOf(selected)
	local rung = i and orderList[i]
	if not rung or not rung.rules then
		return false
	end
	local levels, winner = ns.Rules.Explain(item)
	local won = RuleId(levels[winner].kind, levels[winner].key)
	for _, r in ipairs(rung.rules) do
		if RuleId(r.kind, r.key) == won then
			return true
		end
	end
	return false
end

-- Drag and drop -----------------------------------------------------------------------------------------
-- Drag any row, the Empty Space included; a gold line shows where it will land; the list scrolls near its
-- edges. While dragging, only the line marks the spot: the rows' hover glow is off and the dragged row is
-- dimmed (user, 2026-11-25: the glow made the line hard to see). (Move Up / Move Down went: drag does it.)

-- Where a drop at the cursor would go: 0 = above the first row ... n = below the last.
local function DropSlot()
	local _, y = GetCursorPosition()
	y = y / child:GetEffectiveScale()
	local top = child:GetTop()
	if not top then
		return nil
	end
	local slot = math.floor((top - y - ROW_GAP / 2) / ROW_STEP + 0.5)
	return math.max(0, math.min(pane.visualCount or 0, slot))
end

-- A drop line below this many visual rows (removed rows included) = below this many real rows.
local function RealSlot(visual)
	return pane.realBefore and pane.realBefore[visual] or visual
end

local function DragUpdate()
	local slot = DropSlot()
	if slot then
		pane.dropLine:ClearAllPoints()
		pane.dropLine:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(slot) + 1)
		pane.dropLine:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(slot) + 1)
		pane.dropLine:Show()
	end
	local _, y = GetCursorPosition()
	y = y / pane.scroll:GetEffectiveScale()
	local top, bottom = pane.scroll:GetTop(), pane.scroll:GetBottom()
	if top and bottom then
		local cur, range = pane.scroll:GetVerticalScroll(), pane.scroll:GetVerticalScrollRange()
		if y > top - ROW_HEIGHT and cur > 0 then
			pane.scroll:SetVerticalScroll(math.max(0, cur - 4))
		elseif y < bottom + ROW_HEIGHT and cur < range then
			pane.scroll:SetVerticalScroll(math.min(range, cur + 4))
		end
	end
end

local function DragLook(on)
	for _, row in ipairs(rows) do
		local glow = row:GetHighlightTexture()
		if glow then
			glow:SetAlpha(on and 0 or 1)
		end
		row:SetAlpha(on and row.position == dragging and 0.4 or 1)
	end
end

local function DragStop()
	press = nil
	pane:SetScript("OnUpdate", nil)
	if not dragging then
		return
	end
	DragLook(false)
	local from, slot = dragging, DropSlot()
	dragging, dropTime = nil, GetTime()
	pane.dropLine:Hide()
	if slot then
		slot = RealSlot(slot)
		-- A slot just above or just below the row itself leaves it where it is.
		local to = slot < from - 1 and slot + 1 or slot > from and slot or nil
		if to and ns.Rules.MoveRow(from, to) then
			scrollToSelected = true
			AfterChange()
		end
	end
	Order.Refresh()
end

local function StartDrag(row)
	press = nil
	if dragging or not row.id then
		return
	end
	selected, dragging, hoverRule = row.id, row.position, nil
	Order.Refresh() -- dims the row (Refresh keeps the drag look)
end

-- Every frame while a row is pressed: drag once the mouse has moved a little, follow it, and drop when the
-- button comes up wherever the mouse is (the row may not get the release).
local function PressUpdate()
	if not IsMouseButtonDown("LeftButton") then
		DragStop()
		return
	end
	if press and not dragging then
		local x, y = GetCursorPosition()
		if math.abs(x - press.x) + math.abs(y - press.y) >= DRAG_START then
			StartDrag(press.row)
		end
	end
	if dragging then
		DragUpdate()
	end
end

local function Press(row)
	if not row.id or dragging then
		return
	end
	local x, y = GetCursorPosition()
	press = { row = row, x = x, y = y }
	pane:SetScript("OnUpdate", PressUpdate)
end

-- Removing (x) and Undo --------------------------------------------------------------------------------

-- A removed row stays greyed with Undo until the section closes (user, 2026-11-27: Undo shouldn't vanish when
-- the list changes), directly below the row that was above it (its anchor), wherever that row moves. Undo puts
-- its rules back as a row right there.
local function Remove(row)
	local i = row.id and IndexOf(row.id)
	local e = i and orderList[i]
	if not e or not e.rules or GetTime() - lastDraw < CLICK_GUARD then
		return
	end
	ghostCount = ghostCount + 1
	local ghost = { id = "ghost:" .. ghostCount, anchor = row.above, position = row.visual, rules = {} }
	ghost.label, ghost.icon = RungLabel(e)
	for _, r in ipairs(e.rules) do
		ghost.rules[#ghost.rules + 1] = { kind = r.kind, key = r.key }
		ns.Rules.RemoveRule(r.kind, r.key)
	end
	for _, g in ipairs(ghosts) do
		if g.anchor == row.id then
			g.anchor = ghost.id -- removed rows under this one now sit under its ghost
		end
	end
	ghosts[#ghosts + 1] = ghost
	if selected == row.id then
		selected = nil
	end
	AfterChange()
	Order.Refresh()
end

-- The real row a ghost sits under: its anchor, or if that's another removed row, that one's anchor, and so on
-- (nil = the top).
local function AnchorRow(ghost)
	local anchor, seen = ghost.anchor, {}
	while anchor and anchor:find("^ghost:") and not seen[anchor] do
		seen[anchor] = true
		local next
		for _, g in ipairs(ghosts) do
			if g.id == anchor then
				next = g.anchor
			end
		end
		anchor = next
	end
	return anchor
end

local function Undo(ghost)
	local list = ns.Rules.RankingList()
	-- Rules already back in the list (re-added since) aren't added twice.
	local present = {}
	for _, e in ipairs(list) do
		for _, r in ipairs(e.rules or {}) do
			present[RuleId(r.kind, r.key)] = true
		end
	end
	local rules = {}
	for _, r in ipairs(ghost.rules) do
		if not present[RuleId(r.kind, r.key)] then
			rules[#rules + 1] = { kind = r.kind, key = r.key }
		end
	end
	if #rules > 0 then
		-- Without the unset items' rule: the write puts them back next to the Empty Space.
		local clean = {}
		for _, e in ipairs(list) do
			if e.divider then
				clean[#clean + 1] = e
			else
				local keep = {}
				for _, r in ipairs(e.rules) do
					if r.kind ~= "default" then
						keep[#keep + 1] = r
					end
				end
				if #keep > 0 then
					clean[#clean + 1] = { rules = keep }
				end
			end
		end
		local anchor, at = AnchorRow(ghost), 1
		for n, e in ipairs(clean) do
			if (anchor == GAP_ID and e.divider) or (anchor and not e.divider and RowId(e) == anchor) then
				at = n + 1
			end
		end
		table.insert(clean, at, { rules = rules })
		ns.Rules.WriteRankingList(clean)
	end
	-- Removed rows that sat under this ghost now sit under the row it became (or where it sat, if nothing came
	-- back).
	local newAnchor = #rules > 0 and RuleId(rules[1].kind, rules[1].key) or ghost.anchor
	for _, g in ipairs(ghosts) do
		if g.anchor == ghost.id then
			g.anchor = newAnchor
		end
	end
	for n, g in ipairs(ghosts) do
		if g == ghost then
			table.remove(ghosts, n)
			break
		end
	end
	AfterChange()
	Order.Refresh()
end

-- Select Mode ------------------------------------------------------------------------------------------

local function OnPick(bag, slot)
	local item = ns.Bags.ReadSlot(bag, slot)
	if not item then
		return
	end
	if ns.Rules.AddRuleAbove("item", item.itemID, item) then
		AfterChange()
	end
	-- (If it already had a row, that row is just selected.)
	selected, scrollToSelected, notice, hoverRule = RuleId("item", item.itemID), true, nil, nil
	Order.Refresh()
end

-- Bring a row into view, if it isn't.
local function ScrollTo(id)
	for r, row in ipairs(rows) do
		if row:IsShown() and row.id == id then
			local rowTop, view = (r - 1) * ROW_STEP + ROW_GAP, pane.scroll:GetHeight()
			local cur = pane.scroll:GetVerticalScroll()
			if rowTop < cur then
				pane.scroll:SetVerticalScroll(rowTop)
			elseif view and view > 0 and rowTop + ROW_HEIGHT > cur + view then
				pane.scroll:SetVerticalScroll(rowTop + ROW_HEIGHT - view)
			end
			return
		end
	end
end

-- The bag item under the mouse: light up the row that sorts it (the Empty Space for items not set yet).
local function ShowBagHover()
	for _, row in ipairs(rows) do
		if row:IsShown() and row.id and row.id == bagHover then
			row:LockHighlight()
		else
			row:UnlockHighlight()
		end
	end
end

local function OnHover(bag, slot)
	local item = bag and ns.Bags.ReadSlot(bag, slot)
	bagHover = nil
	if item then
		local levels, winner = ns.Rules.Explain(item)
		bagHover = RowIdOfRule(levels[winner].kind, levels[winner].key)
	end
	ShowBagHover()
	if bagHover and not dragging then
		ScrollTo(bagHover)
	end
end

local function StopPicking()
	if picking then
		picking = false
		if ns.Overlays.IsSelecting() then
			ns.Overlays.SetSelectMode(false)
		end
	end
	bagHover = nil
end

-- Select Mode is on while the list shows, unless its button turned it off.
local function SyncPicking()
	local want = pickWanted and Shown() and not InCombatLockdown()
	if want and not picking then
		picking = true
		ns.Overlays.SetSelectMode(true, OnPick, OnHover)
	elseif not want and picking then
		StopPicking()
	end
end

local function TogglePicking()
	pickWanted = not picking
	Order.Refresh()
end

-- Ways to widen the selected row: an item to "all Armor/Cloth", "all Armor", or a flag it has ("all BoE Gear");
-- a group/part to its group. Groups and flags are as wide as it gets. A part named like its group
-- ("Quest/Quest") isn't offered: it's the group.
local function WidenChoices(rule)
	local list = {}
	local function Add(kind, key)
		-- Named exactly like the row it makes or joins (user, 2026-11-25: no "all"; hovering a choice outlines
		-- everything it would cover).
		list[#list + 1] = { kind = kind, key = key, label = (ns.Settings.RuleLabel(kind, key)) }
	end
	if rule.kind == "item" then
		local item
		for _, s in ipairs(ns.Bags.Read()) do
			if s.item and s.item.itemID == rule.key then
				item = s.item
				break
			end
		end
		local classID, subclassID
		if item then
			classID, subclassID = item.classID, item.subclassID
		else
			local _, _, _, _, _, c, sc = C_Item.GetItemInfoInstant(rule.key) -- not in the bags: no flags
			classID, subclassID = c, sc
		end
		if classID and subclassID then
			local subKey = classID .. ":" .. subclassID
			if not ns.Settings.PartSameAsGroup(subKey) then
				Add("subclass", subKey)
			end
			Add("class", classID)
		end
		if item then
			local flags = ns.Rules.ItemFlags(item)
			for _, f in ipairs(ns.Rules.FLAG_ORDER) do
				if flags[f] then
					Add("flag", f)
				end
			end
		end
	elseif rule.kind == "subclass" then
		local c = tonumber(tostring(rule.key):match("^(%d+):"))
		if c then
			Add("class", c)
		end
	end
	return list
end

local function Widen(choice)
	local rule = SelectedRule()
	if not rule or not choice then
		return
	end
	ns.Rules.ReplaceRule(rule.kind, rule.key, choice.kind, choice.key)
	hoverRule, notice = nil, nil
	orderList = ns.Rules.PinDefault(ns.Rules.RankingList())
	selected, scrollToSelected = RowIdOfRule(choice.kind, choice.key), true
	AfterChange()
	Order.Refresh()
end

-- Start Fresh ------------------------------------------------------------------------------------------

-- Sediment's top-to-bottom order is the Combined Backpack's, so Start Fresh turns Blizzard's Combined Backpack
-- on if it's off (user, 2026-11-25: when they start, never at login): the call Blizzard's own bag menu makes.
local function EnsureCombinedBackpack()
	if GetCVar("combinedBags") ~= nil and not GetCVarBool("combinedBags") then
		SetCVar("combinedBags", 1)
		return true
	end
	return false
end

-- Save the rules to History (if not saved), clear them (the order and keep-out rules), lay out the default order
-- (Hearthstone, the Empty Space, Gray Quality), and add a Created entry to History.
function Order.StartFresh()
	if InCombatLockdown() then
		return
	end
	ns.Rules.ClearAll()
	ns.Rules.DefaultOrder()
	ns.Rules.Created()
	selected, ghosts = nil, {}
	if EnsureCombinedBackpack() then
		notice = N("AddonName") .. " turned on Blizzard's Combined Backpack: it sorts in that window's order."
	end
	if ns.Options.RefreshSpecialList then
		ns.Options.RefreshSpecialList() -- keep-out rules were cleared
	end
	AfterChange()
	Order.Refresh()
end

-- Building -----------------------------------------------------------------------------------------------

local function Button(parent, text, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width or 90, 22)
	b:SetText(text)
	return b
end

local function Row(i)
	local row = rows[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, child)
	row:SetSize(listW, ROW_HEIGHT)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.selected = row:CreateTexture(nil, "BACKGROUND")
	row.selected:SetAllPoints()
	row.selected:SetColorTexture(1, 0.82, 0, 0.25)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 4, 0)
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	-- The Empty Space row: a line either side of its label.
	row.lines = {}
	for k = 1, 2 do
		local t = row:CreateTexture(nil, "ARTWORK")
		t:SetHeight(2)
		t:SetColorTexture(0.9, 0.6, 0.2, 0.9)
		row.lines[k] = t
	end
	row.lines[1]:SetPoint("LEFT", 4, 0)
	row.lines[1]:SetPoint("RIGHT", row.label, "LEFT", -6, 0)
	row.lines[2]:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
	row.lines[2]:SetPoint("RIGHT", -26, 0)
	row.remove = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.remove:SetSize(20, 20)
	row.remove:SetPoint("RIGHT", -2, 0)
	row.remove:SetScript("OnClick", function()
		Remove(row)
	end)
	row.undo = Button(row, L("UndoButton"), 60)
	row.undo:SetHeight(18)
	row.undo:SetPoint("RIGHT", -2, 0)
	row.undo:SetScript("OnClick", function()
		if row.ghost then
			Undo(row.ghost)
		end
	end)
	row:SetScript("OnClick", function(self)
		local now = GetTime()
		if self.id and not dragging and now - lastDraw >= CLICK_GUARD and now - dropTime >= CLICK_GUARD then
			selected, hoverRule, notice = self.id, nil, nil
			Order.Refresh()
		end
	end)
	-- Anywhere on the row: a press drags once the mouse moves a little (PressUpdate); a press and release in
	-- place is a click.
	row:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" then
			Press(self)
		end
	end)
	row:SetScript("OnMouseUp", function()
		if dragging then
			DragStop()
		end
	end)
	-- Hovering an entry brightens its items' run in Your Bags.
	row:SetScript("OnEnter", function(self)
		if ns.VirtualBag then
			ns.VirtualBag.SetHot(self.position)
		end
	end)
	row:SetScript("OnLeave", function()
		if ns.VirtualBag then
			ns.VirtualBag.SetHot(nil)
		end
	end)
	rows[i] = row
	return row
end

function Order.Build(page, width)
	pane = page
	Order.pane = page -- for dev/setup_check.lua
	pane.refreshers = pane.refreshers or {}
	-- Your Bags (VirtualBag.lua) along the right edge; the list and its column left of it.
	local bagW = ns.VirtualBag and ns.VirtualBag.WIDTH or 0
	local columnX = width - SIDE_W - bagW
	listW = columnX - 34

	pane.help = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pane.help:SetPoint("TOPLEFT", 4, 0)
	pane.help:SetPoint("RIGHT", -8 - bagW, 0)
	pane.help:SetJustifyH("LEFT")
	pane.help:SetText("Top to bottom, the way your bags sort. Drag a row to move it; click one to outline its items "
		.. "in your bags. Put the " .. N("LootGap") .. " where new loot should land; whatever isn't set yet stays next "
		.. "to it, outlined orange. While " .. N("SelectMode") .. " is on, hover an item in your bags to find its "
		.. "row, or click it to give it a row of its own. Nothing in your bags moves until you click "
		.. B("ApplyButton") .. ".")

	-- "N items in your bags aren't ordered yet", orange; its space is always kept, so nothing below shifts.
	pane.unset = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	pane.unset:SetPoint("TOPLEFT", pane.help, "BOTTOMLEFT", 0, -10)
	pane.unset:SetPoint("RIGHT", -8 - bagW, 0)
	pane.unset:SetHeight(16)
	pane.unset:SetJustifyH("LEFT")
	pane.unset:SetTextColor(UNSET_COLOR[1], UNSET_COLOR[2], UNSET_COLOR[3])

	local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", pane.unset, "BOTTOMLEFT", 0, -6)
	scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMLEFT", columnX - 26, 34) -- down to Start Fresh
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(listW, 100)
	scroll:SetScrollChild(child)
	pane.scroll = scroll
	pane.dropLine = child:CreateTexture(nil, "OVERLAY", nil, 7)
	pane.dropLine:SetHeight(3)
	pane.dropLine:SetColorTexture(1, 0.9, 0.3, 1)
	pane.dropLine:Hide()
	-- A drag from Your Bags: the gold that fills along the line (or under an entry) while the zones get ready.
	pane.armBar = child:CreateTexture(nil, "OVERLAY", nil, 7)
	pane.armBar:SetHeight(3)
	pane.armBar:SetColorTexture(1, 0.82, 0, 1)
	pane.armBar:Hide()
	pane.gapBand = child:CreateTexture(nil, "BACKGROUND") -- the gap under the mouse, lit: a new entry goes here
	pane.gapBand:SetHeight(ROW_GAP)
	pane.gapBand:SetColorTexture(1, 0.82, 0, 0.18)
	pane.gapBand:Hide()

	-- Right of the list: the Select Mode button, then the selected row's widen choices ("Sort Mageweave Cloth as:"
	-- and a button for each), or a one-off notice.
	local colW = SIDE_W - 16
	pane.pick = Button(pane, "", colW)
	pane.pick:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 30, 0)
	pane.pick:SetScript("OnClick", TogglePicking)
	pane.widenLabel = pane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	-- Apply: sort the bags to the list. Edits made here don't sort until then (Sort.HoldEdits).
	pane.apply = Button(pane, L("ApplyButton"), colW)
	pane.apply:SetPoint("TOPLEFT", pane.pick, "BOTTOMLEFT", 0, -6)
	pane.apply:SetScript("OnClick", function()
		ns.Sort.Apply()
		Order.Refresh()
	end)
	pane.widenLabel:SetPoint("TOPLEFT", pane.apply, "BOTTOMLEFT", 0, -18)
	pane.widenLabel:SetWidth(colW)
	pane.widenLabel:SetJustifyH("LEFT")
	pane.widen = {}
	for k = 1, 6 do
		local b = Button(pane, "", colW)
		b:SetPoint("TOPLEFT", pane.widenLabel, "BOTTOMLEFT", 0, -6 - (k - 1) * 26)
		b:SetScript("OnClick", function(self) Widen(self.choice) end)
		b:SetScript("OnEnter", function(self)
			hoverRule = self.choice
			ns.Overlays.Refresh()
		end)
		b:SetScript("OnLeave", function()
			hoverRule = nil
			ns.Overlays.Refresh()
		end)
		pane.widen[k] = b
	end

	-- Start Fresh, bottom left (asks first: it replaces your rules).
	pane.fresh = Button(pane, L("ClearAllButton"), 130)
	pane.fresh:SetHeight(24)
	pane.fresh:SetPoint("BOTTOMLEFT", 2, 4)
	pane.fresh:SetScript("OnClick", function()
		StaticPopup_Show("DISORDER_ITEMMANAGER_START_FRESH")
	end)

	if ns.VirtualBag then
		ns.VirtualBag.Build(pane)
	end
end

-- Drawing ------------------------------------------------------------------------------------------------

function Order.Refresh()
	if not pane then
		return
	end
	local n = UnsetCount()
	pane.unset:SetText(n > 0 and ("%d item%s in your bags %s ordered yet."):format(n, n == 1 and "" or "s",
		n == 1 and "isn't" or "aren't") or "")

	orderList = ns.Rules.PinDefault(ns.Rules.RankingList())
	if selected and not IndexOf(selected) then
		selected = nil
	end
	-- The shown rows: every rung but the unset items', plus ghosts (removed rows with Undo) at their places.
	local shown = {}
	for _, e in ipairs(orderList) do
		if not IsUnsetRung(e) then
			shown[#shown + 1] = { entry = e }
		end
	end
	-- Ghosts in the order they were removed, each right below its anchor (a row or an earlier ghost); a ghost
	-- whose anchor is gone keeps the place it had.
	for _, g in ipairs(ghosts) do
		local at
		if not g.anchor then
			at = 1
		else
			for n, sh in ipairs(shown) do
				local id = sh.ghost and sh.ghost.id or RowId(sh.entry)
				if id == g.anchor then
					at = n + 1
				end
			end
		end
		table.insert(shown, math.min(at or g.position or 1, #shown + 1), { ghost = g })
	end
	local k, past, position = 0, false, 0
	local realBefore = { [0] = 0 }
	local aboveId -- the id of the row just above, for Remove's anchor
	for _, s in ipairs(shown) do
		k = k + 1
		local row = Row(k)
		row.above, row.visual = aboveId, k
		aboveId = s.ghost and s.ghost.id or RowId(s.entry)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(ROW_GAP + (k - 1) * ROW_STEP))
		row:Show()
		row:SetAlpha(1)
		row.label:ClearAllPoints()
		row.ghost = s.ghost
		if s.ghost then
			row.id, row.position = nil, nil
			row.selected:Hide()
			row.lines[1]:Hide()
			row.lines[2]:Hide()
			row.icon:SetShown(s.ghost.icon ~= nil)
			if s.ghost.icon then
				row.icon:SetTexture(s.ghost.icon)
			end
			row.label:SetPoint("LEFT", 24, 0)
			row.label:SetPoint("RIGHT", -66, 0)
			row.label:SetText(s.ghost.label)
			row.label:SetTextColor(0.45, 0.45, 0.45)
			row.remove:Hide()
			row.undo:Show()
			realBefore[k] = position
		else
			local e = s.entry
			position = position + 1
			realBefore[k] = position
			row.id, row.position = RowId(e), position
			row.selected:SetShown(row.id == selected)
			row.undo:Hide()
			if e.divider then
				past = true
				row.icon:Hide()
				row.lines[1]:Show()
				row.lines[2]:Show()
				row.label:SetPoint("CENTER", -10, 0)
				row.label:SetText(L("LootGap"))
				row.label:SetTextColor(1, 0.7, 0.3)
				row.remove:Hide()
			else
				local label, icon = RungLabel(e)
				row.lines[1]:Hide()
				row.lines[2]:Hide()
				row.icon:SetShown(icon ~= nil)
				if icon then
					row.icon:SetTexture(icon)
				end
				row.label:SetPoint("LEFT", 24, 0)
				row.label:SetPoint("RIGHT", -26, 0)
				row.label:SetText(label)
				if past then
					row.label:SetTextColor(0.8, 0.7, 0.55)
				else
					row.label:SetTextColor(0.9, 0.9, 0.9)
				end
				row.remove:Show()
			end
		end
	end
	for r = k + 1, #rows do
		rows[r]:Hide()
		rows[r].id, rows[r].ghost = nil, nil
	end
	child:SetHeight(k * ROW_STEP + ROW_GAP + 4)
	pane.rowCount, pane.visualCount, pane.realBefore = position, k, realBefore
	-- Bring the selected row into view after a pick or a move.
	if scrollToSelected and selected then
		scrollToSelected = false
		ScrollTo(selected)
	end
	DragLook(dragging ~= nil) -- a redraw mid-drag keeps the dragged row dimmed
	ShowBagHover()
	SyncPicking()
	-- The state, not the action (user, 2026-11-25: "Pick from Bags" / "Stop Picking" read badly once it was
	-- on by default).
	pane.pick:SetText(L("SelectMode") .. (picking and ": On" or ": Off"))
	pane.apply:SetEnabled(ns.Sort.Unapplied())

	local rule = SelectedRule()
	local choices = rule and WidenChoices(rule) or {}
	if #choices > 0 then
		pane.widenLabel:SetText("Sort " .. RungLabel(orderList[IndexOf(selected)]) .. " as:")
		pane.widenLabel:SetTextColor(1, 0.82, 0)
	else
		pane.widenLabel:SetText(notice or "")
		pane.widenLabel:SetTextColor(0.4, 1, 0.4)
	end
	for m, b in ipairs(pane.widen) do
		b.choice = choices[m]
		b:SetShown(choices[m] ~= nil)
		if choices[m] then
			b:SetText(choices[m].label)
		end
	end
	if Shown() then
		ns.Overlays.SetHighlight(true, Focus) -- orange: not set yet; gold: the selected row's items
	end
	if ns.VirtualBag then
		ns.VirtualBag.Refresh()
	end
end

-- For Your Bags (VirtualBag.lua) --------------------------------------------------------------------------

-- What a drag from Your Bags is over in the list: the middle of an entry (add to it), or between entries (a new
-- entry after `at` of them). nil off the list.
function Order.TargetAt()
	if not pane or not pane.scroll:IsMouseOver() then
		return nil
	end
	local _, y = GetCursorPosition()
	y = y / child:GetEffectiveScale()
	local top = child:GetTop()
	if not top then
		return nil
	end
	local d = top - y - ROW_GAP -- from the first entry's top
	local k = math.floor(d / ROW_STEP) + 1
	local within = d - (k - 1) * ROW_STEP
	local row = d >= 0 and rows[k]
	local n = pane.visualCount or 0
	if row and row:IsShown() and k <= n and within < ROW_HEIGHT then
		if row.id and row.id ~= GAP_ID and not row.ghost then
			return { type = "onto", pos = row.position, row = row }
		end
		local slot = within < ROW_HEIGHT / 2 and k - 1 or k -- the Empty Space or a removed row: the nearer gap
		return { type = "gap", at = RealSlot(slot), visual = slot }
	end
	local slot = math.max(0, math.min(n, d < 0 and 0 or k)) -- the gap below entry k (or above the first)
	return { type = "gap", at = RealSlot(slot), visual = slot }
end

-- Show where a drag would land (nil hides it): a faint line between entries, or the entry lit; `filled` (0 to 1) is
-- how far the gold has filled toward the zones opening.
function Order.ShowTarget(t, filled)
	if not pane then
		return
	end
	pane.dropLine:Hide()
	pane.dropLine:SetAlpha(1)
	pane.armBar:Hide()
	pane.gapBand:Hide()
	for _, row in ipairs(rows) do
		row:UnlockHighlight()
	end
	if not t then
		ShowBagHover()
		return
	end
	pane.armBar:ClearAllPoints()
	if t.type == "gap" then
		pane.dropLine:ClearAllPoints()
		pane.dropLine:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(t.visual) + 1)
		pane.dropLine:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(t.visual) + 1)
		pane.dropLine:SetAlpha(0.35)
		pane.dropLine:Show()
		pane.armBar:SetPoint("TOPLEFT", pane.dropLine, "TOPLEFT")
		pane.gapBand:ClearAllPoints()
		pane.gapBand:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(t.visual) + ROW_GAP / 2)
		pane.gapBand:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(t.visual) + ROW_GAP / 2)
		pane.gapBand:Show()
	else
		t.row:LockHighlight()
		pane.armBar:SetPoint("BOTTOMLEFT", t.row, "BOTTOMLEFT")
	end
	pane.armBar:SetWidth(math.max(1, listW * (filled or 0)))
	pane.armBar:Show()
end

-- The order changed from Your Bags: as for any edit here.
function Order.Changed()
	AfterChange()
	Order.Refresh()
end

-- Your Bags' item under the mouse (bag, slot), or nil: light up the entry that sorts it.
function Order.HoverBagSlot(bag, slot)
	OnHover(bag, slot)
end

-- The settings window shows the section: open the bags (the outlines are the point) and draw.
function Order.OnShow()
	ns.Sort.HoldEdits(true) -- nothing moves until Apply, the first-open layout included
	if not InCombatLockdown() then
		OpenAllBags()
		-- The first open with nothing ordered lays out the default order: nothing to lose yet. Only once, so a
		-- list emptied on purpose stays empty.
		if not ns.Rules.HasEntries() and not DisorderItemManagerDB.laidOut then
			Order.StartFresh()
		end
	end
	DisorderItemManagerDB.laidOut = true
	pickWanted = true -- Select Mode is on each time the section opens
	Order.Refresh()
	ns.Overlays.SetHighlight(true, Focus)
end

-- The section or the window closes: stop picking, no outlines, removed rows are final.
function Order.OnHide()
	ns.Sort.HoldEdits(false)
	StopPicking()
	ghosts, notice, dragging, press, hoverRule = {}, nil, nil, nil, nil
	pane:SetScript("OnUpdate", nil)
	pane.dropLine:Hide()
	ns.Overlays.SetHighlight(false)
end

-- Select a rule's row and bring it into view (the popup's Settings button: the row deciding that item).
function Order.Select(kind, key)
	orderList = ns.Rules.PinDefault(ns.Rules.RankingList())
	selected = RowIdOfRule(kind, key)
	scrollToSelected, hoverRule = true, nil
	Order.Refresh()
end

-- The name of the row holding a rule, as the list shows it (the popup: "Sorted as Quest Items").
function Order.RowLabel(kind, key)
	for _, e in ipairs(ns.Rules.RankingList()) do
		for _, r in ipairs(e.rules or {}) do
			if r.kind == kind and r.key == key then
				return (RungLabel(e))
			end
		end
	end
	return (ns.Settings.RuleLabel(kind, key))
end

-- Bag changes (our own sorts among them): the not-set count and the outlines.
function Order.OnBagUpdate()
	if Shown() then
		Order.Refresh()
	end
end

-- Start Fresh from the bottom button: it asks first.
StaticPopupDialogs["DISORDER_ITEMMANAGER_START_FRESH"] = {
	text = B("ClearAllButton") .. "? Your rules are saved to " .. N("SavedRules") .. ", then cleared, the "
		.. L("KeepOutList") .. " list too, and replaced by a common order to start from.",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		ns.Order.StartFresh()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

ns.Settings.AddPage("Order", {
	build = function(page)
		Order.Build(page, ns.Settings.UI.CONTENT_W)
	end,
	onShow = Order.OnShow, -- opens the bags: the outlines are the point
	onHide = Order.OnHide,
	onWindowHide = Order.OnHide, -- removed rows are final, no outlines
	refresh = function()
		Order.Refresh()
	end,
})
