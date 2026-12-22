-- Tray, a look for the category borders (Borders/Looks.lua): each group's items sit on a coloured tray, behind them.
-- A plate TRAY_A strong under the run's slots (the icons cover it; it shows in the gaps): across the gaps between the
-- run's own slots, and MARGIN pixels past its edges, so neighbouring trays stay apart. Each spot covered once, as in
-- BorderedGlass.lua (a slot's plate reaches across the gap to its right and the one below when they're its group's).
-- Lit (the group pointed at, with a look at rest): LIT_TRAY_A; with the bag panel open, lit STRONG_TRAY_A and the other
-- groups FADED_TRAY_A.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Looks/Tray.lua"] = true -- see ns.FILES (Core.lua)
local B = ns.Borders

local MARGIN = 2 -- of the gap's 5 pixels at a run's edge: 2 from each side leaves 1 between neighbouring trays
local TRAY_A, LIT_TRAY_A, STRONG_TRAY_A, FADED_TRAY_A = 0.55, 0.8, 0.9, 0.15
local GAP = B.GAP

local Tray = { id = "tray", name = "Tray", blurb = "Tray sets them on coloured trays.", order = 30 }
Tray.MARGIN, Tray.TRAY_A, Tray.LIT_TRAY_A = MARGIN, TRAY_A, LIT_TRAY_A

-- Behind the icons: the frame's background layer, over its own backdrop (sublevel -8).
function Tray.Make(frame)
	return { fill = frame:CreateTexture(nil, "BACKGROUND", nil, -7) } -- fill: the plate
end

function Tray.Hide(p)
	p.fill:Hide()
end

function Tray.Draw(p, shape, c, how)
	c = B.Soft(c)
	local a = TRAY_A
	if how.lit and how.strong then
		a = STRONG_TRAY_A
	elseif how.lit then
		a = LIT_TRAY_A
	elseif how.faded then
		a = FADED_TRAY_A
	end
	a = B.Breath(a, how, LIT_TRAY_A, STRONG_TRAY_A)
	local e = shape.edge
	p.fill:ClearAllPoints()
	p.fill:SetPoint("TOPLEFT", e[4] and -MARGIN or 0, e[1] and MARGIN or 0)
	p.fill:SetPoint("BOTTOMRIGHT", e[2] and MARGIN or GAP, e[3] and -MARGIN or -GAP)
	p.fill:SetColorTexture(c[1], c[2], c[3], a)
	p.fill:Show()
end

B.AddLook(Tray)
