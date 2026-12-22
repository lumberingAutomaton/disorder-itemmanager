-- Looks: the looks' registry, and drawing a slot in one.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Borders/Looks.lua"] = true -- see ns.FILES (Core.lua)
local Borders = ns.Borders

-- Pluggable: a look is a file, dropped into the addon's looks folder or in an addon of its own that loads after this
-- one, calling Borders.AddLook with a table:
--   id     unique, what the setting saves ("glow")
--   name   its radio button in the settings ("Glow")
--   blurb  optional: a sentence for the settings' help ("Glow outlines them.")
--   order  where it sits among the radio buttons, lowest first
--   Make(frame, sublevel)    -> pieces: its textures for one slot, made on `frame` under OVERLAY `sublevel`
--   Draw(pieces, shape, colour, how)  one slot: shape from Borders.Shape, colour {r, g, b} (not softened yet);
--                            how.alpha: the line's strength asked for, how.lit: the group pointed at;
--                            how.strong: lit stands out more, how.faded: another group is lit, this one faded (both
--                            while the bag panel is open); how.breath (optional, 0 to 1): the group pointed at is
--                            breathing, its strength moved that far (Borders.Breath); how.appear
--                            (optional, 0 to 1): a group not shown at rest fading in and out, drawn at that much of
--                            its strength (Borders.Breath); a look may ignore either
--   Hide(pieces)
-- A look that errors is put out for that slot (its pieces hidden) and remembered in look.failed; the rest go on.

local looks = {}

function Borders.AddLook(look)
	assert(type(look) == "table" and type(look.id) == "string" and look.Make and look.Draw and look.Hide,
		"Borders.AddLook: needs id, Make, Draw and Hide")
	looks[look.id] = look
end

function Borders.Look(id)
	return id and looks[id]
end

-- Every look, by order then name.
function Borders.Looks()
	local list = {}
	for _, look in pairs(looks) do
		list[#list + 1] = look
	end
	table.sort(list, function(a, b)
		local oa, ob = a.order or 100, b.order or 100
		if oa ~= ob then
			return oa < ob
		end
		return tostring(a.name or a.id) < tostring(b.name or b.id)
	end)
	return list
end

-- Hovers and idles ------------------------------------------------------------------------------------------------
-- The effects: two more lists, pluggable the same way, separate from the looks. An effect may be in either or both,
-- under one id: the settings show it as one row, a box for each list it's in, and the player ticks any number.
--   A hover, Borders.AddHover: what the group pointed at does.
--     id, name, order   as a look's
--     bright  optional: the group is drawn lit (brighter)
--     Begin(g, kit)     optional: called as group g lights up (kit: Motion.lua's, e.g. kit.Glint(g))
--     Breath(t)         optional: while lit, t seconds in: its breathing, 0 to 1 (Borders.Breath), or nil
--   An idle, Borders.AddIdle: what the resting bag does now and then, to one group (Motion.lua says when, and picks
--   one of those ticked).
--     id, name, order   as a look's
--     Moment(kit)       one such moment (kit.RandomGroup(), kit.Glint(g), kit.Swell(g, curve), kit.Groups(),
--                       kit.random)

local function Registry(kind)
	local all = {}
	local function Add(entry)
		assert(type(entry) == "table" and type(entry.id) == "string", "Borders: a " .. kind .. " needs an id")
		all[entry.id] = entry
	end
	local function Get(id)
		return id and all[id]
	end
	local function List()
		local list = {}
		for _, e in pairs(all) do
			list[#list + 1] = e
		end
		table.sort(list, function(a, b)
			local oa, ob = a.order or 100, b.order or 100
			if oa ~= ob then
				return oa < ob
			end
			return tostring(a.name or a.id) < tostring(b.name or b.id)
		end)
		return list
	end
	return Add, Get, List
end

Borders.AddHover, Borders.Hover, Borders.Hovers = Registry("hover")
Borders.AddIdle, Borders.Idle, Borders.Idles = Registry("idle")

-- Pieces ---------------------------------------------------------------------------------------------------------

-- A slot's holder: each look's pieces on `frame`, made the first time that look draws there.
function Borders.MakeEdges(frame, sublevel)
	return { frame = frame, sublevel = sublevel, pieces = {} }
end

local function HideLook(e, id)
	local look, pieces = looks[id], e.pieces[id]
	if look and pieces then
		ns.Safe(look.Hide, pieces)
	end
end

function Borders.HideEdges(e)
	if e.active then
		HideLook(e, e.active)
		e.active = nil
	end
end

-- The pieces the slot shows now, and their look's id.
function Borders.Pieces(e)
	return e.active and e.pieces[e.active], e.active
end

-- Draw a slot in look `id` (glow if not given; the first look if that isn't there either), colour c, line alpha a;
-- lit: the group pointed at; more (optional): { strong, faded, quiet, breath, appear }, as for a look's how (quiet: the
-- sorting view's white with no look chosen; a look may ignore it). Another look drawn there before
-- is hidden.
function Borders.Draw(e, shape, c, a, id, lit, more)
	local look = looks[id or "glow"] or looks.glow or Borders.Looks()[1]
	if not look then
		return
	end
	if e.active and e.active ~= look.id then
		HideLook(e, e.active)
	end
	e.active = look.id
	local ok, err = ns.Safe(function()
		e.pieces[look.id] = e.pieces[look.id] or look.Make(e.frame, e.sublevel)
		look.Draw(e.pieces[look.id], shape, c, { alpha = a, lit = lit and true or false,
			strong = more and more.strong and true or false, faded = more and more.faded and true or false,
			quiet = more and more.quiet and true or false, breath = more and more.breath or nil,
			appear = more and more.appear or nil })
	end)
	if not ok then
		look.failed = err
		HideLook(e, look.id)
	end
end
