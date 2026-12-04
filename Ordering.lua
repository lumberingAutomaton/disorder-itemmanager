-- Order: the settings window's Ordering section, the one place to arrange Disorder (user, 2026-11-25: it replaced
-- both the Weights page, where rules were numbers, and the separate Setup window).
--
-- Two boxes (the layout pass, user 2026-12-02): Sort Order on the left, the list of every entry, top to bottom the
-- way the bags sort, with the Empty Space among them; Items on the right (VirtualBag.lua), the bags as this order
-- sorts them, where items are dragged onto the list from. Items gets the larger share, to grow into later.
-- Drag an entry to move it: press anywhere on it and move the mouse a little; Disorder watches the press itself
-- rather than WoW's drag start, which was hard to trigger (user, 2026-11-25). Items not ordered yet stay attached to
-- the Empty Space (Rules.PinDefault). Dragging an entry onto Items removes it; Undo and Redo, in the header, step through every
-- change since the window opened (Rules.Undo). Nothing in the bags moves while the window is open; closing it lets auto-sort sort (AutoSort.lua).
--
-- Reset (the header button; it asks first): save the rules to History, clear them down to just Free Space, add a
-- Created entry, and turn on Blizzard's Combined Backpack if it's off (the addon sorts in its order). The first open
-- with nothing saved only turns the Combined Backpack on: a new player starts with just Free Space and builds the
-- list from Items and its Types strip (user, 2026-12-02; until then both laid out a default order).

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
local LIST_BOX_W = 380 -- the Sort Order box; Items takes the rest of the page
local BOX_GAP = 12     -- between the two boxes
local PAD = 10         -- inside a box, as in Items

local pane            -- the Settings page this was built into
local listW           -- the list's width
local orderList       -- the ranking list as last drawn
local rows, child = {}, nil
local bagHover        -- the row lit up for the Your Bags item under the mouse
local press           -- a press on a row that may become a drag: { row, x, y }
local dragging        -- the row being dragged: its position among the shown rows
local draggingId      -- and its id
local notice          -- a one-off line beside Reset ("turned on Combined Backpack")

local function RuleId(kind, key)
	return kind == "default" and "default" or (kind .. ":" .. tostring(key))
end

local function Shown()
	return pane ~= nil and pane:IsVisible()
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

-- Removing ----------------------------------------------------------------------------------------------

