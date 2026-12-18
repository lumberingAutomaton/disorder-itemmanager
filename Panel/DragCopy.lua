-- DragCopy: the copy that follows the pointer while something is dragged: a row of the sorting view's list, a palette
-- chip, a save. A row's size and look, its icons and name on a plate in the drag's colour, so the pickup shows. Off the
-- panel it can turn red and read what letting go would do (L("RemoveEntry"), L("DiscardSave")).
-- One at a time.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/DragCopy.lua"] = true -- see ns.FILES (Core.lua)
local DragCopy = {}
ns.DragCopy = DragCopy
local Look = ns.Look

local OUT = { 0.9, 0.2, 0.15 } -- off the panel: letting go removes it, or deletes it

local copy   -- the frame, made the first time; copy.pics, copy.label, copy.out (red, off the panel) as a row's
local colour -- its plate's colour, as shown

local function Plate(c)
	local r, g, b = Look.Tinted(c)
	copy:SetBackdropColor(r, g, b, 0.95)
	copy:SetBackdropBorderColor(c[1], c[2], c[3], 1)
end

local function Follow()
	if not copy.follow then
		return -- let go: it stays where it was dropped while a menu asks
	end
	local x, y = GetCursorPosition()
	local scale = copy:GetEffectiveScale()
	copy:ClearAllPoints()
	copy:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / scale + 12, y / scale)
end

local function Make()
	copy = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	copy:SetFrameStrata("TOOLTIP")
	copy:SetBackdrop(Look.FLAT_BACKDROP)
	Look.MakePics(copy)
	copy.label = copy:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	copy.label:SetJustifyH("LEFT")
	copy.label:SetWordWrap(false)
	copy:SetScript("OnUpdate", Follow)
	copy:Hide()
end

-- Show it, following the pointer. spec:
--   icons    textures by place (false: none), or fn(pics) that paints them (the saves view: atlases, coords)
--   label    its name
--   colour   its plate's colour ({ r, g, b })
--   like     the frame it copies: its width and scale (a row; nil for none yet: `width` and `scale` then)
--   divider  the free-space line's: its word centred, no icons
function DragCopy.Show(spec)
	if not copy then
		Make()
	end
	colour = spec.colour
	local like = spec.like
	copy:SetScale((like and like:GetEffectiveScale() or spec.scale or 1) / UIParent:GetEffectiveScale())
	copy:SetSize(like and like:GetWidth() or spec.width, Look.ROW.H)
	Plate(colour)
	copy:SetAlpha(0.9)
	copy.label:ClearAllPoints()
	copy.label:SetTextColor(1, 1, 1)
	if type(spec.icons) == "function" then
		spec.icons(copy.pics)
	else
		for k = 1, Look.ROW.ICONS do
			local tex = not spec.divider and spec.icons[k]
			copy.pics[k]:SetTexCoord(0, 1, 0, 1)
			copy.pics[k]:SetShown(tex ~= nil and tex ~= false)
			if tex then
				copy.pics[k]:SetTexture(tex)
			end
		end
	end
	if spec.divider then
		copy.label:SetPoint("CENTER")
		copy.label:SetText(ns.L("LootGap"))
	else
		copy.label:SetPoint("LEFT", Look.ROW.TEXT_X, 0)
		copy.label:SetPoint("RIGHT", -8, 0)
		copy.label:SetText(spec.label)
	end
	copy.name, copy.out = spec.label, nil
	copy.follow = true
	copy:SetFrameStrata("TOOLTIP")
	Follow()
	copy:Show()
end

-- Off the panel (`on`): red, reading `word` (L("RemoveEntry") if none); back over it: as shown.
function DragCopy.Out(on, word)
	if not copy or (copy.out or false) == on then
		return
	end
	copy.out = on
	Plate(on and OUT or colour)
	copy.label:SetText(on and (word or ns.L("RemoveEntry")) or copy.name)
	if on then
		copy.label:SetTextColor(1, 0.55, 0.5)
	else
		copy.label:SetTextColor(1, 1, 1)
	end
end

-- Let go where a menu will ask: it stays there, shown over the panel and under the menu.
function DragCopy.Stay()
	if copy then
		copy.follow = false
		copy:SetFrameStrata("HIGH")
		copy:Show()
	end
end

function DragCopy.Hide()
	if copy then
		copy:Hide()
	end
end
