-- Text: every word for one of Sediment's own things, and every button label, in one place.
--
-- Keys name a role, never the current word (SaveInUse, not "Active"), so changing a word is one edit here
-- and nothing else: the buttons and the sentences that mention them follow. (User, 2026-11-25; keys that
-- spelled their word got renamed along with it, which touched other files.) Tests/text_check.lua checks that
-- every key the code uses is here, since a missing one would quietly show the key itself.
--
-- Style: in sentences, nouns are sand (Sediment's colour, the chat prefix's) and button names gold (like a
-- button's own text); no quotation marks. Titles, headings and the buttons themselves use L (plain). WoW text
-- can't be bold, hence colours. This file loads early, after Errors.lua.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Core/Text.lua"] = true -- see ns.FILES (Core.lua)

ns.TEXT = {
	-- Nouns: Sediment's own things.
	AddonName = "Disorder",
	SortingTab = "Sorting",        -- the bag panel's tabs (user, 2026-12-16): Sorting, Options, Saves
	SavesTab = "Saves",
	OrderPanel = "Disorder",       -- the bag panel beside the bag: the same list (user, 2026-12-16: renamed from Sort Order)
	TypesStrip = "Types",          -- the palette over the bag: common kinds of item, each until it has an entry
	CustomRule = "Custom",         -- a rule the player writes as text (Custom.lua), and its chip in Types
	LootGap = "Free Space",        -- where the free slots go, and new loot lands; the old "sink line" (user, 2026-11-25);
	                               -- "Empty Space" until 2026-12-02 (user: free, as in making free space)
	SaveInUse = "Active",          -- the save holding the rules in use
	SaveBefore = "Previous",       -- the newest save that isn't the rules in use: what you'd roll back to
	EntryCreated = "Created",      -- a save made by Reset all settings
	EntrySnapshot = "Snapshot",    -- a save made automatically

	-- Buttons.
	ResetAllButton = "Reset all settings", -- the bag panel's Options: the order and every option (step 5b)
	UndoButton = "Undo",
	RedoButton = "Redo",
	SplitEntry = "Split",
	RemoveEntry = "Remove",
	DiscardSave = "Delete",        -- a save dragged off the bag panel's Saves view
	AddCustom = "Add",             -- the Custom editor's button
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