-- An entry dragged onto Items goes at once (user, 2026-12-03: dragging in adds, dragging out removes), all its rules
-- in one change, so one Undo brings it back. Its items fall back to the next broader rule, or to not ordered.
local function Remove(id)
	local i = id and IndexOf(id)
	local e = i and orderList[i]
	if not e or not e.rules then
		return
	end
	local gone = {}
	for _, r in ipairs(e.rules) do
		gone[RuleId(r.kind, r.key)] = true
	end
	local keep = {}
	for _, x in ipairs(ns.Rules.CopyOrder()) do
		local rules = {}
		for _, r in ipairs(x.rules or {}) do
			if not gone[RuleId(r.kind, r.key)] then
				rules[#rules + 1] = r
			end
		end
		if x.divider or #rules > 0 then
			keep[#keep + 1] = x.divider and x or { rules = rules }
		end
	end
	ns.Rules.SetOrder(keep)
end

-- Drag and drop -----------------------------------------------------------------------------------------
-- Drag any row, the Empty Space included; a gold line shows where it will land; the list scrolls near its
-- edges. While dragging, only the line marks the spot: the rows' hover glow is off and the dragged row is
-- dimmed (user, 2026-11-25: the glow made the line hard to see).

-- Where a drop at the cursor would go: 0 = above the first row ... n = below the last.
local function DropSlot()
	if not pane.scroll:IsMouseOver() then
		return nil -- off the list: letting go there does nothing
	end
	local _, y = GetCursorPosition()
	y = y / child:GetEffectiveScale()
	local top = child:GetTop()
	if not top then
		return nil
	end
	local slot = math.floor((top - y - ROW_GAP / 2) / ROW_STEP + 0.5)
	return math.max(0, math.min(pane.rowCount or 0, slot))
end

-- Over Items, with an entry (not Free Space): letting go there removes it.
local function OverItems()
	return dragging ~= nil and draggingId ~= GAP_ID and ns.VirtualBag ~= nil and ns.VirtualBag.OverItems()
end

-- Where a dragged entry would go: "out" over Items (removed), onto another entry (combined, after the menu), or a
-- gap (moved there), as for items from Items (Order.TargetAt). Free Space only moves: anywhere along the list picks
-- the nearest gap, as before. nil: nowhere (off the list, or on the entry itself).
local function EntryTarget()
	if OverItems() then
		return "out"
	end
	if draggingId == GAP_ID then
		local slot = DropSlot()
		return slot and { type = "gap", at = slot, visual = slot }
	end
	local t = Order.TargetAt()
	if t and t.type == "onto" and t.row.id == draggingId then
		return nil
	end
	return t
end

local function DragUpdate()
	local t = EntryTarget()
	if ns.VirtualBag then
		ns.VirtualBag.ShowRemoveTarget(t == "out")
	end
	Order.ShowTarget(t ~= "out" and t or nil)
	for _, row in ipairs(rows) do -- the hover glow stays off while dragging, except on the entry it would join
		local glow = row:GetHighlightTexture()
		if glow then
			glow:SetAlpha(t ~= "out" and t and t.type == "onto" and t.row == row and 1 or 0)
		end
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
	local t = EntryTarget()
	local from, id = dragging, draggingId
	dragging, draggingId = nil, nil
	Order.ShowTarget(nil)
	if ns.VirtualBag then
		ns.VirtualBag.ShowRemoveTarget(false)
	end
	if t == "out" then
		Remove(id)
	elseif t and t.type == "gap" then
		-- A gap just above or just below the row itself leaves it where it is.
		local slot = t.at
		local to = slot < from - 1 and slot + 1 or slot > from and slot or nil
		if to then
			ns.Rules.MoveRow(from, to)
		end
	end
	Order.Refresh()
	if t and t ~= "out" and t.type == "onto" and ns.VirtualBag then
		-- Onto another entry: the menu, its one choice this entry; the target stays lit while it's open.
		local e = orderList[IndexOf(id)]
		local rules = {}
		for _, r in ipairs(e.rules) do
			rules[#rules + 1] = { kind = r.kind, key = r.key }
		end
		Order.ShowTarget(t)
		ns.VirtualBag.OfferCombine(t, rules, (RungLabel(e)))
	end
end

local function StartDrag(row)
	press = nil
	if dragging or not row.id then
		return
	end
	dragging, draggingId = row.position, row.id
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

-- Splitting -------------------------------------------------------------------------------------------------

-- A combined entry's rules each become an entry of their own, in its place, in the order they were added (user,
-- 2026-12-03: a right-click, then Split). One change, so one Undo joins them again.
local function Split(id)
	local i = id and IndexOf(id)
	local e = i and orderList[i]
	if not e or not e.rules or #e.rules < 2 then
		return
	end
	local list, out = ns.Rules.CopyOrder(), {}
	for _, x in ipairs(list) do
		if x.rules and RowId(x) == id then
			for _, r in ipairs(x.rules) do
				out[#out + 1] = { rules = { { kind = r.kind, key = r.key } } }
			end
		else
			out[#out + 1] = x
		end
	end
	ns.Rules.SetOrder(out)
	Order.Refresh()
end

-- Right-click on an entry: its menu. For now only a combined entry has one, with Split.
local function EntryMenu(row)
	local i = row.id and row.id ~= GAP_ID and IndexOf(row.id)
	local e = i and orderList[i]
	if not e or not e.rules or #e.rules < 2 or dragging or not ns.VirtualBag then
		return
	end
	local id = row.id
	ns.VirtualBag.ShowActions(row, (RungLabel(e)), { { label = L("SplitEntry"), run = function()
		Split(id)
	end } })
end

-- Undo and Redo, in the header: the rules as they were before the last change, and back again.
local function StepUndo(redo)
	if InCombatLockdown() then
		return
	end
	if (redo and ns.Rules.Redo() or not redo and ns.Rules.Undo()) then
		ns.Settings.Refresh() -- whatever shows the rules: this list, Items, History's Active entry
	end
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

-- Reset ------------------------------------------------------------------------------------------------

-- Disorder's top-to-bottom order is the Combined Backpack's, so Reset and the first open turn Blizzard's Combined
-- Backpack on if it's off (user, 2026-11-25: when they start, never at login): the call Blizzard's own bag menu
-- makes. The notice beside Reset says so.
local function EnsureCombinedBackpack()
	if GetCVar("combinedBags") ~= nil and not GetCVarBool("combinedBags") then
		SetCVar("combinedBags", 1)
		notice = N("AddonName") .. " turned on Blizzard's Combined Backpack: it sorts in that window's order."
	end
end

-- Save the rules to History (if not saved), clear them (the order and keep-out rules) down to just Free Space, and
-- add a Created entry to History.
function Order.Reset()
	if InCombatLockdown() then
		return
	end
	ns.Rules.ClearAll()
	ns.Rules.Created()
	EnsureCombinedBackpack()
	if ns.Options.RefreshSpecialList then
		ns.Options.RefreshSpecialList() -- keep-out rules were cleared
	end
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
	row.lines[2]:SetPoint("RIGHT", -4, 0)
	-- Anywhere on the row: a press drags once the mouse moves a little (PressUpdate).
	row:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" then
			Press(self)
		elseif button == "RightButton" then
			EntryMenu(self)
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
	pane.gapBand = child:CreateTexture(nil, "BACKGROUND") -- the gap under the mouse, lit: a new entry goes here
	pane.gapBand:SetHeight(ROW_GAP)
	pane.gapBand:SetColorTexture(1, 0.82, 0, 0.18)
	pane.gapBand:Hide()

	-- Reset (asks first: it replaces your rules) in the header row, top right, level with the section's title
	-- above the page (user, 2026-12-02: more room for the list); the one-off notice left of it.
	pane.fresh = Button(pane, L("ClearAllButton"), 130)
	pane.fresh:SetHeight(24)
	pane.fresh:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", -2, 18) -- above the gold rule under the title
	pane.fresh:SetScript("OnClick", function()
		StaticPopup_Show("DISORDER_ITEMMANAGER_START_FRESH")
	end)
	-- Redo and Undo left of Reset (user, 2026-12-03: for everything in the window, until it closes).
	pane.redo = Button(pane, L("RedoButton"), 70)
	pane.redo:SetHeight(24)
	pane.redo:SetPoint("RIGHT", pane.fresh, "LEFT", -16, 0)
	pane.redo:SetScript("OnClick", function()
		StepUndo(true)
	end)
	pane.undo = Button(pane, L("UndoButton"), 70)
	pane.undo:SetHeight(24)
	pane.undo:SetPoint("RIGHT", pane.redo, "LEFT", -4, 0)
	pane.undo:SetScript("OnClick", function()
		StepUndo(false)
	end)
	pane.notice = pane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	pane.notice:SetPoint("RIGHT", pane.undo, "LEFT", -12, 0)
	pane.notice:SetWidth(width - 450) -- one anchor and a width; clear of the title on the left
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
	pane.undo:SetEnabled(ns.Rules.CanUndo())
	pane.redo:SetEnabled(ns.Rules.CanRedo())
	-- The shown rows: every rung but the unset items'.
	local k, past = 0, false
	for _, e in ipairs(orderList) do
		if not IsUnsetRung(e) then
			k = k + 1
			local row = Row(k)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -(ROW_GAP + (k - 1) * ROW_STEP))
			row:Show()
			row:SetAlpha(1)
			row.label:ClearAllPoints()
			row.id, row.position = RowId(e), k
			if e.divider then
				past = true
				row.icon:Hide()
				row.lines[1]:Show()
				row.lines[2]:Show()
				row.label:SetPoint("CENTER")
				row.label:SetText(L("LootGap"))
				row.label:SetTextColor(1, 0.7, 0.3)
			else
				local label, icon = RungLabel(e)
				row.lines[1]:Hide()
				row.lines[2]:Hide()
				row.icon:SetShown(icon ~= nil)
				if icon then
					row.icon:SetTexture(icon)
				end
				row.label:SetPoint("LEFT", 24, 0)
				row.label:SetPoint("RIGHT", -6, 0)
				row.label:SetText(label)
				if past then
					row.label:SetTextColor(0.8, 0.7, 0.55)
				else
					row.label:SetTextColor(0.9, 0.9, 0.9)
				end
			end
		end
	end
	for r = k + 1, #rows do
		rows[r]:Hide()
		rows[r].id = nil
	end
	child:SetHeight(k * ROW_STEP + ROW_GAP + 4)
	pane.rowCount = k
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
	local n = pane.rowCount or 0
	if row and row:IsShown() and k <= n and within < ROW_HEIGHT then
		if row.id and row.id ~= GAP_ID then
			return { type = "onto", pos = row.position, row = row }
		end
		local slot = within < ROW_HEIGHT / 2 and k - 1 or k -- the Empty Space: the nearer gap
		return { type = "gap", at = slot, visual = slot }
	end
	local slot = math.max(0, math.min(n, d < 0 and 0 or k)) -- the gap below entry k (or above the first)
	return { type = "gap", at = slot, visual = slot }
end

-- Show where a drag from Items would land, and keep it shown while its menu is open (nil hides it): a faint line and a
-- lit band between entries, or the entry lit.
function Order.ShowTarget(t)
	if not pane then
		return
	end
	pane.dropLine:Hide()
	pane.dropLine:SetAlpha(1)
	pane.gapBand:Hide()
	for _, row in ipairs(rows) do
		row:UnlockHighlight()
	end
	if not t then
		ShowBagHover()
		return
	end
	if t.type == "gap" then
		pane.dropLine:ClearAllPoints()
		pane.dropLine:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(t.visual) + 1)
		pane.dropLine:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(t.visual) + 1)
		pane.dropLine:SetAlpha(0.35)
		pane.dropLine:Show()
		pane.gapBand:ClearAllPoints()
		pane.gapBand:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(t.visual) + ROW_GAP / 2)
		pane.gapBand:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(t.visual) + ROW_GAP / 2)
		pane.gapBand:Show()
	else
		t.row:LockHighlight()
	end
