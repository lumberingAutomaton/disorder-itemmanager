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
	SortingTab = "Sorting",        -- the bag panel's tabs: ranking the order, the settings, the profiles
	OptionsTab = "Options",
	ProfilesTab = "Profiles",
	OrderPanel = "Disorder",       -- the bag panel beside the bag
	TypesStrip = "Types",          -- the palette over the bag: common kinds of item, each until it has an entry
	CustomRule = "Custom",         -- a rule the player writes as text (Custom.lua), and its chip in the palette
	LootGap = "Free Space",        -- where the free slots go, and new loot lands
	CopyOfName = "Copy of %s",     -- a copied profile's name; %s: the profile copied

	-- Settings.
	GameHighlights = "Game highlights",   -- the heading over the game's own highlights
	HideGameQuest = "Disable default quest item highlight",
	HideGameNew = "Disable default new item highlight",
	LooksHeading = "Looks",        -- the settings' category borders: how groups are drawn,
	EffectsHeading = "Effects",    -- and what moves them;
	AlwaysColumn = "Always",       -- a look's column: every group, at rest
	LookNone = "None",             -- the looks' first row: no look in that column
	HoverColumn = "Hover",         -- a column: the group pointed at
	IdleColumn = "Idle",           -- an effect's column: now and then, one group of the resting bag
	NewItemGlow = "Enable %s new item highlight", -- %s: the addon's name

	-- Buttons.
	UndoButton = "Undo",
	RedoButton = "Redo",
	SplitEntry = "Split",
	RemoveEntry = "Remove",
	DeleteProfile = "Delete",      -- a profile dragged off the bag panel's profiles view
	InUseBy = "In use by: %s",     -- a profile dragged off that characters use (%s: their names): not deleted
	CopyProfile = "Copy",          -- the profiles view: the setup in use as a profile of its own
	NewProfile = "New",            -- the profiles view: a blank profile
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
