-- Kit: what the looks (View/Looks/*.lua) draw with: placing pieces along a slot's outline, the 45 degree corners,
-- fading.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Borders/Kit.lua"] = true -- see ns.FILES (Core.lua)
local Borders = ns.Borders

local GAP = Borders.GAP

-- How far each side's piece reaches past the slot at each end, by the kind of end (Shape): reaches = { outer, inner,
-- on } (negative: stops short). "on" at the first end is 0: the next slot's piece reaches it.
function Borders.Ends(shape, reaches)
	local out = {}
	for k = 1, 4 do
		out[k] = {}
		for e = 1, 2 do
			local kd = shape.kind[k][e]
			out[k][e] = (kd == "on" and e == 1) and 0 or reaches[kd]
		end
	end
	return out
end

-- Corners (cut corners looked chipped, worst in white; of four tried in game, this looked best): at an outer corner both lines stop DIAG pixels short, joined by a short line at 45 degrees, drawn smooth.
local DIAG = 3

-- A line `w` wide, its outer edge `at` outside the icon: how far each side's piece reaches past the slot at each end,
-- the outer corners DIAG short. Ends as Borders.Ends gives them.
function Borders.LineEnds(shape, w, at)
	return Borders.Ends(shape, { outer = at - DIAG, inner = GAP - (at - w), on = GAP })
end

-- The 45 degree pieces: four lines (top left, top right, bottom right, bottom left), made on `frame`. Without the
-- game's lines (CreateLine), none: those corners are left open.
function Borders.MakeCorners(frame, sublevel)
	local list = {}
	if frame.CreateLine then
		for k = 1, 4 do
			list[k] = frame:CreateLine(nil, "OVERLAY", nil, sublevel)
		end
	end
	return list
end

function Borders.HideCorners(list)
	for _, l in ipairs(list) do
		l:Hide()
	end
end

-- Show the 45 degree pieces at the shape's outer corners, for a line `w` wide `at` outside the icon, colour c, alpha a;
-- each from where the one side stops to where the other does, no further: a pixel drawn twice shows as a bright dot
-- in a see-through line (as at the panel's row corners, in the quiet white).
local CORNER_AT = { { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMRIGHT", -1, 1 }, { "BOTTOMLEFT", 1, 1 } }
function Borders.DrawCorners(list, shape, w, at, c, a)
	local d = DIAG
	for k, l in ipairs(list) do
		if shape.corner[k] then
			local point, sx, sy = CORNER_AT[k][1], CORNER_AT[k][2], CORNER_AT[k][3]
			-- From the top or bottom line's end to the side's, as distances in from the corner; sx and sy turn them into
			-- offsets from its anchor (right +1 from a left corner, down -1 from a top one).
			local x1, y1 = d - at, w / 2 - at
			local x2, y2 = w / 2 - at, d - at
			l:SetStartPoint(point, sx * x1, sy * y1)
			l:SetEndPoint(point, sx * x2, sy * y2)
			l:SetThickness(w)
			l:SetColorTexture(c[1], c[2], c[3], a)
			l:Show()
		else
			l:Hide()
		end
	end
end

-- Four textures (top, right, bottom, left) w thick.
function Borders.Sides(list, w)
	list[1]:SetHeight(w)
	list[2]:SetWidth(w)
	list[3]:SetHeight(w)
	list[4]:SetWidth(w)
end

-- Four side pieces, `inset` from the slot's edge (negative: outside it), reaching ends[k] past the slot at each end.
function Borders.PlaceSides(list, ends, inset)
	list[1]:ClearAllPoints()
	list[1]:SetPoint("TOPLEFT", -ends[1][1], -inset)
	list[1]:SetPoint("TOPRIGHT", ends[1][2], -inset)
	list[2]:ClearAllPoints()
	list[2]:SetPoint("TOPRIGHT", -inset, ends[2][1])
	list[2]:SetPoint("BOTTOMRIGHT", -inset, -ends[2][2])
	list[3]:ClearAllPoints()
	list[3]:SetPoint("BOTTOMLEFT", -ends[3][1], inset)
	list[3]:SetPoint("BOTTOMRIGHT", ends[3][2], inset)
	list[4]:ClearAllPoints()
	list[4]:SetPoint("TOPLEFT", inset, ends[4][1])
	list[4]:SetPoint("BOTTOMLEFT", inset, -ends[4][2])
end

-- A texture in colour c, fading from alpha `from` at the start of `orient` (the bottom for VERTICAL, the left for
-- HORIZONTAL) to `to`. Older clients' SetGradientAlpha if there's no SetGradient with colours; flat if neither.
function Borders.Fade(t, orient, c, from, to)
	t:SetColorTexture(1, 1, 1, 1)
	if CreateColor and t.SetGradient then
		t:SetGradient(orient, CreateColor(c[1], c[2], c[3], from), CreateColor(c[1], c[2], c[3], to))
	elseif t.SetGradientAlpha then
		t:SetGradientAlpha(orient, c[1], c[2], c[3], from, c[1], c[2], c[3], to)
	else
		t:SetColorTexture(c[1], c[2], c[3], (from + to) / 2)
	end
end

-- Breathing (how.breath, 0 to 1: Motion.lua): a strength as drawn (`base`), moved by how.breath toward the look's
-- strong lit strength, or with the bag panel open (how.strong: already strong) toward its plain lit one; so the group
-- pointed at swells and settles. Without how.breath: `base`. Appearing (how.appear, 0 to 1: a group not shown at
-- rest, swelling into view and out): that much of it. Every strength a look draws goes through here, so each fades.
function Borders.Breath(base, how, litA, strongA)
	local a = base
	if how.breath then
		local target = how.strong and litA or strongA
		a = base + (target - base) * how.breath
	end
	return a * (how.appear or 1)
end
