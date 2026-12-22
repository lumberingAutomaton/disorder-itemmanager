-- Glass, a look for the category borders (Borders/Looks.lua): each group a pane of coloured glass, no rim, the gaps
-- between groups filled with dark lead (the bag's own dark, a shade darker: it keeps neighbouring panes crisp).
-- - The pane: PANE_A strong over the run's slots and the gaps between them, each spot covered once (as in
--   BorderedGlass.lua).
-- - The lead: LEAD, opaque, filling the whole gap along each of the run's edges and reaching across the gap at each
--   end, so the joins where gaps cross are filled too. Opaque, so a gap two neighbouring runs both lead looks the same
--   as one; drawn over the panes.
-- - Lit (the group pointed at, with a look at rest): LIT_PANE_A; with the bag panel open, lit STRONG_PANE_A and the
--   other groups FADED_PANE_A. The lead stays as it is.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Looks/Glass.lua"] = true -- see ns.FILES (Core.lua)
local B = ns.Borders

local PANE_A, LIT_PANE_A, STRONG_PANE_A, FADED_PANE_A = 0.32, 0.5, 0.6, 0.08
local LEAD = { 0.07, 0.06, 0.05 }
local GAP = B.GAP

local Glass = { id = "pane", name = "Glass", blurb = "Glass lays a pane of coloured glass over them.", order = 20 }
Glass.PANE_A, Glass.LIT_PANE_A, Glass.LEAD = PANE_A, LIT_PANE_A, LEAD

function Glass.Make(frame, sublevel)
	-- fill: the pane; 1 to 4: the lead along the top, right, bottom and left.
	local p = { frame = frame, fill = frame:CreateTexture(nil, "OVERLAY", nil, sublevel) }
	for k = 1, 4 do
		p[k] = frame:CreateTexture(nil, "OVERLAY", nil, math.min(sublevel + 1, 7))
	end
	return p
end

function Glass.Hide(p)
	p.fill:Hide()
	for k = 1, 4 do
		p[k]:Hide()
	end
end

-- Each side's lead, the gap outside it, reaching across the gaps at both ends: { from, to } as SetPoint offsets.
local LEAD_AT = {
	{ { "BOTTOMLEFT", "TOPLEFT", -GAP, 0 }, { "TOPRIGHT", "TOPRIGHT", GAP, GAP } },          -- top
	{ { "TOPLEFT", "TOPRIGHT", 0, GAP }, { "BOTTOMRIGHT", "BOTTOMRIGHT", GAP, -GAP } },       -- right
	{ { "TOPLEFT", "BOTTOMLEFT", -GAP, 0 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", GAP, -GAP } },   -- bottom
	{ { "TOPRIGHT", "TOPLEFT", 0, GAP }, { "BOTTOMLEFT", "BOTTOMLEFT", -GAP, -GAP } },       -- left
}

function Glass.Draw(p, shape, c, how)
	c = B.Soft(c)
	local a = PANE_A
	if how.lit and how.strong then
		a = STRONG_PANE_A
	elseif how.lit then
		a = LIT_PANE_A
	elseif how.faded then
		a = FADED_PANE_A
	end
	a = B.Breath(a, how, LIT_PANE_A, STRONG_PANE_A)
	local e = shape.edge
	-- The pane: this slot, and the gap to its right and the one below when the run carries on that way.
	p.fill:ClearAllPoints()
	p.fill:SetPoint("TOPLEFT", 0, 0)
	p.fill:SetPoint("BOTTOMRIGHT", e[2] and 0 or GAP, e[3] and 0 or -GAP)
	p.fill:SetColorTexture(c[1], c[2], c[3], a)
	p.fill:Show()
	for k = 1, 4 do
		local lead, at = p[k], LEAD_AT[k]
		lead:ClearAllPoints()
		lead:SetPoint(at[1][1], p.frame, at[1][2], at[1][3], at[1][4])
		lead:SetPoint(at[2][1], p.frame, at[2][2], at[2][3], at[2][4])
		lead:SetColorTexture(LEAD[1], LEAD[2], LEAD[3], B.Breath(1, how, 1, 1))
		lead:SetShown(e[k])
	end
end

B.AddLook(Glass)
