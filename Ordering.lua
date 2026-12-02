-- Order: the settings window's Ordering section, the one place to arrange Disorder (user, 2026-11-25: it replaced
-- both the Weights page, where rules were numbers, and the separate Setup window).
--
-- Two boxes (the layout pass, user 2026-12-02): Sort Order on the left, the list of every entry, top to bottom the
-- way the bags sort, with the Empty Space among them; Items on the right (VirtualBag.lua), the bags as this order
-- sorts them, where items are dragged onto the list from. Items gets the larger share, to grow into later.
-- Drag an entry to move it: press anywhere on it and move the mouse a little; Disorder watches the press itself
-- rather than WoW's drag start, which was hard to trigger (user, 2026-11-25). Items not ordered yet stay attached to
-- the Empty Space (Rules.PinDefault). x removes an entry: it stays greyed in place with Undo until the section
-- closes. Nothing in the bags moves while the window is open; closing it lets auto-sort sort (AutoSort.lua).
--
-- Start Fresh (the bottom button; it asks first): save the rules to History, lay out the default order
-- (Rules.DefaultOrder), add a Created entry, and turn on Blizzard's Combined Backpack if it's off (the addon
-- sorts in its order). The first time the section opens with nothing ordered, it does that by itself (user,
-- 2026-11-27: no welcome screen).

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
local DRAG_START = 5 -- pixels the mouse moves, pressed on a row, before it drags
local GAP_ID = "gap" -- the Empty Space row's id
local CLICK_GUARD = 0.3
local LIST_BOX_W = 380 -- the Sort Order box; Items takes the rest of the page
local BOX_GAP = 12     -- between the two boxes
local PAD = 10         -- inside a box, as in Items

local pane            -- the Settings page this was built into
local listW           -- the list's width
local orderList       -- the ranking list as last drawn
local rows, child = {}, nil
local ghosts = {}     -- rows removed with x, shown greyed with Undo until the section closes (see Remove)
local ghostCount = 0  -- for ghost ids
local bagHover        -- the row lit up for the Your Bags item under the mouse
local press           -- a press on a row that may become a drag: { row, x, y }
local dragging        -- the row being dragged: its position among the shown rows
local notice          -- a one-off line beside Start Fresh ("turned on Combined Backpack")
local lastDraw = 0    -- clicks right after the rows changed are ignored (they may have moved)

local function RuleId(kind, key)
	return kind == "default" and "default" or (kind .. ":" .. tostring(key))
end

local function Shown()
	return pane ~= nil and pane:IsVisible()
end

-- A change to the rules: the rows are about to change under the mouse. Nothing sorts until the window closes.
local function AfterChange()
	lastDraw = GetTime()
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

-- Drag and drop -----------------------------------------------------------------------------------------
-- Drag any row, the Empty Space included; a gold line shows where it will land; the list scrolls near its
-- edges. While dragging, only the line marks the spot: the rows' hover glow is off and the dragged row is
-- dimmed (user, 2026-11-25: the glow made the line hard to see).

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
	dragging = nil
	pane.dropLine:Hide()
	if slot then
		slot = RealSlot(slot)
		-- A slot just above or just below the row itself leaves it where it is.
		local to = slot < from - 1 and slot + 1 or slot > from and slot or nil
		if to and ns.Rules.MoveRow(from, to) then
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
	dragging = row.position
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

-- Hovering Your Bags --------------------------------------------------------------------------------------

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

-- The Your Bags item under the mouse: light up the row that sorts it (the Empty Space for items not set yet).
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

-- Start Fresh ------------------------------------------------------------------------------------------

-- Disorder's top-to-bottom order is the Combined Backpack's, so Start Fresh turns Blizzard's Combined Backpack
-- on if it's off (user, 2026-11-25: when they start, never at login): the call Blizzard's own bag menu makes.
local function EnsureCombinedBackpack()
	if GetCVar("combinedBags") ~= nil and not GetCVarBool("combinedBags") then
		SetCVar("combinedBags", 1)
		return true
	end
	return false
end

