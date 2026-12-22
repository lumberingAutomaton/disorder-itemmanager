-- SortingView: the bag panel's sorting view (BagPanel.lua), a view like the settings and the profiles: the order's entries
-- as rows a bag icon tall, each with a few of its items' icons and its name, the free-space line among them; drag to
-- move, onto another entry to combine, off the panel to remove; right-click to split or remove.
-- Dragging (so the pickup shows, and combining never happens unasked): a copy of the row follows the
-- pointer (DragCopy.lua) and its place shows empty, lit when the pointer is back over it; only the middle 60% of a row
-- means onto it (ONTO_SHARE), its rim in the dragged entry's colour; letting go there asks first, in the menu: combine
-- or cancel. Each row in its group's colour and look, as the bag draws it (Borders.Draw, the row one box); one
-- highlight shared with the bag (below, "One highlight"). Items carried from the bag land here (Carry.lua), and the
-- palette's chips (Palette.lua, through HoldStart and the rest).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/SortingView.lua"] = true -- see ns.FILES (Core.lua)
local SortingView = {}
ns.SortingView = SortingView
local L = ns.L
local Look = ns.Look

local ROW_H, ROW_GAP = Look.ROW.H, Look.ROW.GAP -- a row a bag slot tall, the bag's gap between rows
local ICONS = Look.ROW.ICONS
local SAND = Look.SAND
local NEUTRAL = Look.NEUTRAL -- an entry with no colour (none of its items in the bag)
local ONTO_SHARE = 0.6 -- the middle of a row that means onto it; its top and bottom mean the gap beside it
local BAR_W = 24       -- what the scroll bar takes from the rows' width

local panel           -- the bag panel's frame: the list's host (its drop line, gap band, row count, a press's updates)
local list, scroll
local pad             -- the panel's padding
local ROW_W           -- the rows' width with the scroll bar shown
local icons = {}      -- a row's id: the item IDs of up to ICONS of its items in the bag
local held = {}       -- a row's id: all its items in the bag (for its tooltip)
local groupOf, rowOf = {}, {} -- a row's id: its group in the bag (as BagView's lit and colours); and back
local colourOf = {}   -- a row's id: its group's colour in the bag's last layout
local litId           -- the row whose group is lit (BagBorders.Lit), drawn lit
local BOX = ns.Borders.BOX -- a row is one box in the bag's look
local dragColour = NEUTRAL -- the dragged entry's colour: its copy, its empty place, the line, the entry it'd join
local marked          -- the row a drop would join, drawn in dragColour
local home            -- the dragged row's empty place, lit with the pointer back over it
local shownTarget     -- the drop target shown for an item carried from the bag or a chip held (ShowDropTarget)
local chipHeld        -- a palette chip is being dragged (SortingView.HoldStart), or its drop is being asked about

-- Rows ----------------------------------------------------------------------------------------------------------

