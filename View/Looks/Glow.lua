-- Glow, a look for the category borders (Borders/Looks.lua): a line on the icon's outermost pixels with a glow
-- inside it, fading out over the icon's edge.
-- - The line: LINE_W wide, its outer edge LINE_AT outside the icon (0: on it; 1 pixel out looked wrong). 2 pixels,
--   after 3, 2 and 1 were tried. Outer corners as Borders.LineEnds and Borders.DrawCorners finish them (at 45
--   degrees).
-- - The glow: GLOW_W wide inside the line, GLOW_A strong at the line fading to nothing, added to what's under it.
-- - Lit (the group pointed at, with borders shown always): the line at full, the glow LIT_GLOW_A. With the bag panel open, lit
--   glows STRONG_GLOW_A and the other groups fade (FADED_LINE_A, FADED_GLOW_A).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Looks/Glow.lua"] = true -- see ns.FILES (Core.lua)
local B = ns.Borders

local LINE_W, LINE_AT, GLOW_W, GLOW_A, LIT_GLOW_A = 2, 0, 6, 0.35, 0.55
-- While the bag panel is open: lit stronger, the other groups faded.
local STRONG_GLOW_A, FADED_LINE_A, FADED_GLOW_A = 0.8, 0.3, 0.08
-- Quiet (how.quiet: the white the sorting view draws with no look chosen, which at full strength was far too bright):
-- a dim line and no glow at rest, a clear line and a soft glow lit, the others nearly gone.
local QUIET = { line = 0.3, glow = 0, litLine = 0.85, litGlow = 0.3, fadedLine = 0.1, fadedGlow = 0 }
local LINE_OUT = LINE_AT - LINE_W -- the line's inner edge, outside the icon (negative: inside it)
local GAP = B.GAP

local Glow = { id = "glow", name = "Glow", blurb = "Glow outlines them.", order = 10 }
Glow.LINE_W, Glow.LINE_OUT = LINE_W, LINE_OUT

-- How far each side's glow reaches past the slot at each end (top and bottom, then the sides; the line's:
-- Borders.LineEnds). Every glow runs from the line's inner edge, so at an outer corner the top or bottom and the side
-- overlap, the corner lit twice (when the top and bottom glows stopped at the side ones, each corner showed a
-- hard seam where the two fades met).
Glow.REACHES = {
	glowTB = { outer = LINE_OUT, inner = GAP - LINE_OUT, on = GAP },
	glowLR = { outer = LINE_OUT, inner = GAP - LINE_OUT, on = GAP },
}
function Glow.Ends(shape, which)
	return B.Ends(shape, Glow.REACHES[which])
end

function Glow.Make(frame, sublevel)
	local p = { glow = {} }
	for k = 1, 4 do
		p[k] = frame:CreateTexture(nil, "OVERLAY", nil, sublevel)
		p.glow[k] = frame:CreateTexture(nil, "OVERLAY", nil, sublevel)
		p.glow[k]:SetBlendMode("ADD")
	end
	B.Sides(p, LINE_W)
	B.Sides(p.glow, GLOW_W)
	p.corners = B.MakeCorners(frame, sublevel)
	return p
end

function Glow.Hide(p)
	for k = 1, 4 do
		p[k]:Hide()
		p.glow[k]:Hide()
	end
	B.HideCorners(p.corners)
end

-- Only the run's edge sides show.
function Glow.Draw(p, shape, c, how)
	c = B.Soft(c)
	local a, glowA = how.alpha or 0.9, GLOW_A
	if how.quiet then
		a, glowA = QUIET.line, QUIET.glow
		if how.lit then
			a, glowA = QUIET.litLine, QUIET.litGlow
		elseif how.faded then
			a, glowA = QUIET.fadedLine, QUIET.fadedGlow
		end
	elseif how.lit then
		a, glowA = 1, how.strong and STRONG_GLOW_A or LIT_GLOW_A
	elseif how.faded then
		a, glowA = FADED_LINE_A, FADED_GLOW_A
	end
	if not how.quiet then
		a, glowA = B.Breath(a, how, 1, 1), B.Breath(glowA, how, LIT_GLOW_A, STRONG_GLOW_A)
	end
	B.PlaceSides(p, B.LineEnds(shape, LINE_W, LINE_AT), -LINE_AT)
	B.DrawCorners(p.corners, shape, LINE_W, LINE_AT, c, a)
	local tb, lr = Glow.Ends(shape, "glowTB"), Glow.Ends(shape, "glowLR")
	B.PlaceSides(p.glow, { tb[1], lr[2], tb[3], lr[4] }, -LINE_OUT)
	B.Fade(p.glow[1], "VERTICAL", c, 0, glowA) -- strongest at the top
	B.Fade(p.glow[2], "HORIZONTAL", c, 0, glowA) -- at the right
	B.Fade(p.glow[3], "VERTICAL", c, glowA, 0) -- at the bottom
	B.Fade(p.glow[4], "HORIZONTAL", c, glowA, 0) -- at the left
	for k = 1, 4 do
		p[k]:SetColorTexture(c[1], c[2], c[3], a)
		p[k]:SetShown(shape.edge[k])
		p.glow[k]:SetShown(shape.edge[k] and glowA > 0)
	end
end

B.AddLook(Glow)
