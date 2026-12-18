-- Display: the border settings in force right now (the settings' category borders, where they
-- show, hiding the game's quest borders): the player's own, a save's while the saves view previews it, or the sorting
-- view's editing, which shows every group
-- even with borders off. The bag's borders (BagBorders.lua), the game's quest borders (QuestBorders.lua) and the bag
-- panel's rows ask here, so all of them agree.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Display.lua"] = true -- see ns.FILES (Core.lua)
local Display = {}
ns.Display = Display

-- A save's options, shown in place of the player's while the saves view previews it: read here,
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

-- The settings' hiding of the game's quest borders (off unless turned on).
function Display.HideGameQuest()
	return Option("hideGameQuestBorders") == true
end

-- The settings' category borders: the chosen look's id (Borders/Looks.lua), or nil (off). A look that isn't installed
-- any more is off.
function Display.BorderStyle()
	local v = Option("categoryBorders")
	return ns.Borders.Look(v) and v or nil
end

function Display.ShowBorders()
	return Display.BorderStyle() ~= nil
end

-- The settings' category borders, where they show: "always" (every group, the one pointed at brighter) or "hover"
-- (only the group pointed at). Saved as categoryBordersShow = "hover", nil for always.
function Display.BorderShow()
	return Option("categoryBordersShow") == "hover" and "hover" or "always"
end

-- While the bag panel shows the sorting view (BagPanel.lua), the borders show though they're off: with borders off,
-- every group in a quiet white glow (Neutral; any other look would read as a setting). A chosen look is drawn as set,
-- where it shows included: whatever the settings are, everything follows them. Leaving the sorting view, or closing
-- the panel, puts the settings back.
local editing = false

function Display.SetEditing(on)
	editing = on and true or false
	ns.BagBorders.Refresh()
end

function Display.Editing()
	return editing
end

-- The sorting view with no look chosen: every group in a white glow, not a look the player didn't pick (that would
-- read as a setting). The sorting view shows every group whatever the look; with none, white.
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

-- The sorting view follows where the player shows borders too: on hover, only the group pointed at. With no look
-- chosen, that setting has nothing to say (it's greyed out in the settings), so the quiet white shows every group.
function Display.ActiveShow()
	return Display.Neutral() and "always" or Display.BorderShow()
end
