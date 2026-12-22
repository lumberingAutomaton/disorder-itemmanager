-- BagBorders: the category borders on the bag's own buttons (the settings' category borders; off unless chosen,
-- Display.lua): with each layout (BagView.lua), an outline round each group's run, the free space's included, drawn
-- on the buttons themselves by the chosen look (Borders/Looks.lua). Like the layout, they stay as they are until the
-- bag opens again. Nothing for a profession bag's slots, or when the order has no entries.
--
-- Pointing: pointing at a button lights its group, an empty slot lights the free space's. Another button of
-- the same group, or the gaps between buttons, change nothing; a button of another group switches at once. Pointing at
-- none for HOLD seconds puts it out; so does the bag closing. Lit: in the hover look if one's chosen, brighter if
-- brighten's ticked; with no look at rest, the only group shown. The bag panel points at groups too, and hears when
-- the lit one changes (one highlight for both). Marking: items set apart, each a box of its own, every group faded
-- round them. Swelling: an idle moment's group (Motion.lua) brightening and settling, or fading in and out when it
-- isn't shown at rest.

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
local litWatchers = {} -- told when lit changes (the bag panel's sorting view: its rows light with the bag's)
local marking     -- while set, fn(item): is it marked (the palette's chip hovered, the custom rule editor's preview)
local breath      -- the lit group's breathing, 0 to 1 (Motion.lua), or nil
local breathWatchers = {} -- told each breath (the bag panel's lit row breathes with its group)
local swelling    -- an idle moment's group and how far it has swelled, 0 to 1: { g, s }, or nil
local bag         -- the Combined Backpack (Setup)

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
	local swells = swelling and swelling.g == g and g ~= lit
	if hover and g ~= lit and not marked and not swells then
		if drawn[b] then
			B.HideEdges(b.DisorderEdges)
			drawn[b] = nil
		end
		return
	end
	b.DisorderEdges = b.DisorderEdges or B.MakeEdges(b, 4)
	-- Marked items (what a chip would take): each a box of its own, strong, and every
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
	-- With the bag panel open (editing): the lit group stronger, the others faded while one is lit (lit
	-- from a row, anything less is too subtle). Otherwise as before.
	local focus = Display.Editing() and lit ~= nil
	local isLit = g == lit
	if swells then
		-- Shown at rest: its look moved toward lit. Not: in the hover look, fading in and out.
		if hover then
			B.Draw(b.DisorderEdges, ShapeAt(i), ColourOf(g), 0.9, Display.LitStyle(), Display.LitBrighter(),
				{ appear = swelling.s })
		else
			B.Draw(b.DisorderEdges, ShapeAt(i), ColourOf(g), 0.9, Display.ActiveStyle(), false,
				{ breath = swelling.s })
		end
		drawn[b] = true
		return
	end
	B.Draw(b.DisorderEdges, ShapeAt(i), ColourOf(g), 0.9, isLit and Display.LitStyle() or Display.ActiveStyle(),
		isLit and Display.LitBrighter(), { strong = focus, faded = focus and not isLit, quiet = Display.Neutral(),
			breath = isLit and breath or nil })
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
	lit, breath = g, nil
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
-- chip would take, what the custom rule being typed matches. Drawn at once.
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

-- The lit group breathing (Motion.lua): b from 0 to 1, or nil when it stops; only its buttons are drawn again.
function BagBorders.Breathe(b)
	if not lit then
		return
	end
	breath = b
	if painted then
		for i = 1, painted.n do
			if painted.groups[i] == lit then
				ns.Safe(DrawAt, i)
			end
		end
	end
	for _, fn in ipairs(breathWatchers) do
		ns.Safe(fn, b)
	end
end

function BagBorders.OnBreathe(fn)
	breathWatchers[#breathWatchers + 1] = fn
end

-- An idle moment's group g swelling s of the way, 0 to 1 (Motion.lua); g nil: none, the one before drawn as it rests.
function BagBorders.Swell(g, s)
	local old = swelling and swelling.g
	swelling = g and { g = g, s = s } or nil
	if painted then
		for i = 1, painted.n do
			local gi = painted.groups[i]
			if gi and (gi == g or gi == old) then
				ns.Safe(DrawAt, i)
			end
		end
	end
end

-- The group swelling now, and how far (for the tests).
function BagBorders.Swelling()
	return swelling and swelling.g, swelling and swelling.s
end

-- Group g's buttons in the last layout, each { button, col, row } on the bag's grid (row 0 at the top), for a glint
-- to cross (Motion.lua); none when no borders are drawn.
function BagBorders.Cells(g)
	local out = {}
	if not painted then
		return out
	end
	for i = 1, painted.n do
		if painted.groups[i] == g then
			local at = i + painted.lead - 1
			out[#out + 1] = { button = shown.list[i], col = at % ns.Borders.COLS, row = math.floor(at / ns.Borders.COLS) }
		end
	end
	return out
end

-- The groups in the last layout, each once (nil when none are drawn).
function BagBorders.Groups()
	if not painted then
		return nil
	end
	local seen, out = {}, {}
	for i = 1, painted.n do
		local g = painted.groups[i]
		if g and not seen[g] then
			seen[g] = true
			out[#out + 1] = g
		end
	end
	return out
end

-- The bag, shown and not pointed at.
function BagBorders.Resting()
	return bag ~= nil and bag:IsShown() and not bag:IsMouseOver()
end

-- At login (BagView.Setup): the bag closing puts the lit group out.
function BagBorders.Setup(frame)
	bag = frame
	if frame.HookScript then
		frame:HookScript("OnHide", function()
			holding = nil
			ns.Safe(Light, nil)
		end)
	end
end