-- The bag's items by row: from the last layout's groups (BagView.LaidOut), each group an entry's place in the order.
-- With them each row's group and its colour there (one source for both).
local function CollectIcons()
	icons, held, groupOf, rowOf, colourOf = {}, {}, {}, {}, {}
	local items, groups = ns.BagView.LaidOut()
	local entries = ns.Borders.Groups()
	local colours = ns.BagBorders.Colours()
	for g, e in ipairs(entries) do
		if e.rules and e.rules[1] then
			local id = ns.Entries.RowId(e)
			groupOf[id], rowOf[g], colourOf[id] = g, id, colours[g]
		end
	end
	groupOf[ns.Entries.GAP_ID], rowOf.gap = "gap", ns.Entries.GAP_ID
	local lit = ns.BagBorders.Lit()
	litId = lit and rowOf[lit]
	for i, item in ipairs(items) do
		local g = groups[i]
		local e = type(g) == "number" and entries[g]
		if e and e.rules and e.rules[1] and item.itemID then
			local id = ns.Entries.RowId(e)
			held[id] = held[id] or {}
			table.insert(held[id], item)
			local have = icons[id] or {}
			icons[id] = have
			local seen = false
			for _, x in ipairs(have) do
				seen = seen or x == item.itemID
			end
			if not seen and #have < ICONS then
				have[#have + 1] = item.itemID
			end
		end
	end
end

local function MakeRow(row)
	row.panelRow = true -- for Tests/setup_check.lua
	-- Hovered or lit: a wash of the row's own colour (Draw sets it), not the game's gold (the gold made the coloured
	-- rows look odd).
	Look.MakePlate(row)
	Look.MakePics(row)
	-- An item from the bag let go on the row (a drag), or a click with one held (Carry.lua).
	row:SetScript("OnReceiveDrag", function() ns.Carry.Drop() end)
	row:HookScript("OnMouseUp", function() ns.Carry.Drop() end)
end

local Rim, Wash = Look.Rim, Look.Wash

-- A row's colour as shown: its group's in the bag, softened as the looks soften it; the free-space line sand; none:
-- neutral.
local function ShownColour(row)
	if row.entry and row.entry.divider then
		return SAND
	end
	local c = colourOf[row.id]
	return c and ns.Borders.Soft(c) or NEUTRAL
end

-- A row: an entry plate with its items' icons and name (dimmed when the bag holds none of its items), or Free
-- Space between two lines.
local function Draw(row, e)
	row.label:ClearAllPoints()
	if e.divider then
		if row.look then
			ns.Borders.HideEdges(row.look)
		end
		row.plate:Hide()
		Look.HideRim(row)
		for k = 1, ICONS do
			row.pics[k]:Hide()
		end
		row.lines[1]:Show()
		row.lines[2]:Show()
		for k = 1, 2 do
			row.lines[k]:SetColorTexture(SAND[1], SAND[2], SAND[3], 0.9)
		end
		row.label:SetPoint("CENTER")
		row.label:SetText(L("LootGap"))
		row.label:SetTextColor(SAND[1], SAND[2], SAND[3])
		row.dim = nil
		Wash(row, SAND)
		return
	end
	row.lines[1]:Hide()
	row.lines[2]:Hide()
	local have = icons[row.id] or {}
	row.dim = #have == 0
	for k = 1, ICONS do
		local id = have[k]
		row.pics[k]:SetShown(id ~= nil)
		if id then
			row.pics[k]:SetTexture(C_Item.GetItemIconByID(id))
		end
	end
	row.plate:Show()
	row.look = row.look or ns.Borders.MakeEdges(row, -1) -- under the name (sublevel 0), over the icons, as in the bag
	-- Shown as the bag shows its group: with borders shown on hover, only the lit row has its colour and look; the rest
	-- plain.
	local lit = litId ~= nil and litId == row.id
	local c = not row.dim and (lit or ns.Display.ActiveShow() ~= "hover") and colourOf[row.id]
	Look.PlateStyle(row, row.dim and "dim" or "normal", row.label)
	Wash(row, c and ns.Borders.Soft(c) or NEUTRAL)
	row.lookColour, row.lookLit = c, lit -- for breathing (the panel's own OnBreathe below)
	if c then
		-- Its group's colour and look, as the bag draws it, lit with it (Display.ActiveStyle: white Glow if borders are off).
		Look.HideRim(row)
		ns.Borders.Draw(row.look, BOX, c, 0.9, lit and ns.Display.LitStyle() or ns.Display.ActiveStyle(),
			lit and ns.Display.LitBrighter(), { strong = true, quiet = ns.Display.Neutral() }) -- as the bag's, panel open
	else
		ns.Borders.HideEdges(row.look)
	end
	row.label:SetPoint("LEFT", Look.ROW.TEXT_X, 0)
	row.label:SetPoint("RIGHT", -6, 0)
	row.label:SetText((ns.Entries.EntryLabel(e)))
end

-- The tooltip ---------------------------------------------------------------------------------------------------
-- Hovering an entry: everything in it, one part a line with its icon and how many different items of it the bag
-- holds, by the rule each item went by (Place.Explain) (a combined entry's name is cut short). Different items, not
-- stacks added up (three potions showing as "37 in your bag" tell an odd story): "3 in your bag".

local function PartCounts(id, parts)
	local counts, seen, total = {}, {}, 0
	for _, item in ipairs(held[id] or {}) do
		local itemID = item.itemID or item
		if not seen[itemID] then
			seen[itemID] = true
			total = total + 1
			local ok, levels, win = ns.Safe(ns.Place.Explain, item)
			local level = ok and levels and levels[win]
			for k, p in ipairs(parts) do
				for _, r in ipairs(p.rules) do
					if level and level.kind == r.kind and tostring(level.key) == tostring(r.key) then
						counts[k] = (counts[k] or 0) + 1
					end
				end
			end
		end
	end
	return counts, total
end

local function ShowTip(row)
	if list.Dragging() or not (row.entry and row.entry.rules) then -- the free-space line has no rules
		return
	end
	local parts = ns.Entries.EntryParts(row.entry)
	local counts, total = PartCounts(row.id, parts)
	ns.Tooltip.Entry(row, "ANCHOR_LEFT", ns.Entries.EntryLabel(row.entry), parts, counts, total,
		#parts > 1 and "Drag off to remove; right-click to split." or "Drag off to remove.")
end

local HideTip = ns.Tooltip.Hide

-- Dragging ------------------------------------------------------------------------------------------------------

-- The dragged row's place: empty, a dark slot.
local function Lift(row, lifted)
	row:SetAlpha(1)
	if lifted then
		row.lifted = true
		if row.look then
			ns.Borders.HideEdges(row.look)
		end
		row.plate:Show()
		row.plate:SetColorTexture(0, 0, 0, 0.6)
		Rim(row, dragColour[1], dragColour[2], dragColour[3], 0.55) -- an outline in its colour, waiting for it
		row.label:Hide()
		row.lines[1]:Hide()
		row.lines[2]:Hide()
		for k = 1, ICONS do
			row.pics[k]:Hide()
		end
	elseif row.lifted then
		row.lifted = nil
		row.label:Show()
		Draw(row, row.entry)
	end
end

-- The row a drop would join: in the dragged entry's colour, its name as it was ("Combine with" in place of the name was confusing).
local function MarkOnto(row)
	if marked and marked ~= row and marked.entry then
		local was = marked
		marked = nil
		Draw(was, was.entry)
	end
	marked = row
	if row and row.entry then
		if row.look then
			ns.Borders.HideEdges(row.look)
		end
		local d = dragColour
		Rim(row, d[1], d[2], d[3], 1)
		local r, g, b = Look.Tinted(d)
		row.plate:SetColorTexture(r, g, b, 0.95)
		Wash(row, d)
	end
end

-- The dragged row's empty place with the pointer back over it: lit, a drop there leaves it where it was (it's a
-- drop target too).
local function MarkHome(row)
	local d = dragColour
	if home and home ~= row and home.lifted then
		home.plate:SetColorTexture(0, 0, 0, 0.6)
		Rim(home, d[1], d[2], d[3], 0.55)
	end
	home = row
	if row and row.lifted then
		row.plate:SetColorTexture(d[1], d[2], d[3], 0.15)
		Rim(row, d[1], d[2], d[3], 1)
	end
end

-- What a drag shows in: the line between entries, its band, the row it would join, the dragged row's place.
local function SetDragColour(d)
	dragColour = d
	panel.dropLine:SetColorTexture(d[1], d[2], d[3], 1)
	panel.gapBand:SetColorTexture(d[1], d[2], d[3], 0.18)
end

local function DragStart(row)
	HideTip()
	-- Everything the drag shows in the dragged entry's colour.
	SetDragColour(ShownColour(row))
	ns.BagBorders.Point(groupOf[row.id]) -- the dragged entry's group stays lit in the bag
	local textures = {}
	for k = 1, ICONS do
		textures[k] = row.pics[k]:IsShown() and row.pics[k]:GetTexture() or false
	end
	local divider = row.entry and row.entry.divider
	ns.DragCopy.Show({ icons = textures, label = not divider and ns.Entries.EntryLabel(row.entry) or nil,
		colour = dragColour, like = row, divider = divider })
end

-- Outside the panel, letting go removes it: the copy turns red and reads L("RemoveEntry"), back as it was
-- over the panel again. The free-space line can't be removed (the list never asks for it).
local function OverOut()
	return not ns.BagPanel.IsMouseOver()
end

local function ShowOut(on)
	ns.DragCopy.Out(on)
end

-- Right-click an entry: split, for a combined one, and remove, in the panel's menu; the entry lit while it asks.
local function RightClick(row)
	local e = row.entry
	if chipHeld or InCombatLockdown() or ns.Popup.IsOpen() or not (e and e.rules and row.id) then
		return -- the free-space line has no rules, and no menu
	end
	local id = row.id
	local actions = {}
	if #e.rules > 1 then
		actions[#actions + 1] = { label = L("SplitEntry"), run = function() ns.Entries.Split(id) end }
	end
	actions[#actions + 1] = { label = L("RemoveEntry"), run = function() ns.Entries.Remove(id) end }
	HideTip()
	SetDragColour(ShownColour(row))
	list.ShowTarget({ type = "onto", row = row, pos = row.position, id = id })
	ns.Menu.ShowChoices(ns.Entries.EntryLabel(e), actions, function()
		if list then
			list.ShowTarget(nil)
		end
	end)
end

local function DragEnd()
	ns.BagBorders.Unpoint()
	ns.DragCopy.Hide()
end

-- Let go on another entry: while the menu asks, it stays lit in the dragged entry's colour, the dragged row's place
-- empty and its copy where it was let go, under the menu (the row back in its place while asked
-- looked wrong). Combining joins the dragged one into it.
local function Onto(t, id, e)
	list.ShowTarget(t)
	local from
	for _, row in ipairs(list.rows) do
		if row:IsShown() and row.id == id then
			from = row
		end
	end
	if from then
		Lift(from, true)
	end
	ns.DragCopy.Stay()
	local head = "Combine " .. ns.Entries.EntryLabel(e) .. " into " .. ns.Entries.EntryLabel(t.row.entry) .. "?"
	ns.Menu.ShowChoices(head, {
		{ label = "Combine", run = function()
			ns.Entries.Combine(id, t.id)
			ns.BagPanel.Refresh() -- now, not a frame later: the dragged row doesn't show back in its place between
		end },
		{ label = "Cancel", run = function() end },
	}, function()
		ns.DragCopy.Hide()
		if from then
			Lift(from, false)
		end
		if list then
			list.ShowTarget(nil)
		end
	end)
end

-- Drop targets ---------------------------------------------------------------------------------------------------
-- Where an item carried from the bag (Carry.lua) or a chip held (below) would land, shown on the list; shown again
-- only when it changes, unless forced (the list's own target may have changed meanwhile: a menu closing clears it).

local function SameTarget(a, b)
	if a == nil or b == nil then
		return a == b
	end
	return a.type == b.type and a.at == b.at and a.pos == b.pos
end

local function ShowDropTarget(t, force)
	if force or not SameTarget(t, shownTarget) then
		shownTarget = t
		list.ShowTarget(t)
	end
end

-- From the palette -----------------------------------------------------------------------------------------------
-- A chip dragged over the list (Palette.lua does the dragging): shown as a row's drag is, the copy the row it would
-- become, in neutral grey (a chip has no colour until it has a place).

function SortingView.HoldStart(icon, label)
	chipHeld = true
	HideTip()
	SetDragColour(NEUTRAL)
	ns.DragCopy.Show({ icons = { icon or false }, label = label, colour = NEUTRAL, like = list.rows[1],
		scale = panel:GetEffectiveScale(), width = ROW_W })
end

-- Every frame while held: where it would land (nil off the list), shown.
function SortingView.HoldMove()
	local t = list and ns.BagPanel.IsOpen() and list.TargetAt() or nil
	ShowDropTarget(t)
	return t
end

-- Let go: with `keep`, the copy stays where it was let go and the target stays shown while a menu or the custom rule
-- editor asks; HoldDone ends it either way.
function SortingView.HoldEnd(keep)
	if keep then
		ns.DragCopy.Stay()
		return
	end
	SortingView.HoldDone()
end

function SortingView.HoldDone()
	chipHeld = nil
	ns.DragCopy.Hide()
	if list then
		ShowDropTarget(nil)
	end
end

-- One highlight ------------------------------------------------------------------------------------------------
-- Hovering a row lights its group in the bag; pointing at an item in the bag lights its row, scrolled to. The bag
-- keeps the lit group (BagBorders.Point, Unpoint, OnLit), so the rule is the bag's: kept within a group, switched at
-- once, out HOLD after leaving. Lit: its look brighter, as borders shown always show it in the bag, and
-- the others fading.

local function EnterRow(row)
	if not chipHeld then
		ShowTip(row)
	end
	if not list.Dragging() and not ns.Carry.Carrying() and not ns.Popup.IsOpen() and not chipHeld then
		ns.BagBorders.Point(groupOf[row.id])
	end
end

local function LeaveRow(row)
	HideTip(row)
	if not list.Dragging() and not ns.Carry.Carrying() and not ns.Popup.IsOpen() and not chipHeld then
		ns.BagBorders.Unpoint()
	end
end

ns.BagBorders.OnLit(function(g)
	if not ns.BagPanel.IsOpen() then
		return
	end
	-- Only the row that was lit and the one lit now look different.
	local was = litId
	litId = g and rowOf[g]
	for _, row in ipairs(list.rows) do
		if row:IsShown() and row.entry and not row.lifted and row ~= marked and row.id ~= nil
			and (row.id == was or row.id == litId) then
			Draw(row, row.entry)
		end
	end
	list.SetHover(litId)
end)

-- The lit group breathing (Motion.lua): its row breathes with it, only its look drawn again.
ns.BagBorders.OnBreathe(function(b)
	if not ns.BagPanel.IsOpen() or litId == nil then
		return
	end
	for _, row in ipairs(list.rows) do
		if row:IsShown() and row.id == litId and row.lookColour and row.look and not row.lifted and row ~= marked then
			ns.Borders.Draw(row.look, BOX, row.lookColour, 0.9, ns.Display.LitStyle(),
				row.lookLit and ns.Display.LitBrighter(), { strong = true, quiet = ns.Display.Neutral(), breath = b })
		end
	end
end)

-- The view ---------------------------------------------------------------------------------------------------------

-- Built into the bag panel's frame: the list scrolls in the panel's body, under its header, the panel's frame its
-- host. Returns its page (the scroll frame). The panel's frame keeps scroll, list and watch (for Tests/setup_check.lua).
function SortingView.Build(frame, panelPad, header, width)
	panel, pad = frame, panelPad
	ROW_W = width - pad * 2 - BAR_W
	scroll = CreateFrame("ScrollFrame", "DisorderItemManagerBagPanelScroll", frame, "UIPanelScrollFrameTemplate")
	-- Its bar: the template's key, or by name on clients whose template has none.
	scroll.bar = scroll.ScrollBar or _G["DisorderItemManagerBagPanelScrollScrollBar"]
	scroll:SetPoint("TOPLEFT", pad, -header)
	scroll:SetPoint("BOTTOMRIGHT", -pad - 22, pad)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(ROW_W, 100)
	scroll:SetScrollChild(child)
	frame.scroll = scroll
	list = ns.List.New({
		host = frame, scroll = scroll, child = child, width = ROW_W, rowHeight = ROW_H, rowGap = ROW_GAP,
		MakeRow = MakeRow, Draw = Draw, BeforeRefresh = CollectIcons, ontoShare = ONTO_SHARE,
		Enter = EnterRow, Leave = LeaveRow, RightClick = RightClick, OverOut = OverOut, ShowOut = ShowOut,
		Lift = Lift, MarkOnto = MarkOnto, MarkHome = MarkHome, DragStart = DragStart, DragEnd = DragEnd, Onto = Onto,
	})
	frame.list = list
	-- An item from the bag (Carry.lua): watched every frame the panel shows; let go anywhere on it, caught (put back,
	-- or the menu).
	ns.Carry.Attach({
		TargetAt = function() return list.TargetAt() end,
		ShowTarget = ShowDropTarget,
		SetColour = SetDragColour,
		Busy = function() return chipHeld or list.Dragging() end,
		Showing = function() return ns.BagPanel.View() == "order" end,
		ShowList = function() ns.BagPanel.ShowView("order") end,
		IsMouseOver = ns.BagPanel.IsMouseOver,
	})
	local watch = CreateFrame("Frame", nil, frame)
	watch:SetScript("OnUpdate", ns.Carry.Update)
	frame.watch = watch -- for Tests/setup_check.lua
	for _, f in ipairs({ frame, scroll, child }) do
		f:EnableMouse(true)
		f:SetScript("OnReceiveDrag", function() ns.Carry.Drop() end)
		f:HookScript("OnMouseUp", function() ns.Carry.Drop() end)
	end
	return scroll
end

-- The height the list wants (the panel grows with it, up to the room it has).
function SortingView.ContentHeight()
	return (panel.rowCount or 0) * (ROW_H + ROW_GAP) + ROW_GAP
end

-- The scroll bar only when the list doesn't fit; the rows take its width when it's hidden.
function SortingView.Fit(fits)
	if panel.fits ~= fits then
		panel.fits = fits
		scroll:SetPoint("BOTTOMRIGHT", fits and -pad or -pad - 22, pad)
		list.SetWidth(fits and ROW_W + BAR_W or ROW_W)
	end
	if scroll.bar then
		scroll.bar:SetShown(not fits)
	end
	if fits then
		scroll:SetVerticalScroll(0)
	end
end

function SortingView.Refresh()
	list.Refresh()
end

-- Another view shows, or the panel closes: any press or drag on the list ends, nothing changed.
function SortingView.Stop()
	list.Stop()
end

-- The panel closed: nothing carried, held or shown as a drop target.
function SortingView.Closed()
	ns.Carry.Reset()
	shownTarget = nil
	SortingView.HoldDone()
end
