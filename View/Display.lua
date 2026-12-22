-- Display: the border settings in force right now (the settings' category borders, where they
-- show, hiding the game's quest borders): the player's own, a profile's while the profiles view previews it, or the sorting
-- view's editing, which shows every group
-- even with borders off. The bag's borders (BagBorders.lua), the game's quest borders (QuestBorders.lua) and the bag
-- panel's rows ask here, so all of them agree.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Display.lua"] = true -- see ns.FILES (Core.lua)
local Display = {}
ns.Display = Display

-- A profile's options, shown in place of the player's while the profiles view previews it: read here,
-- never written, so nothing is left behind. A look that isn't installed: the player's.
local previewOptions

local function Option(key)
	local db = DisorderItemManagerDB
	if not previewOptions then
		return db[key]
	end
	local v = previewOptions[key]
	if (key == "categoryBorders" or key == "hoverLook") and v ~= nil and not ns.Borders.Look(v) then
		return db[key]
	end
	return v
end

function Display.PreviewOptions(opts)
	previewOptions = opts
	ns.BagBorders.Refresh()
	ns.QuestBorders.Refresh()
	ns.NewItems.Refresh()
end

-- The game's highlights, each on unless switched off (saved false; nil is the default). Hiding the game's quest
-- borders: the sorted bag keeps quest items together, so the border isn't needed.
function Display.HideGameQuest()
	return Option("hideGameQuestBorders") ~= false
end

-- Hiding the game's new-item glow (it goes when the bag closes, seen or not).
function Display.HideGameNew()
	return Option("hideGameNewItems") ~= false
end

-- The addon's new-item glow in its place, until pointed at (NewItems.lua): only while the game's is hidden. Chosen:
-- the setting itself, kept while the game's shows.
function Display.NewItemGlowChosen()
	return Option("newItemGlow") ~= false
end

function Display.NewItemGlow()
	return Display.HideGameNew() and Display.NewItemGlowChosen()
end

-- The settings' category borders: the chosen look's id (Borders/Looks.lua), or nil (off). A look that isn't installed
-- any more is off.
function Display.BorderStyle()
	local v = Option("categoryBorders")
	return ns.Borders.Look(v) and v or nil
end

-- The look the group pointed at is drawn in (saved as hoverLook), or nil: the one at rest, lit. A look that isn't
-- installed any more is none.
function Display.HoverLook()
	local v = Option("hoverLook")
	return ns.Borders.Look(v) and v or nil
end

-- The effects ticked (Borders/Looks.lua's hovers and idles), as a list of the installed ones, in the lists' order.
-- Saved as a set of ids, a fresh table each change (profiles hold the same table: never changed in place).
local function Ticked(saved, Get, List)
	local out = {}
	if type(saved) == "table" then
		for _, e in ipairs(List()) do
			if saved[e.id] and Get(e.id) then
				out[#out + 1] = e
			end
		end
	end
	return out
end

local BRIGHTEN_ONLY = { brighten = true }

-- What the group pointed at does: brighten unless others are ticked (saved as hoverEffects; nil: brighten).
function Display.HoverEffects()
	local v = Option("hoverEffects")
	return Ticked(v == nil and BRIGHTEN_ONLY or v, ns.Borders.Hover, ns.Borders.Hovers)
end

-- What the resting bag does now and then: none unless ticked (saved as idleEffects).
function Display.IdleEffects()
	return Ticked(Option("idleEffects"), ns.Borders.Idle, ns.Borders.Idles)
end

-- Whether effect id is ticked, as a hover or (idle true) an idle.
function Display.EffectOn(id, idle)
	for _, e in ipairs(idle and Display.IdleEffects() or Display.HoverEffects()) do
		if e.id == id then
			return true
		end
	end
	return false
end

-- Borders show at all: a look at rest, or one for the group pointed at.
function Display.ShowBorders()
	return Display.BorderStyle() ~= nil or Display.HoverLook() ~= nil
end

-- Where they show: "always" (every group, a look at rest) or "hover" (no look at rest: only the group pointed at, in
-- its hover look).
function Display.BorderShow()
	return (Display.BorderStyle() == nil and Display.HoverLook() ~= nil) and "hover" or "always"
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
	return editing and not Display.ShowBorders()
end

-- The look in force now: the settings' at rest, the hover look with none at rest, or editing's.
function Display.ActiveStyle()
	local style = Display.BorderStyle() or Display.HoverLook()
	if editing and not style then
		style = ns.Borders.Look("glow") and "glow" or (ns.Borders.Looks()[1] or {}).id
	end
	return style
end

-- The sorting view follows where the player shows borders too: on hover, only the group pointed at. With no look
-- at all, the quiet white shows every group.
function Display.ActiveShow()
	return Display.Neutral() and "always" or Display.BorderShow()
end

-- The look the group pointed at is drawn in: the hover look, or the one in force.
function Display.LitStyle()
	return Display.HoverLook() or Display.ActiveStyle()
end

-- The group pointed at is drawn lit (brighter) when a ticked hover effect says so (brighten's).
function Display.LitBrighter()
	for _, e in ipairs(Display.HoverEffects()) do
		if e.bright then
			return true
		end
	end
	return false
end
