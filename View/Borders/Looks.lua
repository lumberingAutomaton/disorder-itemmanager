-- Looks: the looks' registry, and drawing a slot in one.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Borders/Looks.lua"] = true -- see ns.FILES (Core.lua)
local Borders = ns.Borders

-- Pluggable (user, 2026-12-15: "a loader where we can drop in a new lua file"). A look is a file, in Disorder's
-- Looks folder or in an addon of its own that loads after Disorder, calling Borders.AddLook with a table:
--   id     unique, what the setting saves ("glow")
--   name   its radio button in Options ("Glow")
--   blurb  optional: a sentence for Options' help ("Glow outlines them.")
--   order  where it sits among the radio buttons, lowest first
--   Make(frame, sublevel)    -> pieces: its textures for one slot, made on `frame` under OVERLAY `sublevel`
--   Draw(pieces, shape, colour, how)  one slot: shape from Borders.Shape, colour {r, g, b} (not softened yet);
--                            how.alpha: the line's strength asked for, how.lit: the group pointed at;
--                            how.strong: lit stands out more, how.faded: another group is lit, this one faded (both
--                            while the bag panel is open: the bag customizer, user 2026-12-15)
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
-- lit: the group pointed at; more (optional): { strong, faded, quiet }, as for a look's how (quiet: the Sorting view's
-- white with no look chosen; a look may ignore it). Another look drawn there before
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
			quiet = more and more.quiet and true or false })
	end)
	if not ok then
		look.failed = err
		HideLook(e, look.id)
	end
end
