-- BagBorders: the category borders on the bag's own buttons (Options > Category borders, user 2026-12-12; off unless
-- chosen, Display.lua): with each layout (BagView.lua), an outline round each group's run, Free Space's included, drawn
-- on the buttons themselves by the chosen look (Borders/Looks.lua). Like the layout, they stay as they are until the
-- bag opens again. Nothing for a profession bag's slots, or when the order has no entries.
--
-- Pointing (user, 2026-12-13): pointing at a button lights its group, an empty slot's Free Space. Another button of
-- the same group, or the gaps between buttons, change nothing; a button of another group switches at once. Pointing at
-- none for HOLD seconds puts it out; so does the bag closing. Lit: brighter with Always, the only group shown with On
-- hover. The bag panel points at groups too, and hears when the lit one changes (one highlight for both, the bag
-- customizer's step 3). Marking: items set apart, each a box of its own, every group faded round them.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/BagBorders.lua"] = true -- see ns.FILES (Core.lua)
local BagBorders = {}
ns.BagBorders = BagBorders
local Display = ns.Display

local HOLD = 0.5
local MARK = { 1, 1, 1 }  -- a marked item: a box of its own, the rest faded
local WHITE = { 1, 1, 1 } -- every group's colour while sorting with no look (Display.Neutral)

local shown       -- the last layout (BagBorders.Show): list, its buttons top left first; held, what each holds
local drawn = {}  -- buttons with a border showing
local painted     -- the borders' layout: groups, colours, n, lead, and each button's place (at)
local lit         -- the group pointed at, or nil
local holding     -- the wait before lit goes out: a fresh table each time, so an older wait does nothing
local litWatchers = {} -- told when lit changes (the bag panel's Sorting view: its rows light with the bag's)
local marking     -- while set, fn(item): is it marked (the palette's chip hovered, the Custom editor's preview)

-- A group's colour as drawn: its own, or white while sorting with no look.
local function ColourOf(g)
	return Display.Neutral() and WHITE or painted.colours[g]
end

-- Cell i's outline: worked out once per layout (it depends only on the groups), whatever lights up later.
local function ShapeAt(i)
	local p = painted
	p.shapes[i] = p.shapes[i] or ns.Borders.Shape(p.groups, p.n, p.lead, i)
	return p.shapes[i]
end

-- Cell i's border, as the setting and lit say.
local function DrawAt(i)
	local p, B = painted, ns.Borders
	local b, g = shown.list[i], p.groups[i]
	if not g then
		return
	end
	local hover = Display.ActiveShow() == "hover"
	local marked = false
	if marking then
		local ok, on = ns.Safe(marking, shown.held[i])
		marked = type(shown.held[i]) == "table" and ok and on
	end
	if hover and g ~= lit and not marked then
		if drawn[b] then
			B.HideEdges(b.DisorderEdges)
			drawn[b] = nil
		end
		return
	end
	b.DisorderEdges = b.DisorderEdges or B.MakeEdges(b, 4)
	-- Marked items (the bag customizer's step 4b: what a chip would take): each a box of its own, strong, and every
	-- group faded round them.
	if marking then
		if marked then
			B.Draw(b.DisorderEdges, B.BOX, MARK, 0.9, Display.ActiveStyle(), true, { strong = true })
		else
			B.Draw(b.DisorderEdges, ShapeAt(i), ColourOf(g), 0.9, Display.ActiveStyle(),
				false, { faded = true, quiet = Display.Neutral() })
		end
		drawn[b] = true
		return
	end
	-- With the bag panel open (editing): the lit group stronger, the others faded while one is lit (user, 2026-12-15:
	-- lit from a row was "way too subtle"). Otherwise as before.
	local focus = Display.Editing() and lit ~= nil
	B.Draw(b.DisorderEdges, ShapeAt(i), ColourOf(g), 0.9, Display.ActiveStyle(),
		not hover and g == lit, { strong = focus, faded = focus and g ~= lit, quiet = Display.Neutral() })
	drawn[b] = true
end

-- Borders for the last layout, or none (switched off, no entries). A button's pieces are made the first time it needs
-- them; buttons are pooled, so a button not in this layout loses its border.
local function Paint()
	for b in pairs(drawn) do
		ns.Borders.HideEdges(b.DisorderEdges)
	end
	drawn, painted = {}, nil
	if not (shown and Display.ActiveStyle() and (ns.Rules.HasEntries() or marking)) then
		return
	end
	local B = ns.Borders
	local entries, byRule = B.Groups()
	local list, groups, at = shown.list, {}, {}
	for i, h in ipairs(shown.held) do
		groups[i] = h and (h == "empty" and "gap" or B.GroupOf(h, byRule))
		at[list[i]] = i
	end
	local n = #list
	local lead = (B.COLS - n % B.COLS) % B.COLS -- filled from the bottom right: the short row is the top one
	painted = { groups = groups, n = n, lead = lead, at = at, colours = B.Colours(groups, n, lead, entries), shapes = {} }
	for i = 1, n do
		DrawAt(i)
	end
end

-- Light group g (nil: none): only the old and new lit groups' buttons are drawn again; every group's while editing,
-- where the others fade.
local function Light(g)
	if g == lit then
		return
	end
	local old = lit
	lit = g
	for _, fn in ipairs(litWatchers) do
		ns.Safe(fn, g)
	end
	if not painted then
		return
	end
	for i = 1, painted.n do
		local gi = painted.groups[i]
		if gi and (Display.Editing() or gi == old or gi == g) then
			DrawAt(i)
		end
	end
end

local function OnEnter(b)
	holding = nil
	local i = painted and painted.at[b]
	local g = i and painted.groups[i]
	if g then
		ns.Safe(Light, g)
	end
end

local function OnLeave()
	if not lit then
		return
	end
	local mine = {}
	holding = mine
	C_Timer.After(HOLD, function()
		if holding == mine then
			holding = nil
			ns.Safe(Light, nil)
		end
	end)
end

local hoverHooked = {} -- pooled buttons, a few hundred at most
local function HookHover(list)
	for _, b in ipairs(list) do
		if not hoverHooked[b] and b.HookScript then
			b:HookScript("OnEnter", OnEnter)
			b:HookScript("OnLeave", OnLeave)
			hoverHooked[b] = true
		end
	end
end

-- A new layout (BagView.lua): { list = its buttons top left first, held = what each holds (an item, "empty", or false
-- for a slot not in the normal bags) }, or nil when working out the order failed. Its borders drawn.
function BagBorders.Show(layout)
	shown = layout
	if layout then
		ns.Safe(HookHover, layout.list)
	end
	ns.Safe(Paint)
end

-- The settings changed, or the order: the open bag's borders now.
function BagBorders.Refresh()
	ns.Safe(Paint)
end

-- The group cell i of the last layout is drawn as (an entry's position in Rules.CopyOrder, or "gap"); nil when no
-- borders were drawn.
function BagBorders.GroupAt(i)
	return painted and painted.groups[i] or nil
end

-- One highlight for the bag and the bag panel: the panel points at a group as the bag's buttons do, and hears when the
-- lit group changes, wherever from.
function BagBorders.Point(g)
	holding = nil
	ns.Safe(Light, g)
end

function BagBorders.Unpoint()
	OnLeave()
end

function BagBorders.Lit()
	return lit
end

function BagBorders.OnLit(fn)
	litWatchers[#litWatchers + 1] = fn
end

-- Mark the items fn(item) is true for (nil: none), each a box of its own, the groups faded round them: what a palette
-- chip would take, what the Custom being typed matches. Drawn at once.
function BagBorders.Mark(fn)
	if fn == marking then
		return
	end
	marking = fn
	if painted or fn then
		ns.Safe(Paint)
	end
end

function BagBorders.Marking()
	return marking ~= nil
end

-- Each group's colour in the last layout as drawn (Borders.Colours: keyed as GroupAt's groups), for the panel's rows:
-- white for every one while sorting with no look, so the rows match the bag.
function BagBorders.Colours()
	if not painted then
		return {}
	end
	if Display.Neutral() then
		local all = {}
		for k in pairs(painted.colours) do
			all[k] = WHITE
		end
		return all
	end
	return painted.colours
end

-- At login (BagView.Setup): the bag closing puts the lit group out.
function BagBorders.Setup(frame)
	if frame.HookScript then
		frame:HookScript("OnHide", function()
			holding = nil
			ns.Safe(Light, nil)
		end)
	end
end
