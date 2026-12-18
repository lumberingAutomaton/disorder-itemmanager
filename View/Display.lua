-- Display: the border settings in force right now (Options > Category borders, Show, Hide the game's quest borders):
-- the player's own, a save's while the Saves view previews it, or the Sorting tab's editing, which shows every group
-- even with borders off. The bag's borders (BagBorders.lua), the game's quest borders (QuestBorders.lua) and the bag
-- panel's rows ask here, so all of them agree.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Display.lua"] = true -- see ns.FILES (Core.lua)
local Display = {}
ns.Display = Display

-- A save's options, shown in place of the player's while the Saves view previews it (step 5b, 2026-12-16): read here,
-- never written, so nothing is left behind. A look that isn't installed: the player's.
local previewOptions

local function Option(key)
	local db = DisorderItemManagerDB
	if not previewOptions then
		return db[key]
	end
	local v = previewOptions[key]
	if key == "categoryBorders" and v ~= nil and not ns.Borders.Look(v) then
		return db[key]
	end
	return v
end

function Display.PreviewOptions(opts)
	previewOptions = opts
	ns.BagBorders.Refresh()
	ns.QuestBorders.Refresh()
end

-- Options > Hide the game's quest borders (user, 2026-12-12; off unless turned on).
function Display.HideGameQuest()
	return Option("hideGameQuestBorders") == true
end

-- Options > Category borders: the chosen look's id (Borders/Looks.lua), or nil (off). A look that isn't installed
-- any more is off.
function Display.BorderStyle()
	local v = Option("categoryBorders")
	return ns.Borders.Look(v) and v or nil
end

function Display.ShowBorders()
	return Display.BorderStyle() ~= nil
end

-- Options > Category borders, Show: "always" (every group, the one pointed at brighter) or "hover" (only the group
-- pointed at). user, 2026-12-13. Saved as categoryBordersShow = "hover", nil for always.
function Display.BorderShow()
	return Option("categoryBordersShow") == "hover" and "hover" or "always"
end

-- While the bag panel shows Sorting (BagPanel.lua), the borders show though they're off (user, 2026-12-15, the bag
-- customizer's step 2): with borders off, every group in a quiet white Glow (Neutral; user, 2026-12-16: Glass, before,
-- looked like a setting). A chosen look is drawn as set, Show included (user, 2026-12-16: "whatever my options are,
-- everything follows those rules"). Leaving Sorting, or closing it, puts the settings back.
local editing = false

function Display.SetEditing(on)
	editing = on and true or false
	ns.BagBorders.Refresh()
end

function Display.Editing()
	return editing
end

-- Sorting with no look chosen (user, 2026-12-16): every group in a white Glow, not a look the player didn't pick
-- (Glass, before, made it look like a setting). Sorting shows every group whatever the look; with none, white.
function Display.Neutral()
	return editing and Display.BorderStyle() == nil
end

-- The look in force now: the settings, or editing's.
function Display.ActiveStyle()
	local style = Display.BorderStyle()
	if editing and not style then
		style = ns.Borders.Look("glow") and "glow" or (ns.Borders.Looks()[1] or {}).id
	end
	return style
end

-- Sorting follows the player's Show too (user, 2026-12-16): On hover shows only the group pointed at. With no look
-- chosen, Show has nothing to say (it's greyed out in Options), so the quiet white shows every group.
function Display.ActiveShow()
	return Display.Neutral() and "always" or Display.BorderShow()
end