-- Save the rules to History (if not saved), clear them (the order and keep-out rules), lay out the default order,
-- and add a Created entry to History.
function Order.StartFresh()
	if InCombatLockdown() then
		return
	end
	ns.Rules.ClearAll()
	ns.Rules.DefaultOrder()
	ns.Rules.Created()
	ghosts = {}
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
	-- Anywhere on the row: a press drags once the mouse moves a little (PressUpdate).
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
	-- The Sort Order box, left, the page's full height: its title, its help, the list. Items (VirtualBag.lua) is
	-- the same kind of box, right of it (ns.Settings.UI.Box).
	local box = ns.Settings.UI.Box(pane, L("OrderList"))
	box:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
	box:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 0, 0) -- same x as the top: anchors that agree
	box:SetWidth(LIST_BOX_W)
	pane.listBox = box
	listW = LIST_BOX_W - PAD * 2 - 24 -- the scroll bar takes the rest

	-- Short help under the title; one anchor and a width (a second anchor at another height would stretch it).
	pane.help = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	pane.help:SetPoint("TOPLEFT", box.title, "BOTTOMLEFT", 0, -8)
	pane.help:SetWidth(LIST_BOX_W - PAD * 2)
	pane.help:SetJustifyH("LEFT")
	pane.help:SetText("Drag an entry up or down to move it.\n"
		.. "Entries above " .. N("LootGap") .. " fill your bags from the top.\n"
		.. "Entries below " .. N("LootGap") .. " fill them from the bottom.")

	-- The list, its scroll bar inside the box's right edge.
	local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", pane.help, "BOTTOMLEFT", 0, -10)
	scroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -PAD - 22, PAD)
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

	-- Start Fresh (asks first: it replaces your rules) in the header row, top right, level with the section's title
	-- above the page (user, 2026-12-02: more room for the list); the one-off notice left of it.
	pane.fresh = Button(pane, L("ClearAllButton"), 130)
	pane.fresh:SetHeight(24)
	pane.fresh:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", -2, 18) -- above the gold rule under the title
	pane.fresh:SetScript("OnClick", function()
		StaticPopup_Show("DISORDER_ITEMMANAGER_START_FRESH")
	end)
	pane.notice = pane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	pane.notice:SetPoint("RIGHT", pane.fresh, "LEFT", -12, 0)
	pane.notice:SetWidth(width - 300) -- one anchor and a width; clear of the title on the left
	pane.notice:SetJustifyH("RIGHT")
	pane.notice:SetJustifyH("LEFT")
	pane.notice:SetTextColor(0.4, 1, 0.4)

	if ns.VirtualBag then
		ns.VirtualBag.Build(pane, LIST_BOX_W + BOX_GAP, width - LIST_BOX_W - BOX_GAP)
	end
end

-- Drawing ------------------------------------------------------------------------------------------------

function Order.Refresh()
	if not pane then
		return
	end
	pane.notice:SetText(notice or "")

	orderList = ns.Rules.PinDefault(ns.Rules.RankingList())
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
	DragLook(dragging ~= nil) -- a redraw mid-drag keeps the dragged row dimmed
	ShowBagHover()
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

-- The section shows: the first open with nothing ordered lays out the default order (nothing to lose yet). Only
-- once, so a list emptied on purpose stays empty.
function Order.OnShow()
	if not InCombatLockdown() and not ns.Rules.HasEntries() and not DisorderItemManagerDB.laidOut then
		Order.StartFresh()
	end
	DisorderItemManagerDB.laidOut = true
	Order.Refresh()
end

-- The section or the window closes: removed rows are final.
function Order.OnHide()
	ghosts, notice, dragging, press, bagHover = {}, nil, nil, nil, nil
	pane:SetScript("OnUpdate", nil)
	pane.dropLine:Hide()
end

-- The name of the row holding a rule, as the list shows it (Your Bags' tooltip: "Sorted by Quest Items").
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

-- Bag changes (a sort running out of sight among them): Items, and item names.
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
	onShow = Order.OnShow,
	onHide = Order.OnHide,
	onWindowHide = Order.OnHide, -- removed rows are final
	refresh = function()
		Order.Refresh()
	end,
})
