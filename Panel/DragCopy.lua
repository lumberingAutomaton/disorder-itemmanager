-- DragCopy: the copy that follows the pointer while something is dragged: a row of the sorting view's list, a palette
-- chip, a profile. A row's size and look, its icons and name on a plate in the drag's colour, so the pickup shows.
-- Outside the panel it can turn red and read what letting go would do (L("RemoveEntry"), L("DeleteProfile")).
-- One at a time.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/DragCopy.lua"] = true -- see ns.FILES (Core.lua)
local DragCopy = {}
ns.DragCopy = DragCopy
local Look = ns.Look

local OUT = { 0.9, 0.2, 0.15 } -- off the panel: letting go removes it, or deletes it
local REFUSED = { 0.4, 0.4, 0.42 } -- off the panel, but letting go won't do it (a profile in use)

local copy   -- the frame, made the first time; copy.pics, copy.label, copy.out ("out", red: off the panel; "refused", grey) as a row's;
             -- copy.second, the refused word's second line; copy.measure, unseen, to size text by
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
	copy.second = copy:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	copy.second:SetJustifyH("LEFT")
	copy.second:SetWordWrap(false)
	copy.second:SetPoint("TOPLEFT", copy.label, "BOTTOMLEFT", 0, -3)
	copy.second:SetPoint("RIGHT", -8, 0)
	copy.second:Hide()
	copy.measure = copy:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	copy.measure:SetPoint("TOPLEFT")
	copy.measure:SetAlpha(0)
	copy:SetScript("OnUpdate", Follow)
	copy:Hide()
end

-- Show it, following the pointer. spec:
--   icons    textures by place (false: none), or fn(pics) that paints them (the profiles view: class icons)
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
	copy.second:Hide()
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
	copy.name, copy.out, copy.divider = spec.label, nil, spec.divider
	copy.follow = true
	copy:SetFrameStrata("TOOLTIP")
	Follow()
	copy:Show()
end

-- Names on two lines of `width`, whole names only: the first after `prefix` (a format, %s: the names), the rest
-- after; what doesn't fit ends the second as "+N". `Width(text)` measures a line.
function DragCopy.Fit(prefix, names, width, Width)
	local i = 1
	local function Fill(fits)
		local shown = {}
		while names[i] do
			shown[#shown + 1] = names[i]
			if not fits(table.concat(shown, ", "), #names - i) then
				shown[#shown] = nil
				break
			end
			i = i + 1
		end
		return table.concat(shown, ", ")
	end
	local first = prefix:format(Fill(function(text)
		return Width(prefix:format(text)) <= width
	end))
	local second = Fill(function(text, left)
		return Width(left > 0 and text .. " +" .. left or text) <= width
	end)
	if names[i] then
		second = (second ~= "" and second .. " " or "") .. "+" .. (#names - i + 1)
	end
	return first, second
end

-- The plate as a row's (icons and one line) or, refused with names, two lines of text and no icons.
local function Lines(refusedNames, word)
	copy.label:ClearAllPoints()
	copy.label:SetPoint("RIGHT", -8, 0)
	if refusedNames then
		local width = copy:GetWidth() - 16
		local first, second = DragCopy.Fit(word, refusedNames, width, function(text)
			copy.measure:SetText(text)
			return copy.measure:GetStringWidth()
		end)
		copy.label:SetPoint("TOPLEFT", 8, -5)
		copy.label:SetText(first)
		copy.second:SetText(second)
		copy.second:Show()
	else
		copy.label:SetPoint("LEFT", copy.divider and 8 or Look.ROW.TEXT_X, 0)
		copy.second:Hide()
	end
	for k = 1, Look.ROW.ICONS do
		local pic = copy.pics[k]
		if refusedNames then
			pic.wasShown = pic:IsShown()
			pic:Hide()
		elseif pic.wasShown ~= nil then
			pic:SetShown(pic.wasShown)
			pic.wasShown = nil
		end
	end
end

-- Outside the panel (`on`): red, reading `word` (L("RemoveEntry") if none); grey instead when letting go there won't do
-- it (`refused`: the word says why). Refused with `names` (a list), `word` is a format for them (%s), and the copy
-- shows them on two lines in place of its icons. Back over it: as shown.
function DragCopy.Out(on, word, refused, names)
	local state = on and (refused and "refused" or "out") or false
	if not copy or (copy.out or false) == state then
		return
	end
	local wasLines = copy.out == "refused" and copy.second:IsShown()
	copy.out = state
	Plate(state == "out" and OUT or state == "refused" and REFUSED or colour)
	if state == "refused" and names then
		Lines(names, word)
	else
		if wasLines then
			Lines(nil)
		end
		copy.label:SetText(on and (word or ns.L("RemoveEntry")) or copy.name)
	end
	if state == "out" then
		copy.label:SetTextColor(1, 0.55, 0.5)
	elseif state == "refused" then
		copy.label:SetTextColor(0.75, 0.75, 0.75)
		copy.second:SetTextColor(0.75, 0.75, 0.75)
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
