-- List: the order as a drag-and-drop list (the Sorting view's: SortingView.lua): rows top to bottom the way the bags
-- sort, Free Space among them; drag a row to move it, onto another to combine (the view asks first), off the panel to
-- remove it. Entries with gaps between them (user, 2026-12-01: adding to an entry and adding between entries were hard
-- to tell apart): on an entry adds to it, in a gap makes a new entry there; a gap above the first entry too. Rows are
-- named and identified by Entries.lua; the edits are Rules'.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/List.lua"] = true -- see ns.FILES (Core.lua)
local List = {}
ns.List = List
local Entries = ns.Entries

-- The entries as rows, top to bottom, Free Space among them; dragging to move, onto another to combine. Made by the
-- Sorting view (SortingView.lua) for its list. spec:
--   host        a frame for the press's OnUpdate and the shared fields (scroll, dropLine, gapBand, rowCount)
--   scroll, child, width     the scroll frame, its scroll child, the rows' width
--   rowHeight, rowGap        a row's height and the gap between rows (a drop between entries lands in a gap)
--   MakeRow(row)             more on a new row; Draw(row, entry) draws it
--   BeforeRefresh()          before the rows are drawn
--   OverOut(), ShowOut(on)   off the list, where letting go removes it; showing so
--   Onto(t, id, entry)       let go on another entry
--   RightClick(row), Enter(row), Leave(row)
--   ontoShare                the middle share of a row that means "onto"; the rest of the row, top and bottom, means
--                            the gap beside it (the panel: 0.6, user 2026-12-15)
--   Lift(row, lifted)        draw a row as picked up or not
--   MarkOnto(row)            optional: the row a drop would join (nil: none), to draw it so
--   MarkHome(row)            optional: the dragged row's own place, the pointer back over it (nil: not)
--   DragStart(row), DragEnd() optional: a drag begins and ends (the panel: the copy that follows the pointer)
-- Drag any row, the Empty Space included; a gold line shows where it will land; the list scrolls near its edges.
-- While dragging, only the line marks the spot: the rows' hover glow is off and the dragged row is dimmed (user,
-- 2026-11-25: the glow made the line hard to see). Drag starts once the mouse has moved a little, watched by the
-- list itself rather than WoW's drag start, which was hard to trigger (user, 2026-11-25).
function List.New(spec)
	local me = { rows = {} }
	local host, scroll, child = spec.host, spec.scroll, spec.child
	local H, GAPV = spec.rowHeight, spec.rowGap
	local STEP = H + GAPV
	local rows = me.rows
	local pd                   -- the press on a row that may become a drag (PressDrag.New, below)
	local dragging, draggingId -- the row being dragged: its position among the shown rows, and its id
	local hoverId              -- the row lit for something hovered elsewhere (an item in the bag)

	-- The y offset of the line in the gap above shown row `slot + 1` (slot 0: above the first, n: below the last).
	local function LineY(slot)
		return -(slot * STEP + GAPV / 2)
	end

	host.dropLine = child:CreateTexture(nil, "OVERLAY", nil, 7)
	host.dropLine:SetHeight(3)
	host.dropLine:SetColorTexture(1, 0.9, 0.3, 1)
	host.dropLine:Hide()
	host.gapBand = child:CreateTexture(nil, "BACKGROUND") -- the gap under the mouse, lit: a new entry goes here
	host.gapBand:SetHeight(GAPV)
	host.gapBand:SetColorTexture(1, 0.82, 0, 0.18)
	host.gapBand:Hide()

	-- Where a drop at the cursor would go: 0 = above the first row ... n = below the last.
	local function DropSlot()
		if not scroll:IsMouseOver() then
			return nil -- off the list: letting go there does nothing
		end
		local _, y = GetCursorPosition()
		y = y / child:GetEffectiveScale()
		local top = child:GetTop()
		if not top then
			return nil
		end
		local slot = math.floor((top - y - GAPV / 2) / STEP + 0.5)
		return math.max(0, math.min(host.rowCount or 0, slot))
	end

	-- Where a dragged entry would go: "out" (removed), onto another entry (combined), a gap (moved there), or its own
	-- place ("home": stays). Free Space only moves: anywhere along the list picks the nearest gap. nil: off the list.
	local function EntryTarget()
		if dragging ~= nil and draggingId ~= Entries.GAP_ID and spec.OverOut and spec.OverOut() then
			return "out"
		end
		if draggingId == Entries.GAP_ID then
			local slot = DropSlot()
			return slot and { type = "gap", at = slot }
		end
		local t = me.TargetAt()
		if t and t.type == "onto" and t.row.id == draggingId then
			return { type = "home", row = t.row } -- back on its own place: letting go leaves it there
		end
		return t
	end

	local function DragUpdate()
		local t = EntryTarget()
		if spec.ShowOut then
			spec.ShowOut(t == "out")
		end
		me.ShowTarget(t ~= "out" and t or nil)
		for _, row in ipairs(rows) do -- the hover glow stays off while dragging, except on the entry it would join
			local glow = row:GetHighlightTexture()
			if glow then
				glow:SetAlpha(t ~= "out" and t and t.type == "onto" and t.row == row and 1 or 0)
			end
		end
		local _, y = GetCursorPosition()
		y = y / scroll:GetEffectiveScale()
		local top, bottom = scroll:GetTop(), scroll:GetBottom()
		if top and bottom then
			local cur, range = scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange()
			if y > top - H and cur > 0 then
				scroll:SetVerticalScroll(math.max(0, cur - 4))
			elseif y < bottom + H and cur < range then
				scroll:SetVerticalScroll(math.min(range, cur + 4))
			end
		end
	end

	local function DragLook(on)
		for _, row in ipairs(rows) do
			local glow = row:GetHighlightTexture()
			if glow then
				glow:SetAlpha(on and 0 or 1)
			end
			spec.Lift(row, on and row.position == dragging)
		end
	end

	-- The button came up: after a drag, drop it; after a click, nothing.
	local function DragStop()
		if not dragging then
			return
		end
		DragLook(false)
		local t = EntryTarget()
		local from, id = dragging, draggingId
		dragging, draggingId = nil, nil
		if spec.DragEnd then
			spec.DragEnd()
		end
		me.ShowTarget(nil)
		if spec.ShowOut then
			spec.ShowOut(false)
		end
		if t == "out" then
			Entries.Remove(id)
		elseif t and t.type == "gap" then
			-- A gap just above or just below the row itself leaves it where it is.
			local slot = t.at
			local to = slot < from - 1 and slot + 1 or slot > from and slot or nil
			if to then
				ns.Rules.MoveRow(from, to)
			end
		end
		me.Refresh()
		if t and t ~= "out" and t.type == "onto" and spec.Onto then
			local _, e = Entries.PositionOf(id)
			if e then
				spec.Onto(t, id, e)
			end
		end
	end

	local function StartDrag(row)
		dragging, draggingId = row.position, row.id
		if spec.DragStart then
			spec.DragStart(row)
		end
		me.Refresh() -- dims the row (Refresh keeps the drag look)
	end

	-- A press on a row drags once the mouse has moved a little, follows it, and drops when the button comes up
	-- wherever the mouse is (PressDrag.New).
	pd = ns.PressDrag.New(host, {
		canStart = function(row)
			return not dragging and row.id ~= nil
		end,
		start = StartDrag,
		move = function()
			DragUpdate()
		end,
		release = function()
			DragStop()
		end,
	})

	local function Press(row)
		if not row.id or dragging or GetCursorInfo() then -- an item held from the bag: a click drops it, no drag
			return
		end
		pd.Press(row)
	end

	local function Row(i)
		local row = rows[i]
		if row then
			return row
		end
		row = CreateFrame("Button", nil, child)
		row:SetSize(spec.width, H)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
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
		-- Anywhere on the row: a press drags once the mouse moves a little (pd).
		row:SetScript("OnMouseDown", function(self, button)
			if button == "LeftButton" then
				Press(self)
			elseif button == "RightButton" and spec.RightClick and not dragging then
				spec.RightClick(self)
			end
		end)
		row:SetScript("OnMouseUp", function()
			if dragging then
				pd.Release()
			end
		end)
		row:SetScript("OnEnter", function(self)
			if spec.Enter then
				spec.Enter(self)
			end
		end)
		row:SetScript("OnLeave", function(self)
			if spec.Leave then
				spec.Leave(self)
			end
		end)
		if spec.MakeRow then
			spec.MakeRow(row)
		end
		rows[i] = row
		return row
	end

	-- The row lit for something hovered elsewhere.
	local function ShowHover()
		for _, row in ipairs(rows) do
			if row:IsShown() and row.id and row.id == hoverId then
				row:LockHighlight()
			else
				row:UnlockHighlight()
			end
		end
	end

	function me.Refresh()
		if spec.BeforeRefresh then
			spec.BeforeRefresh()
		end
		-- The shown rows: every rung but the unset items'.
		local k = 0
		for _, e in ipairs(ns.Rules.RankingList()) do
			if not Entries.IsUnset(e) then
				k = k + 1
				local row = Row(k)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 0, -(GAPV + (k - 1) * STEP))
				row:Show()
				row:SetAlpha(1)
				row.id, row.position, row.entry = Entries.RowId(e), k, e
				spec.Draw(row, e)
			end
		end
		for r = k + 1, #rows do
			rows[r]:Hide()
			rows[r].id, rows[r].entry = nil, nil
		end
		child:SetHeight(k * STEP + GAPV + 4)
		host.rowCount = k
		DragLook(dragging ~= nil) -- a redraw mid-drag keeps the dragged row dimmed
		ShowHover()
	end

	-- What a drag is over in the list: the middle of an entry (add to it), or between entries (a new entry after
	-- `at` of them). nil off the list.
	function me.TargetAt()
		if not scroll:IsMouseOver() then
			return nil
		end
		local _, y = GetCursorPosition()
		y = y / child:GetEffectiveScale()
		local top = child:GetTop()
		if not top then
			return nil
		end
		local d = top - y - GAPV -- from the first entry's top
		local k = math.floor(d / STEP) + 1
		local within = d - (k - 1) * STEP
		local row = d >= 0 and rows[k]
		local n = host.rowCount or 0
		local edge = H * (1 - (spec.ontoShare or 1)) / 2 -- the top and bottom of a row that mean the gap beside it
		if row and row:IsShown() and k <= n and within < H then
			if row.id and row.id ~= Entries.GAP_ID and within >= edge and within < H - edge then
				return { type = "onto", pos = row.position, row = row, id = row.id }
			end
			local slot = within < H / 2 and k - 1 or k -- the Empty Space: the nearer gap
			return { type = "gap", at = slot }
		end
		local slot = math.max(0, math.min(n, d < 0 and 0 or k)) -- the gap below entry k (or above the first)
		return { type = "gap", at = slot }
	end

	-- Show where a drag would land, and keep it shown while a menu is open (nil hides it): a faint line and a lit
	-- band between entries, or the entry lit.
	function me.ShowTarget(t)
		host.dropLine:Hide()
		host.dropLine:SetAlpha(1)
		host.gapBand:Hide()
		for _, row in ipairs(rows) do
			row:UnlockHighlight()
		end
		if spec.MarkOnto then
			spec.MarkOnto(t and t.type == "onto" and t.row or nil)
		end
		if spec.MarkHome then
			spec.MarkHome(t and t.type == "home" and t.row or nil)
		end
		if not t then
			ShowHover()
			return
		end
		if t.type == "home" then
			return
		end
		if t.type == "gap" then
			host.dropLine:ClearAllPoints()
			host.dropLine:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(t.at) + 1)
			host.dropLine:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(t.at) + 1)
			host.dropLine:SetAlpha(0.35)
			host.dropLine:Show()
			host.gapBand:ClearAllPoints()
			host.gapBand:SetPoint("TOPLEFT", child, "TOPLEFT", 0, LineY(t.at) + GAPV / 2)
			host.gapBand:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, LineY(t.at) + GAPV / 2)
			host.gapBand:Show()
		else
			t.row:LockHighlight()
		end
	end

	-- Bring a row into view, if it isn't.
	function me.ScrollTo(id)
		for r, row in ipairs(rows) do
			if row:IsShown() and row.id == id then
				local rowTop, view = (r - 1) * STEP + GAPV, scroll:GetHeight()
				local cur = scroll:GetVerticalScroll()
				if rowTop < cur then
					scroll:SetVerticalScroll(rowTop)
				elseif view and view > 0 and rowTop + H > cur + view then
					scroll:SetVerticalScroll(rowTop + H - view)
				end
				return
			end
		end
	end

	-- Light up the row with this id (nil: none) for something hovered elsewhere, and bring it into view.
	function me.SetHover(id)
		hoverId = id
		ShowHover()
		if id and not dragging then
			me.ScrollTo(id)
		end
	end

	function me.Dragging()
		return dragging ~= nil
	end

	-- The rows' width, now and for rows made later (the bag panel: wider without its scroll bar).
	function me.SetWidth(w)
		if w == spec.width then
			return
		end
		spec.width = w
		child:SetWidth(w)
		for _, row in ipairs(rows) do
			row:SetWidth(w)
		end
	end

	-- Its window or panel closes: any press or drag ends, nothing changed.
	function me.Stop()
		if dragging and spec.DragEnd then
			spec.DragEnd()
		end
		pd.Cancel()
		dragging, draggingId, hoverId = nil, nil, nil
		host.dropLine:Hide()
		host.gapBand:Hide()
	end

	return me
end
