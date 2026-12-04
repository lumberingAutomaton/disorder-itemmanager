-- Options: one section (user, 2026-11-27): Timing on top, then Class Bags (user, 2026-12-01). Profession Bags has a
-- section of its own (HoldOut.lua, 2026-12-04).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Options.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Options = {}
ns.Options = Options
local Settings = ns.Settings
local UI = Settings.UI
local N, B, L = ns.Noun, ns.Btn, ns.L -- nouns, button names in sentences, plain words (see Text.lua)
local Flow, Text, HelpText, LabeledBox = UI.Flow, UI.Text, UI.HelpText, UI.LabeledBox
local GAP_HELP, GAP_GROUP = UI.GAP_HELP, UI.GAP_GROUP

-- A heading inside the section: Timing (Class Bags makes its own, to show and hide it).
local function Heading(page, place, gap, text)
	return place(Text(page, "GameFontNormalLarge", text), gap, 4)
end

-- Timing: the two numbers worth tuning. Auto-sort itself is always on, sorts like every sort, and an
-- auto-sort running when the bags open finishes at full speed (user, 2026-11-26: those aren't choices).
local function BuildTiming(page, place)
	Heading(page, place, 0, "Timing")
	LabeledBox(page, place, GAP_GROUP, "Wait after changes",
		"How many seconds the bags must be quiet before they sort. Long enough for a burst of looting to finish "
		.. "and new quest items to register.",
		ns.AutoSort.Delay, function(n) DisorderItemManagerDB.autoSortDelay = math.max(0, math.min(30, n)) end)
	LabeledBox(page, place, GAP_GROUP, "Smoothness",
		"How many milliseconds per frame, on average, sorting may spend moving items while the bags are closed. "
		.. "Lower is smoother but slower.",
		ns.Sort.BudgetMs, function(n) DisorderItemManagerDB.streamBudgetMs = math.max(0.01, math.min(50, n)) end)
end

-- Class Bags (user, 2026-12-01; "special bags" is gone from player text): the quiver, ammo pouch or soul bag, which
-- are filled and never sorted inside (Bags.lua). Shown only with one. Profession bags have their own section, where
-- things are held out of them (HoldOut.lua, 2026-12-04); their fill switch went with them.
local function BuildClassBags(page, after)
	local classHeading = Text(page, "GameFontNormalLarge", "Class Bags")
	classHeading:SetPoint("TOPLEFT", after, "BOTTOMLEFT", 0, -GAP_GROUP * 2)
	local classBags = Text(page, "GameFontHighlight")
	classBags:SetPoint("TOPLEFT", classHeading, "BOTTOMLEFT", 0, -GAP_GROUP)
	classBags:SetPoint("RIGHT", page, "RIGHT", -8, 0)
	classBags:SetJustifyH("LEFT")
	local classHelp = HelpText(page, "Filled automatically. What's inside isn't sorted.")
	classHelp:SetPoint("TOPLEFT", classBags, "BOTTOMLEFT", 0, -GAP_HELP)
	classHelp:SetPoint("RIGHT", page, "RIGHT", -8, 0)
	classHelp:SetJustifyH("LEFT")
	page.refreshers[#page.refreshers + 1] = function()
		local names = {}
		for _, b in ipairs(ns.Bags.SpecialBags()) do
			if b.kind == "class" then
				names[#names + 1] = b.name
			end
		end
		classHeading:SetShown(#names > 0)
		classBags:SetShown(#names > 0)
		classHelp:SetShown(#names > 0)
		classBags:SetText(table.concat(names, ", "))
	end
end

local function BuildOptionsPage(page)
	local place = Flow(page)
	local flow, last = place, nil
	place = function(region, ...)
		last = region
		return flow(region, ...)
	end
	BuildTiming(page, place)
	BuildClassBags(page, last) -- under Timing's last line
end

Settings.AddPage("Options", { build = BuildOptionsPage })