end

-- The order changed from Your Bags: as for any edit here.
function Order.Changed()
	Order.Refresh()
end

-- Your Bags' item under the mouse (bag, slot), or nil: light up the entry that sorts it.
function Order.HoverBagSlot(bag, slot)
	OnHover(bag, slot)
end

-- The section shows: the first open ever (`laidOut`, named for when it laid out a default order) turns the Combined
-- Backpack on; the list stays as it is, just Free Space for a new player.
function Order.OnShow()
	if not InCombatLockdown() and not DisorderItemManagerDB.laidOut then
		EnsureCombinedBackpack()
		DisorderItemManagerDB.laidOut = true
	end
	Order.Refresh()
end

-- The section or the window closes: an open drop menu closes (nothing added).
function Order.OnHide()
	if ns.VirtualBag and ns.VirtualBag.CloseMenu then
		ns.VirtualBag.CloseMenu()
	end
	notice, dragging, draggingId, press, bagHover = nil, nil, nil, nil, nil
	if ns.VirtualBag and ns.VirtualBag.ShowRemoveTarget then
		ns.VirtualBag.ShowRemoveTarget(false)
	end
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

-- Reset from the header button: it asks first.
StaticPopupDialogs["DISORDER_ITEMMANAGER_START_FRESH"] = {
	text = B("ClearAllButton") .. "? Your rules are saved to " .. N("SavedRules") .. ", then cleared, the "
		.. L("KeepOutList") .. " list too, leaving just " .. N("LootGap") .. ".",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		ns.Order.Reset()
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
	onWindowHide = Order.OnHide,
	refresh = function()
		Order.Refresh()
	end,
})
