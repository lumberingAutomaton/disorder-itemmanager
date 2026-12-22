-- Bordered glass, a look for the category borders (Borders/Looks.lua): a pane of coloured glass over the run, with
-- a rim (Glass.lua: the pane alone). Its id is "glass", the name saved settings know it by. A fill GLASS_A strong
-- over the run's slots and the gaps between them, each spot covered once (a slot's fill reaches across the gap to
-- its right and the one below when they're its group's), and a rim: the same line as Glow's, RIM_A strong, no glow.
-- Lit (the group pointed at, with a look at rest): LIT_GLASS_A and LIT_RIM_A; with the bag panel open, lit STRONG_ and
-- the other groups FADED_.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Looks/BorderedGlass.lua"] = true -- see ns.FILES (Core.lua)
local B = ns.Borders

local LINE_W, LINE_AT = 2, 0
local GLASS_A, RIM_A, LIT_GLASS_A, LIT_RIM_A = 0.22, 0.6, 0.35, 0.85
-- While the bag panel is open (lit from a row, anything less is too subtle): lit stronger, the rest faded.
local STRONG_GLASS_A, STRONG_RIM_A, FADED_GLASS_A, FADED_RIM_A = 0.45, 1, 0.06, 0.25
local GAP = B.GAP

local Glass = { id = "glass", name = "Bordered glass",
	blurb = "Bordered glass lays a pane of coloured glass over them, with a rim.", order = 25 }
Glass.GLASS_A, Glass.LIT_GLASS_A, Glass.LINE_W, Glass.LINE_OUT = GLASS_A, LIT_GLASS_A, LINE_W, LINE_AT - LINE_W
Glass.STRONG_GLASS_A, Glass.FADED_GLASS_A = STRONG_GLASS_A, FADED_GLASS_A

function Glass.Make(frame, sublevel)
	local p = { fill = frame:CreateTexture(nil, "OVERLAY", nil, sublevel) }
	for k = 1, 4 do
		p[k] = frame:CreateTexture(nil, "OVERLAY", nil, sublevel)
	end
	B.Sides(p, LINE_W)
	p.corners = B.MakeCorners(frame, sublevel)
	return p
end

function Glass.Hide(p)
	p.fill:Hide()
	for k = 1, 4 do
		p[k]:Hide()
	end
	B.HideCorners(p.corners)
end

function Glass.Draw(p, shape, c, how)
	c = B.Soft(c)
	local fillA, rimA = GLASS_A, RIM_A
	if how.lit and how.strong then
		fillA, rimA = STRONG_GLASS_A, STRONG_RIM_A
	elseif how.lit then
		fillA, rimA = LIT_GLASS_A, LIT_RIM_A
	elseif how.faded then
		fillA, rimA = FADED_GLASS_A, FADED_RIM_A
	end
	fillA, rimA = B.Breath(fillA, how, LIT_GLASS_A, STRONG_GLASS_A), B.Breath(rimA, how, LIT_RIM_A, STRONG_RIM_A)
	-- The pane: this slot, and the gap to its right and the one below when the run carries on that way.
	p.fill:ClearAllPoints()
	p.fill:SetPoint("TOPLEFT", 0, 0)
	p.fill:SetPoint("BOTTOMRIGHT", shape.edge[2] and 0 or GAP, shape.edge[3] and 0 or -GAP)
	p.fill:SetColorTexture(c[1], c[2], c[3], fillA)
	p.fill:Show()
	B.PlaceSides(p, B.LineEnds(shape, LINE_W, LINE_AT), -LINE_AT)
	B.DrawCorners(p.corners, shape, LINE_W, LINE_AT, c, rimA)
	for k = 1, 4 do
		p[k]:SetColorTexture(c[1], c[2], c[3], rimA)
		p[k]:SetShown(shape.edge[k])
	end
end

B.AddLook(Glass)
