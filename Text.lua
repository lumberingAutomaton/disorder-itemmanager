-- Text: every word for one of Sediment's own things, and every button label, in one place.
--
-- Keys name a role, never the current word (SaveInUse, not "Active"), so changing a word is one edit here
-- and nothing else: the buttons and the sentences that mention them follow. (User, 2026-11-25; keys that
-- spelled their word got renamed along with it, which touched other files.) dev/text_check.lua checks that
-- every key the code uses is here, since a missing one would quietly show the key itself.
--
-- Style: in sentences, nouns are sand (Sediment's colour, the chat prefix's) and button names gold (like a
-- button's own text); no quotation marks. Titles, headings and the buttons themselves use L (plain). WoW text
-- can't be bold, hence colours. This file loads first.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Text.lua"] = true -- see ns.FILES (Core.lua) and the Files section

ns.TEXT = {
	-- Nouns: Sediment's own things.
	AddonName = "Disorder",
	SavedRules = "History",        -- the list of saves, and its section
	KeptSave = "Pinned",           -- a save that stays at the top and is never dropped
	OrderSection = "Ordering",     -- the settings section where rules are arranged (it replaced Weights and Setup)
	OrderList = "Sort Order",      -- Ordering's left box: the list of entries, top to bottom the way the bags sort
	VirtualBag = "Items",          -- Ordering's right box: your bags as the order sorts them, where items are dragged from
	                               -- (user, 2026-12-02: "Your Bags" read as the real bags)
	TypesStrip = "Types",          -- Items' chips of common kinds of item, each until it has an entry
	CustomRule = "Custom",         -- a rule the player writes as text (Custom.lua), and its chip in Types
	LootGap = "Free Space",        -- where the free slots go, and new loot lands; the old "sink line" (user, 2026-11-25);
	                               -- "Empty Space" until 2026-12-02 (user: free, as in making free space)
	SaveInUse = "Active",          -- the save holding the rules in use
	SaveBefore = "Previous",       -- the newest save that isn't the rules in use: what you'd roll back to
	EntryCreated = "Created",      -- a History entry made by Reset
	EntrySnapshot = "Snapshot",    -- a History entry made automatically

	-- Buttons.
	ClearAllButton = "Reset",       -- "Start Fresh" until 2026-12-02 (user: it read oddly in a sentence)
	LoadSaveButton = "Load",
	KeepSaveButton = "Pin",
	UnkeepSaveButton = "Unpin",
	UndoButton = "Undo",
	RedoButton = "Redo",
	SplitEntry = "Split",
	AddCustom = "Add",             -- the Custom editor's button

	-- The items kept out of profession bags (the reagent bag is one): the list on the Profession Bags section (user,
	-- 2026-12-01: "held out" replaces "kept out"; "special bags" is gone from player text).
	KeepOutList = "Held out",
	HoldOutSection = "Profession Bags", -- the section where things are held out (user, 2026-12-04: its own tab)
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
