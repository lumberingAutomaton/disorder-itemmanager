-- Options: the settings view's switches. Merging partial stacks (the wait and the pacing are fixed in AutoSort.lua
-- and Sort.lua: merges are a few moves; class and trade bags are never touched); the category borders' look and where
-- they show, and hiding the game's quest borders (BagView.lua), off unless turned on; resetting all settings. Help
-- is a line where one's needed, no more.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Options.lua"] = true -- see ns.FILES (Core.lua)
local Options = {}
ns.Options = Options
local Pages = ns.Pages

-- Every page built (the bag panel's settings view). A switch redraws them all.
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

-- A profile's options put in place (loading one, a new one: Profiles.ApplyOptions): the bag and every page show them.
ns.Profiles.OptionsApplied = function()
	ns.BagBorders.Refresh()
	ns.QuestBorders.Refresh()
	ns.NewItems.Refresh()
	if ns.AutoSort.MergeOn() then
		ns.AutoSort.Resume()
	end
	RefreshAll()
end

-- A setting switched: in use at once, and kept in the character's profile (Profiles.Store).
local function Set(key, value)
	DisorderItemManagerDB[key] = value
	ns.Profiles.Store()
end

-- A setting on unless switched off: saved false when off, cleared (the default) when on.
local function OnByDefault(on)
	if on then
		return nil
	end
	return false
end

local function BuildOptionsPage(page)
	page.refreshers = page.refreshers or {}
	built[#built + 1] = page
	local place = Pages.Flow(page)
	-- Off: nothing in the Item Manager moves an item. On again: merge by auto-sort's rules.
	page.merge = Pages.CheckRow(page, place, 0, "Merge partial stacks", ns.AutoSort.MergeOn, function(on)
		if on then
			Set("mergeStacks", nil)
			ns.AutoSort.Resume()
		else
			Set("mergeStacks", false)
		end
	end, "Puts partial stacks together while your bags are closed.")
	-- Category borders: off, then every look (Borders/Looks.lua: pluggable), as radio buttons.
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
			Set("categoryBorders", value)
			ns.BagBorders.Refresh()
			RefreshAll() -- the others go off; this one stays on if clicked again
		end)
	end
	-- When they show: always or on hover, greyed out while borders are off.
	place(Pages.Text(page, "GameFontNormal", "Show"), 8, 4)
	page.borderShow = {}
	for _, choice in ipairs({ { nil, "Always" }, { "hover", "On hover" } }) do
		local value = choice[1]
		local check, label = Pages.CheckRow(page, place, 2, choice[2], function()
			return ns.Display.BorderShow() == (value or "always")
		end, function()
			Set("categoryBordersShow", value)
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
	-- The game's own highlights, each on unless switched off (saved false). The addon's new-item glow sits under the
	-- game's, which it replaces: greyed out while the game's shows.
	place(Pages.Text(page, "GameFontNormal", ns.L("GameHighlights")), 12, 4)
	page.hideGameQuest = Pages.CheckRow(page, place, 2, ns.L("HideGameQuest"), ns.Display.HideGameQuest, function(on)
		Set("hideGameQuestBorders", OnByDefault(on))
		ns.QuestBorders.Refresh()
	end, "The ! on items that start a quest stays.")
	page.hideGameNew = Pages.CheckRow(page, place, 2, ns.L("HideGameNew"), ns.Display.HideGameNew, function(on)
		Set("hideGameNewItems", OnByDefault(on))
		ns.NewItems.Refresh()
		RefreshAll()
	end)
	local glowLabel = ns.L("NewItemGlow"):format(ns.L("AddonName"))
	local glowCheck, glowText = Pages.CheckRow(page, place, 2, glowLabel, ns.Display.NewItemGlowChosen, function(on)
		Set("newItemGlow", OnByDefault(on))
		ns.NewItems.Refresh()
	end, "Until you point at it.", 24)
	page.newItemGlow = glowCheck
	page.refreshers[#page.refreshers + 1] = function()
		local on = ns.Display.HideGameNew()
		glowCheck:SetEnabled(on)
		glowText:SetTextColor(on and 1 or 0.5, on and 0.82 or 0.5, on and 0 or 0.5)
	end
end

Options.Build = BuildOptionsPage
