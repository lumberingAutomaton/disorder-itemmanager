-- Text: every word for one of the addon's own things, and every button label, in one place.
--
-- Keys name a role, never the current word (SaveInUse, not the word it shows), so changing a word is one edit here
-- and nothing else: the buttons and the sentences that mention them follow. Nothing else spells these words, comments
-- included: they name the role, or the key (Tests/text_check.lua checks both, and that every key the code uses is
-- here, since a missing one would quietly show the key itself).
--
-- Style: in sentences, nouns are sand (the addon's colour, the chat prefix's) and button names gold (like a button's
-- own text); no quotation marks. Titles, headings and the buttons themselves use L (plain). WoW text can't be bold,
-- hence colours. This file loads early, after Errors.lua.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Core/Text.lua"] = true -- see ns.FILES (Core.lua)

ns.TEXT = {
	-- Nouns: the addon's own things.
	AddonName = "Disorder",
	SortingTab = "Sorting",        -- the bag panel's tabs: ranking the order, the settings, the saves
	OptionsTab = "Options",
	SavesTab = "Saves",
	OrderPanel = "Disorder",       -- the bag panel beside the bag
	TypesStrip = "Types",          -- the palette over the bag: common kinds of item, each until it has an entry
	CustomRule = "Custom",         -- a rule the player writes as text (Custom.lua), and its chip in the palette
	LootGap = "Free Space",        -- where the free slots go, and new loot lands
	SaveInUse = "Active",          -- the save holding the rules in use
	SaveBefore = "Previous",       -- the newest save that isn't the rules in use: what you'd roll back to
	EntryCreated = "Created",      -- a save made by resetting all settings
	EntrySnapshot = "Snapshot",    -- a save made automatically

	-- Settings.
	GameHighlights = "Game highlights",   -- the heading over the game's own highlights
	HideGameQuest = "Disable default quest item highlight",
	HideGameNew = "Disable default new item highlight",
	NewItemGlow = "Enable %s new item highlight", -- %s: the addon's name

	-- Buttons.
	ResetAllButton = "Reset all settings", -- the bag panel's settings view: the order and every option
	UndoButton = "Undo",
	RedoButton = "Redo",
	SplitEntry = "Split",
	RemoveEntry = "Remove",
	DiscardSave = "Delete",        -- a save dragged off the bag panel's saves view
	AddCustom = "Add",             -- the custom rule editor's button
}

-- L: the word, plain. Noun / Btn: a noun or a button name in a sentence, coloured.
function ns.L(key)
	return ns.TEXT[key] or key
end

function ns.Noun(key)
	return "|cffc8a96e" .. ns.L(key) .. "|r"
end

function ns.Btn(key)
	return "|cffffd100" .. ns.L(key) .. "|r"
end
