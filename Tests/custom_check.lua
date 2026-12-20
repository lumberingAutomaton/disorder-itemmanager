-- The custom rules (Custom.lua) and where they rank (Rules.lua): the key form, the entry's name, cleaning tooltip text,
-- matching (starts with, contains, ends with; name, tooltip or either; case-insensitive plain text), items and spell
-- text that arrive late, and the rank: just under single items, the higher custom rule first.
-- Run: lua Tests/custom_check.lua (from the addon folder).
Enum = { ItemQuality = { Poor = 0 } }
DisorderItemManagerDB = {}

-- The game: tooltips by item ID. An item absent from TIPS isn't loaded yet; a spell in SPELL_PENDING hasn't sent its
-- text, so its item's "Use:" line is missing.
local TIPS = {
	[6887] = { "Spotted Yellowtail", "Use: Restores 1,673 health over 30 sec.  Must remain seated while eating. If you "
		.. "spend at least 10 sec eating, you will become well fed and gain 22 Spell Damage for 15 min. (1 |4Sec:Sec; "
		.. "Cooldown)", "Requires Level 35", "" },
	[4791] = { "Enchanted Water", "|cffffffffUse:|r Restores 1,679 mana over 27 sec.  Must remain seated while drinking.",
		"Requires Level 25" },
	[4338] = { "Mageweave Cloth", "Crafting Reagent" },
	[4234] = { "Heavy Leather", "Crafting Reagent" },
	[2319] = { "Medium Leather", "Crafting Reagent" },
	[8170] = { "Rugged Leather", "Crafting Reagent" },
	[9260] = { "Volatile Rum", "Use: A strong alcoholic beverage.", { "Requires Level 25", "5 |4Sec:Secs;" } },
	[1000] = { "50% Off (Special) [x]", "a.b-c" },
}
local SPELLS = { [9260] = 11009 }
local SPELL_PENDING = {}
local requestedItems, requestedSpells, tooltipReads = {}, {}, 0
C_TooltipInfo = { GetItemByID = function(id)
	tooltipReads = tooltipReads + 1
	local t = TIPS[id]
	if not t then
		return { lines = {} }
	end
	local lines = {}
	for i, l in ipairs(t) do
		local left, right = l, nil
		if type(l) == "table" then
			left, right = l[1], l[2]
		end
		if not (i == 2 and SPELLS[id] and SPELL_PENDING[SPELLS[id]]) then
			lines[#lines + 1] = { leftText = left, rightText = right }
		end
	end
	return { lines = lines }
end }
C_Item = {
	RequestLoadItemDataByID = function(id) requestedItems[#requestedItems + 1] = id end,
	GetItemSpell = function(id) if SPELLS[id] then return "Spell", SPELLS[id] end end,
}
C_Spell = {
	IsSpellDataCached = function(id) return not SPELL_PENDING[id] end,
	RequestLoadSpellData = function(id) requestedSpells[#requestedSpells + 1] = id end,
}
local timers = {}
C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
local function RunTimers()
	while #timers > 0 do
		table.remove(timers, 1)()
	end
end

local ns = {}
assert(loadfile("Core/Errors.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Custom.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Rules.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Place.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Undo.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Profiles.lua"))("Disorder_ItemManager", ns)
local C, R = ns.Custom, ns.Rules
local S, U, P = ns.Profiles, ns.Undo, ns.Place
R.Init()
local arrived = 0
C.OnArrived = function() arrived = arrived + 1 end

local function Spec(where, s, c, e)
	return C.Key({ name = where:find("n") ~= nil, tooltip = where:find("t") ~= nil, starts = s, contains = c, ends = e })
end

-- Keys: the boxes and ticks in a fixed form, and back; ":" and "%" survive.
assert(Spec("t", "", "well fed", "") == "t::well fed:", Spec("t", "", "well fed", ""))
assert(Spec("nt", "Heavy", nil, "Leather") == "nt:Heavy::Leather")
local odd = Spec("n", "a:b", "100%", "%3A")
local back = C.Parse(odd)
assert(back.name and not back.tooltip and back.starts == "a:b" and back.contains == "100%" and back.ends == "%3A",
	"escaping: " .. odd)
assert(C.Parse("x:a::") == nil and C.Parse(":a::") == nil and C.Parse("n:::") == nil, "a bad or empty key parses")
print("keys OK")

-- The entry's name, from the boxes.
assert(C.Label(Spec("n", "Heavy", "", "Leather")) == "Heavy…Leather")
assert(C.Label(Spec("n", "", "", "Potion")) == "…Potion")
assert(C.Label(Spec("t", "", "well fed", "")) == "…well fed…")
assert(C.Label(Spec("n", "Heavy", "", "")) == "Heavy…")
assert(C.Label(Spec("n", "a", "b", "c")) == "a…b…c")
print("labels OK")

-- Cleaning: codes gone, the grammar code as the word the game shows, lowered, trimmed.
assert(C.CleanLine("|cffffffffUse:|r Restores") == "use: restores")
assert(C.CleanLine("(1 |4Sec:Secs; Cooldown)") == "(1 sec cooldown)", C.CleanLine("(1 |4Sec:Secs; Cooldown)"))
assert(C.CleanLine("5 |4Sec:Secs; and 1 |4Min:Mins;") == "5 secs and 1 min")
assert(C.CleanLine("Sell: 2|A:coin-silver:14:14:2:0|a 50|T132859:0|t ") == "sell: 2 50")
assert(C.CleanLine("|cnIQ2:Fill the crate|r") == "fill the crate")
print("cleaning OK")

-- Matching.
local function M(where, s, c, e, id)
	return C.Matches(Spec(where, s, c, e), id)
end
assert(M("t", "", "WELL FED", "", 6887), "contains, any case")
assert(not M("n", "", "well fed", "", 6887), "the name doesn't say well fed")
assert(M("t", "", "while drinking", "", 4791), "a line with colour codes")
assert(M("t", "use:", "", "", 4791), "starts with, after the codes go")
assert(M("t", "", "", "sec cooldown)", 6887), "ends with, after the grammar code")
assert(M("n", "Heavy", "", "Leather", 4234) and not M("n", "Heavy", "", "Leather", 2319), "starts and ends both")
assert(M("n", "", "", "leather", 8170) and not M("n", "", "", "leather", 4338), "ends with")
assert(not M("t", "", "", "leather", 4234), "the tooltip is the lines under the name")
assert(M("nt", "", "", "leather", 4234) and M("nt", "", "reagent", "", 4234), "either")
assert(M("t", "use:", "", "drinking.", 4791) and M("t", "requires", "", "25", 4791), "starts and ends on one line")
assert(M("t", "use:", "", "level 25", 4791), "each box on any line (user, 2026-12-04)")
assert(not M("t", "use:", "", "eating.", 4791) and not M("t", "requires", "mana", "level 35", 4791), "every box must match")
assert(M("nt", "enchanted", "", "level 25", 4791) and not M("t", "enchanted", "", "level 25", 4791),
	"the name is a line when it's looked in")
assert(M("t", "", "secs", "", 9260), "a right-hand text is a line too")
assert(M("n", "50% off (", "", "[x]", 1000) and M("t", "a.b-c", "", "", 1000) and not M("t", "a%.b", "", "", 1000),
	"plain text, not patterns")
assert(not M("t", "", "", "", 4791), "an empty Custom matches nothing")
local reads = tooltipReads
for _ = 1, 5 do
	M("t", "", "well fed", "", 6887)
end
assert(tooltipReads == reads, "an answer is remembered")
print("matching OK")

-- Late arrivals: an item not loaded matches nothing, is asked for, and is read again when it comes.
assert(not M("n", "", "candle", "", 5000), "not loaded yet")
assert(requestedItems[#requestedItems] == 5000, "the item asked for")
C.OnItemLoaded(5000, true) -- the game sends it ...
TIPS[5000] = { "Holy Candle" } -- ... (the event before the data in this test: it's read when next asked)
RunTimers()
assert(arrived == 1, "Items redrawn once")
assert(M("n", "", "candle", "", 5000), "loaded")
C.OnItemLoaded(5000, true)
RunTimers()
assert(arrived == 1, "an item already read isn't redrawn for")
assert(not M("n", "", "x", "", 5001))
C.OnItemLoaded(5001, false)
RunTimers()
assert(arrived == 1 and not M("n", "", "x", "", 5001), "a failed load isn't asked for again")
-- A use spell whose text hasn't come: the item is read without its "Use:" line, the spell asked for once.
SPELL_PENDING[11009] = true
TIPS[9261], SPELLS[9261] = { "Other Rum", "Use: A strong alcoholic beverage." }, 11009
assert(not M("t", "", "alcoholic", "", 9261), "no Use line yet")
local rumKey = Spec("t", "", "alcoholic", "")
assert(not C.Matches(rumKey, 9261))
assert(#requestedSpells == 1 and requestedSpells[1] == 11009, "the spell asked for once")
SPELL_PENDING[11009] = nil
C.OnSpellLoaded(11009)
C.OnSpellLoaded(11009)
RunTimers()
assert(arrived == 2, "Items redrawn once for the spell")
assert(C.Matches(rumKey, 9261), "the Use line, read again")
-- A tooltip read short, its name there but a line missing (as "This Item Begins a Quest" can be until a
-- /reload): reading again (the panel or the editor opening) finds the line, drops the old answer, notes the
-- change and redraws once; read again with nothing new, nothing changes.
TIPS[7000] = { "Crystal Infused Scale", "Soulbound" }
local questKey = Spec("nt", "", "", "begins a quest")
assert(not C.Matches(questKey, 7000), "read short: no quest line yet")
TIPS[7000] = { "Crystal Infused Scale", "Soulbound", "Unique", "This Item Begins a Quest" }
assert(not C.Matches(questKey, 7000), "the kept answer, until it's read again")
local before = arrived
assert(C.ReadAgain() == 1, "reading again didn't find the changed tooltip")
RunTimers()
assert(arrived == before + 1, "not redrawn once after reading again")
assert(C.Matches(questKey, 7000), "read again, still no match")
local last = C.changes[#C.changes]
assert(last.itemID == 7000 and #last.was.lines == 1 and #last.now.lines == 3, "the change wasn't noted")
assert(C.ReadAgain() == 0, "read again with nothing new, something changed")
RunTimers()
assert(arrived == before + 1, "redrawn with nothing changed")
print("late arrivals OK")

-- The rank: just under single items, above the flags and groups; the higher custom rule first, either side of the free-space line.
local fed, food, rum = Spec("t", "", "well fed", ""), Spec("t", "", "while eating", ""), Spec("nt", "", "rum", "")
local function Item(id, extra)
	local it = { itemID = id, classID = 0, subclassID = 5, subKey = "0:5", quality = 1, isBound = true, equipLoc = "",
		name = TIPS[id] and TIPS[id][1], className = "Consumable", subclassName = "Food & Drink" }
	for k, v in pairs(extra or {}) do it[k] = v end
	return it
end
local fish, water, volatile = Item(6887), Item(4791), Item(9260, { quality = 0 })
R.SetOrder({
	{ rules = { { kind = "subclass", key = "0:5" } } }, -- 1
	{ rules = { { kind = "custom", key = food } } },     -- 2
	{ rules = { { kind = "custom", key = fed } } },      -- 3
	{ divider = true },                                  -- 5
	{ rules = { { kind = "flag", key = "gray" } } },     -- 6: not ordered yet takes 4
	{ rules = { { kind = "custom", key = rum } } },      -- 7
})
assert(P.Resolve(fish) == 2, "both Customs match the buff food: the higher wins " .. P.Resolve(fish))
assert(P.Resolve(water) == 1, "no Custom matches: its group")
assert(P.Resolve(volatile) == 7, "a Custom beats a flag") -- not ordered yet sits at 4, by the free-space line
local levels, winner = P.Explain(fish)
assert(levels[winner].kind == "custom" and levels[winner].key == food and levels[winner].label == "…while eating…")
assert(levels[2].key == food and levels[3].key == fed and levels[4].key == rum and levels[5].kind == "flag",
	"Explain: the Customs in list order, before the flags")
R.SetOrder({
	{ rules = { { kind = "custom", key = fed } } },
	{ divider = true },
	{ rules = { { kind = "custom", key = food } } },
	{ rules = { { kind = "item", key = 6887 } } },
})
assert(P.Resolve(fish) == 5, "a single item beats a Custom")
-- A combined entry with two Customs: its first rule first (Index's sub-places), above and below Free Space.
R.SetOrder({ { rules = { { kind = "custom", key = food }, { kind = "custom", key = fed } } }, { divider = true } })
assert(P.Resolve(fish) == 1, "above: the first rule's place")
R.SetOrder({ { divider = true }, { rules = { { kind = "custom", key = food }, { kind = "custom", key = fed } } } })
local p = P.Resolve(fish)
assert(p > 3 and p < 3.01, "below: the first rule nearest the bottom " .. p)
print("rank OK")

-- Saved like any rule: the key goes through Clean, profiles and undo untouched.
U.Bind(nil)
R.SetOrder({ { rules = { { kind = "custom", key = odd } } }, { divider = true } })
assert(R.CopyOrder()[1].rules[1].key == odd)
assert(U.Undo() and R.CopyOrder()[2].rules[1].key == food, "undo doesn't bring the last order back")
print("Custom rules OK")
