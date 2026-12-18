-- Options: one switch, Merge partial stacks (user, 2026-12-11). Timing went the same day (merges are a few moves;
-- the wait and the pacing are fixed in AutoSort.lua and Sort.lua), and Class Bags with every idea of touching class
-- or trade bags. Category borders (Off, Glow, Glass) and Hide the game's quest borders came 2026-12-12
-- (BagView.lua), off unless turned on. Since step 6b (2026-12-16) built only into the bag panel's Options view, its
-- help cut to a line where one's needed (user, 2026-12-15: "not sure we need all that prose").

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Options.lua"] = true -- see ns.FILES (Core.lua)
local Options = {}
ns.Options = Options
local Pages = ns.Pages

-- Every page built (the bag panel's Options view). A switch redraws them all.
local built = {}

-- Redraw one page's switches.
function Options.RefreshPage(page)
	for _, f in ipairs(page.refreshers or {}) do
		f()
	end
end

local function RefreshAll()
	for _, page in ipairs(built) do
		Options.RefreshPage(page)
	end
end

-- A save's options put in place (Load, Reset all settings: Rules.ApplyOptions): the bag and every page show them.
ns.Saves.OptionsApplied = function()
	ns.BagBorders.Refresh()
	ns.QuestBorders.Refresh()
	if ns.AutoSort.MergeOn() then
		ns.AutoSort.Resume()
	end
	RefreshAll()
end

local function BuildOptionsPage(page)
	page.refreshers = page.refreshers or {}
	built[#built + 1] = page
	local place = Pages.Flow(page)
	-- Off: nothing in the Item Manager moves an item. On again: merge by auto-sort's rules.
	page.merge = Pages.CheckRow(page, place, 0, "Merge partial stacks", ns.AutoSort.MergeOn, function(on)
		if on then
			DisorderItemManagerDB.mergeStacks = nil
			ns.AutoSort.Resume()
		else
			DisorderItemManagerDB.mergeStacks = false
		end
	end, "Puts partial stacks together while your bags are closed.")
	-- Category borders: Off, then every look (Borders/Looks.lua: pluggable, user 2026-12-15), as radio buttons.
	place(Pages.Text(page, "GameFontNormal", "Category borders"), 12, 4)
	local choices = { { nil, "Off" } }
	for _, look in ipairs(ns.Borders.Looks()) do
		choices[#choices + 1] = { look.id, look.name or look.id }
	end
	page.borderChoice = {}
	for _, choice in ipairs(choices) do
		local value = choice[1]
		page.borderChoice[choice[2]] = Pages.CheckRow(page, place, 2, choice[2], function()
			return ns.Display.BorderStyle() == value
		end, function()
			DisorderItemManagerDB.categoryBorders = value
			ns.BagBorders.Refresh()
			RefreshAll() -- the others go off; this one stays on if clicked again
		end)
	end
	-- When they show: Always or On hover (user, 2026-12-13), greyed out while borders are Off.
	place(Pages.Text(page, "GameFontNormal", "Show"), 8, 4)
	page.borderShow = {}
	for _, choice in ipairs({ { nil, "Always" }, { "hover", "On hover" } }) do
		local value = choice[1]
		local check, label = Pages.CheckRow(page, place, 2, choice[2], function()
			return ns.Display.BorderShow() == (value or "always")
		end, function()
			DisorderItemManagerDB.categoryBordersShow = value
			ns.BagBorders.Refresh()
			RefreshAll()
		end)
		page.borderShow[choice[2]] = check
		page.refreshers[#page.refreshers + 1] = function()
			local on = ns.Display.ShowBorders()
			check:SetEnabled(on)
			label:SetTextColor(on and 1 or 0.5, on and 0.82 or 0.5, on and 0 or 0.5)
		end
	end
	page.hideGameQuest = Pages.CheckRow(page, place, 12, "Hide the game's quest borders", ns.Display.HideGameQuest,
		function(on)
			DisorderItemManagerDB.hideGameQuestBorders = on or nil
			ns.QuestBorders.Refresh()
		end, "The ! on items that start a quest stays.")
	-- Reset all settings at the bottom (step 5b, 2026-12-16), no question (user: a Snapshot is taken first, as for
	-- Load; Saves brings it back).
	page.reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	page.reset:SetSize(150, 22)
	page.reset:SetPoint("BOTTOMLEFT", 2, 4)
	page.reset:SetText(ns.L("ResetAllButton"))
	-- The setup saved first, then just Free Space and every default (Saves.ClearAll), a Created save of that, and
	-- Blizzard's Combined Backpack on if it's off.
	page.reset:SetScript("OnClick", function()
		if InCombatLockdown() then
			return
		end
		ns.Saves.ClearAll()
		ns.Saves.Created()
		ns.BagView.EnsureCombined()
	end)
end

Options.Build = BuildOptionsPage
