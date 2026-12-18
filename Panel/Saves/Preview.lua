-- Preview (ns.SavePreview): pointing at a save in the Saves view shows the bag as it would make it, its order and its
-- options (step 5b, user 2026-12-16: "full preview"), with a label over the bag (user, 2026-12-16: no outline round the
-- bag, the items moving and the label are enough). Nothing is saved: the order stands in for the layout only
-- (Rules.TryOrder), the options are read in place of the player's (Display.PreviewOptions). The Saves view doesn't edit
-- the bag, so its look is the save's own, borders off included.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Saves/Preview.lua"] = true -- see ns.FILES (Core.lua)
local SavePreview = {}
ns.SavePreview = SavePreview
local Look = ns.Look

local previewing -- the save the bag is laid out by, nil: the real order
local banner     -- the label over the bag

local function ShowBanner(label)
	local bag = Look.Bag()
	if not bag then
		return
	end
	if not banner then
		banner = CreateFrame("Frame", nil, UIParent)
		banner:SetFrameStrata("HIGH")
		banner:EnableMouse(false)
		banner.plate = CreateFrame("Frame", nil, banner, "BackdropTemplate")
		banner.plate:SetBackdrop(Look.FLAT_BACKDROP)
		banner.plate:SetBackdropColor(0.24, 0.08, 0.04, 0.95)
		banner.plate:SetBackdropBorderColor(1, 0.85, 0.4, 0.9)
		banner.label = banner.plate:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		banner.label:SetPoint("CENTER")
		banner.label:SetTextColor(1, 0.9, 0.55)
	end
	if not label then
		banner:Hide()
		return
	end
	banner:SetScale(bag:GetEffectiveScale() / UIParent:GetEffectiveScale())
	banner:ClearAllPoints()
	banner:SetPoint("TOPLEFT", bag, "TOPLEFT", -2, 2)
	banner:SetPoint("BOTTOMRIGHT", bag, "BOTTOMRIGHT", 2, -2)
	banner.label:SetText(label)
	banner.plate:ClearAllPoints()
	banner.plate:SetPoint("BOTTOM", bag, "TOP", 0, 2)
	banner.plate:SetSize(banner.label:GetStringWidth() + 24, 22)
	banner:Show()
end

-- Show the bag as save `entry` would make it, `label` over it; nil: as it is.
function SavePreview.Show(entry, label)
	if previewing == entry then
		return
	end
	previewing = entry
	ns.Display.PreviewOptions(entry and (entry.options or {}) or nil)
	if entry then
		ns.Rules.TryOrder(entry.order or {}, ns.BagView.LayOutNow)
	else
		ns.BagView.LayOutNow()
	end
	ShowBanner(entry and label)
end

-- The save being previewed, or nil.
function SavePreview.Current()
	return previewing
end

-- The save shown is being loaded: no preview any more, the label gone; the order's change lays the bag out.
function SavePreview.Forget()
	previewing = nil
	ShowBanner(nil)
end
