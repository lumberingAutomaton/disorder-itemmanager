-- Pages: laying a page out top to bottom (the settings view, an outside tool's view): text, help text, a checkbox with
-- its help, the same spacing everywhere.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["UI/Pages.lua"] = true -- see ns.FILES (Core.lua)
local Pages = {}
ns.Pages = Pages

-- Spacing, the same on every page: help text sits GAP_HELP under its label, groups are GAP_GROUP
-- apart.
Pages.GAP_HELP, Pages.GAP_GROUP = 6, 18

-- Lays a page out top to bottom: each region goes under the one before (gap), from the page's left edge
-- (x); wrap = text stretches to the page's right edge and wraps there.
local function Flow(page)
	local last, lastX
	return function(region, gap, x, wrap)
		x = x or 4
		region:ClearAllPoints()
		if last then
			region:SetPoint("TOPLEFT", last, "BOTTOMLEFT", x - lastX, -(gap or 0))
		else
			region:SetPoint("TOPLEFT", page, "TOPLEFT", x, 0)
		end
		if wrap then
			region:SetPoint("RIGHT", page, "RIGHT", -8, 0)
		end
		last, lastX = region, x
		return region
	end
end

local function Text(page, template, text)
	local fs = page:CreateFontString(nil, "OVERLAY", template)
	fs:SetJustifyH("LEFT")
	if text then
		fs:SetText(text)
	end
	return fs
end

local function HelpText(page, text)
	return Text(page, "GameFontDisableSmall", text)
end

-- A checkbox with its label, and help text under it if given; indent (optional) sets it in under the one above.
local function CheckRow(page, place, gap, label, get, set, help, indent)
	indent = indent or 0
	local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	check:SetSize(24, 24)
	place(check, gap, indent)
	check:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
	end)
	local text = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text:SetText(label)
	check.label = text
	if help then
		place(HelpText(page, help), 0, 28 + indent, true)
	end
	page.refreshers[#page.refreshers + 1] = function()
		check:SetChecked(get())
	end
	return check, text
end

Pages.Flow, Pages.Text, Pages.HelpText, Pages.CheckRow = Flow, Text, HelpText, CheckRow
