-- Options: one switch, Merge partial stacks (user, 2026-12-11). Timing went the same day (merges are a few moves;
-- the wait and the pacing are fixed in AutoSort.lua and Sort.lua), and Class Bags with every idea of touching class
-- or trade bags.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Options.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Options = {}
ns.Options = Options
local Settings = ns.Settings
local UI = Settings.UI

local function BuildOptionsPage(page)
	local place = UI.Flow(page)
	-- Off: nothing in the Item Manager moves an item. On again: merge once the window closes (auto-sort's rules).
	page.merge = UI.CheckRow(page, place, 0, "Merge partial stacks", ns.AutoSort.MergeOn, function(on)
		if on then
			DisorderItemManagerDB.mergeStacks = nil
			ns.AutoSort.Resume()
		else
			DisorderItemManagerDB.mergeStacks = false
		end
	end, "Puts the partial stacks of one item together while your bags are closed. It's the only thing that moves "
		.. "items, and only in your normal bags.")
end

Settings.AddPage("Options", { build = BuildOptionsPage })
