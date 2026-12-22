-- Options: the settings view's switches. Merging partial stacks (the wait and the pacing are fixed in AutoSort.lua
-- and Sort.lua: merges are a few moves; class and trade bags are never touched); the category borders' looks and
-- effects, and hiding the game's quest borders (BagView.lua), off unless turned on; resetting all settings. Help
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
	-- The looks and the effects (Borders/Looks.lua: each list pluggable), each a grid: a row per look or effect, a box
	-- per column: the resting bag on the left, the group pointed at on the right. Looks: at rest (categoryBorders) and
	-- for the group pointed at (hoverLook), radio buttons, one per column, none first (saved nil). Effects: now and
	-- then on one group of the resting bag (idleEffects; nil: none) and on the group pointed at (hoverEffects; nil:
	-- brighten), checkboxes, any number of each.
	local COL = { 132, 190 } -- each column's boxes, from the row's left
	local RADIO = 16 -- a radio button's size, centred where a checkbox would be
	local function Grid(heading, titles, rows, radio)
		local head = CreateFrame("Frame", nil, page)
		head:SetSize(1, 16)
		place(head, 12, 2)
		local text = Pages.Text(page, "GameFontNormal", heading)
		text:SetPoint("LEFT", head, "LEFT", 2, 0)
		for k, title in ipairs(titles) do
			local t = Pages.Text(page, "GameFontHighlightSmall", title)
			t:SetPoint("CENTER", head, "LEFT", COL[k] + 12, 0)
		end
		local boxes = { {}, {} }
		for _, r in ipairs(rows) do
			local row = CreateFrame("Frame", nil, page)
			row:SetSize(1, 24)
			place(row, 2, 2)
			local name = Pages.Text(page, "GameFontNormal", r.name)
			name:SetPoint("LEFT", row, "LEFT", 4, 0)
			for k = 1, 2 do
				if r.get[k] then
					local check
					if radio then
						check = CreateFrame("CheckButton", nil, page, "UIRadioButtonTemplate")
						check:SetSize(RADIO, RADIO)
						check:SetPoint("LEFT", row, "LEFT", COL[k] + (24 - RADIO) / 2, 0)
					else
						check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
						check:SetSize(24, 24)
						check:SetPoint("LEFT", row, "LEFT", COL[k], 0)
					end
					check:SetScript("OnClick", function(self)
						r.set[k](radio or self:GetChecked() and true or false) -- a radio clicked again stays on
						ns.BagBorders.Refresh()
						RefreshAll() -- a radio's column: the others go off
					end)
					page.refreshers[#page.refreshers + 1] = function()
						check:SetChecked(r.get[k]())
					end
					boxes[k][r.name] = check
				end
			end
		end
		return boxes[1], boxes[2]
	end
	local looks = { { name = ns.L("LookNone"), get = {
		function() return ns.Display.BorderStyle() == nil end,
		function() return ns.Display.HoverLook() == nil end,
	}, set = {
		function() Set("categoryBorders", nil) end,
		function() Set("hoverLook", nil) end,
	} } }
	for _, look in ipairs(ns.Borders.Looks()) do
		local id = look.id
		looks[#looks + 1] = { name = look.name or id, get = {
			function() return ns.Display.BorderStyle() == id end,
			function() return ns.Display.HoverLook() == id end,
		}, set = {
			function(on) Set("categoryBorders", on and id or nil) end,
			function(on) Set("hoverLook", on and id or nil) end,
		} }
	end
	page.lookAlways, page.lookHover = Grid(ns.L("LooksHeading"), { ns.L("AlwaysColumn"), ns.L("HoverColumn") }, looks,
		true)
	-- An effect's box: the ticked set saved again, a fresh table (profiles hold the old one). Hovers back to brighten
	-- alone: nil, the default; idles none: nil.
	local function Tick(key, idle, id, on)
		local set, count = {}, 0
		for _, e in ipairs(idle and ns.Display.IdleEffects() or ns.Display.HoverEffects()) do
			if e.id ~= id then
				set[e.id], count = true, count + 1
			end
		end
		if on then
			set[id], count = true, count + 1
		end
		if idle and count == 0 or not idle and count == 1 and set.brighten then
			set = nil
		end
		Set(key, set)
	end
	local effects, seen = {}, {}
	local function AddEffect(e)
		if seen[e.id] then
			return
		end
		seen[e.id] = true
		local id = e.id
		local row = { name = e.name or id, order = e.order or 100, get = {}, set = {} }
		if ns.Borders.Hover(id) then
			row.get[2] = function() return ns.Display.EffectOn(id) end
			row.set[2] = function(on) Tick("hoverEffects", false, id, on) end
		end
		if ns.Borders.Idle(id) then
			row.get[1] = function() return ns.Display.EffectOn(id, true) end
			row.set[1] = function(on) Tick("idleEffects", true, id, on) end
		end
		effects[#effects + 1] = row
	end
	for _, e in ipairs(ns.Borders.Hovers()) do
		AddEffect(e)
	end
	for _, e in ipairs(ns.Borders.Idles()) do
		AddEffect(e)
	end
	table.sort(effects, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.name < b.name
	end)
	page.effectIdle, page.effectHover = Grid(ns.L("EffectsHeading"), { ns.L("IdleColumn"), ns.L("HoverColumn") },
		effects)
	-- The game's own highlights, each on unless switched off (saved false). The addon's new-item glow sits under the
	-- game's, which it replaces: greyed out while the game's shows.
	place(Pages.Text(page, "GameFontNormal", ns.L("GameHighlights")), 12, 4)
	page.hideGameQuest = Pages.CheckRow(page, place, 2, ns.L("HideGameQuest"), ns.Display.HideGameQuest, function(on)
		Set("hideGameQuestBorders", OnByDefault(on))
		ns.QuestBorders.Refresh()
	end)
	page.hideGameNew = Pages.CheckRow(page, place, 2, ns.L("HideGameNew"), ns.Display.HideGameNew, function(on)
		Set("hideGameNewItems", OnByDefault(on))
		ns.NewItems.Refresh()
		RefreshAll()
	end)
	local glowLabel = ns.L("NewItemGlow"):format(ns.L("AddonName"))
	local glowCheck, glowText = Pages.CheckRow(page, place, 2, glowLabel, ns.Display.NewItemGlowChosen, function(on)
		Set("newItemGlow", OnByDefault(on))
		ns.NewItems.Refresh()
	end, nil, 24)
	page.newItemGlow = glowCheck
	page.refreshers[#page.refreshers + 1] = function()
		local on = ns.Display.HideGameNew()
		glowCheck:SetEnabled(on)
		glowText:SetTextColor(on and 1 or 0.5, on and 0.82 or 0.5, on and 0 or 0.5)
	end
end

Options.Build = BuildOptionsPage
