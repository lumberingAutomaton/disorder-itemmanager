-- Look: what the bag panel, the palette and the Saves view share so they read as one: colours, backdrops, plates and
-- rims, a row's size and its item icons, and the bag they sit beside.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["UI/Look.lua"] = true -- see ns.FILES (Core.lua)
local Look = {}
ns.Look = Look

-- The bag the panel, the palette and the previews sit beside.
function Look.Bag()
	return ContainerFrameCombinedBags
end

Look.SAND = { 0.78, 0.66, 0.43 }    -- Free Space, and the gap's group in the bag
Look.NEUTRAL = { 0.85, 0.85, 0.85 } -- a row or chip with no colour of its own
Look.WASH_A = 0.16                  -- a row's hover wash: its colour times this, added over it

-- The rows of the bag panel's views: a bag slot tall, the bag's gap between them, up to ICONS item icons, then text.
Look.ROW = { H = 37, GAP = 5, ICON = 31, ICONS = 3 }
Look.ROW.TEXT_X = 3 + Look.ROW.ICONS * (Look.ROW.ICON + 3) + 6

-- Backdrops: a panel (the bag panel, the palette), a popup (the menu, the Custom editor), a flat plate with a 1 px edge.
local PANEL_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local POPUP_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
Look.FLAT_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

function Look.StylePanel(f)
	f:SetBackdrop(PANEL_BACKDROP)
	f:SetBackdropColor(0.04, 0.04, 0.05, 0.94)
	f:SetBackdropBorderColor(0.4, 0.36, 0.3, 1)
end

function Look.StylePopup(f)
	f:SetBackdrop(POPUP_BACKDROP)
	f:SetBackdropColor(0.09, 0.08, 0.05, 1)
	f:SetBackdropBorderColor(1, 0.82, 0, 1)
end
-- The hover wash in colour c. Its strength goes in its colour, not its alpha: a texture's alpha is one value in the
-- game, and the list sets it to 0 and back to 1 in a drag, which made the wash full strength (user, 2026-12-15: far
-- too bright). Added light, so the colour times WASH_A at full alpha is the colour at WASH_A.
function Look.Wash(f, c)
	local glow = f:GetHighlightTexture()
	if glow then
		glow:SetVertexColor(c[1] * Look.WASH_A, c[2] * Look.WASH_A, c[3] * Look.WASH_A, 1)
	end
end

-- A plate (f.plate) under a button, its 1 px rim (f.rim, top, right, bottom, left) and a neutral hover wash.
function Look.MakePlate(f)
	f:SetHighlightTexture("Interface\\Buttons\\WHITE8X8", "ADD")
	Look.Wash(f, Look.NEUTRAL)
	f.plate = f:CreateTexture(nil, "BACKGROUND")
	f.plate:SetAllPoints()
	f.rim = {}
	for k = 1, 4 do
		f.rim[k] = f:CreateTexture(nil, "BORDER")
	end
	f.rim[1]:SetPoint("TOPLEFT")
	f.rim[1]:SetPoint("TOPRIGHT")
	f.rim[1]:SetHeight(1)
	f.rim[2]:SetPoint("TOPRIGHT")
	f.rim[2]:SetPoint("BOTTOMRIGHT")
	f.rim[2]:SetWidth(1)
	f.rim[3]:SetPoint("BOTTOMLEFT")
	f.rim[3]:SetPoint("BOTTOMRIGHT")
	f.rim[3]:SetHeight(1)
	f.rim[4]:SetPoint("TOPLEFT")
	f.rim[4]:SetPoint("BOTTOMLEFT")
	f.rim[4]:SetWidth(1)
end

function Look.Rim(f, r, g, b, a)
	for k = 1, 4 do
		f.rim[k]:SetColorTexture(r, g, b, a)
		f.rim[k]:Show()
	end
end

function Look.HideRim(f)
	for k = 1, 4 do
		f.rim[k]:Hide()
	end
end

-- A plate's two everyday looks, with its text: "dim" (none of it in the bag) or "normal".
local PLATES = {
	dim = { plate = { 0.08, 0.08, 0.09, 0.85 }, rim = { 0.25, 0.24, 0.22, 1 }, text = { 0.5, 0.5, 0.5 } },
	normal = { plate = { 0.14, 0.14, 0.16, 0.9 }, rim = { 0.4, 0.37, 0.32, 1 }, text = { 0.92, 0.92, 0.92 } },
}

function Look.PlateStyle(f, style, text)
	local s = PLATES[style]
	f.plate:SetColorTexture(s.plate[1], s.plate[2], s.plate[3], s.plate[4])
	Look.Rim(f, s.rim[1], s.rim[2], s.rim[3], s.rim[4])
	if text then
		text:SetTextColor(s.text[1], s.text[2], s.text[3])
	end
end

-- A dark plate tinted with colour c (a dragged row's copy, the row a drop would join): r, g, b.
function Look.Tinted(c)
	return 0.1 + c[1] * 0.22, 0.1 + c[2] * 0.22, 0.1 + c[3] * 0.22
end

-- A row's item icons (f.pics), left to right from its left edge.
function Look.MakePics(f)
	local R = Look.ROW
	f.pics = {}
	for k = 1, R.ICONS do
		local t = f:CreateTexture(nil, "ARTWORK")
		t:SetSize(R.ICON, R.ICON)
		t:SetPoint("LEFT", 3 + (k - 1) * (R.ICON + 3), 0)
		f.pics[k] = t
	end
end
