-- Checks the Ordering list (Rules.RankingList / WriteRankingList / PinDefault / MoveEmptySpace / MoveRow /
-- RemoveRule / AddRuleAbove / DefaultOrder): the Empty Space's position is the layout, unset items stay attached
-- to it, an entry can hold two rules, and items sort the way the list shows (an item's place is its entry's
-- position; entries before the Empty Space pack from the top).
-- Run: lua dev/ranking_check.lua (from the addon folder).
Enum = { ItemQuality = { Poor = 0 } }
date = os.date
local ns = {}
assert(loadfile("Text.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Rules.lua"))("Disorder_ItemManager", ns)
local W = ns.Rules
local HS = 6948

local function Fresh(order)
	DisorderItemManagerDB = { order = order }
	W.Init()
end

-- The order as a string: rule ids per entry, "|" for the Empty Space.
local function Order()
	local parts = {}
	for _, e in ipairs(W.RankingList()) do
		if e.divider then
			parts[#parts + 1] = "|"
		else
			local ids = {}
			for _, r in ipairs(e.rules) do
				ids[#ids + 1] = r.kind == "default" and "default" or (r.kind .. ":" .. tostring(r.key))
			end
			parts[#parts + 1] = table.concat(ids, "+")
		end
	end
	return table.concat(parts, " ")
end

local function Expect(want, what)
	local got = Order()
	assert(got == want, ("%s:\n  want %s\n  got  %s"):format(what, want, got))
end

-- The saved list: exactly one Empty Space, no unset items' entry, nothing but rules.
local function CheckSaved()
	local dividers = 0
	for _, e in ipairs(DisorderItemManagerDB.order) do
		if e.divider then
			dividers = dividers + 1
		else
			assert(e.rules and #e.rules > 0, "an empty entry was saved")
			for _, r in ipairs(e.rules) do
				assert(r.kind ~= "default", "the unset items' entry was saved")
			end
		end
	end
	assert(dividers == 1, dividers .. " Empty Spaces saved")
end

-- One row per class, the Empty Space at the bottom (a normal bag sort).
local function ClassRows(classIDs)
	local list = {}
	for _, c in ipairs(classIDs) do
		list[#list + 1] = { rules = { { kind = "class", key = c } } }
	end
	list[#list + 1] = { divider = true }
	W.WriteRankingList(list)
end
Fresh(nil)
Expect("| default", "a new install: just the Empty Space")
ClassRows({ 0, 2, 4, 7 })
Expect("class:0 class:2 class:4 class:7 default |", "fresh order")
CheckSaved()

-- Moving the Empty Space: one row at a time; unset items stay attached on the side with items.
assert(W.MoveEmptySpace(-1))
Expect("class:0 class:2 class:4 default | class:7", "Empty Space up one")
while W.MoveEmptySpace(-1) do end
Expect("| default class:0 class:2 class:4 class:7", "Empty Space at the top")
assert(not W.CanMoveEmptySpace(-1) and W.CanMoveEmptySpace(1), "can-move at the top")
CheckSaved()
while W.MoveEmptySpace(1) do end
Expect("class:0 class:2 class:4 class:7 default |", "Empty Space back at the bottom")
assert(not W.CanMoveEmptySpace(1) and W.CanMoveEmptySpace(-1), "can-move at the bottom")

-- A saved list with no Empty Space, or two, is read with exactly one.
Fresh({ { rules = { { kind = "class", key = 7 } } } })
Expect("class:7 default |", "no Empty Space saved: one at the end")
Fresh({ { divider = true }, { rules = { { kind = "class", key = 7 } } }, { divider = true } })
Expect("| default class:7", "two Empty Spaces saved: the first kept")
CheckSaved()

-- Items sort in the order the list shows: an item's place is its entry's position, the Empty Space's position
-- is the split (before it: packed from the top).
Fresh(nil)
ClassRows({ 0, 7, 15 })
assert(W.MoveEmptySpace(-1)) -- class 15 (Miscellaneous) below the Empty Space
local function Item(itemID, classID, subclassID)
	subclassID = subclassID or 0
	return { itemID = itemID, classID = classID, subclassID = subclassID, subKey = classID .. ":" .. subclassID,
		quality = 1, isBound = true, equipLoc = "" }
end
local potion, cloth, misc, other = Item(1, 0), Item(2, 7), Item(3, 15), Item(4, 9)
local function Wt(item) return (W.Resolve(item)) end
local sink = W.EmptySpace()
assert(Wt(potion) < Wt(cloth) and Wt(cloth) < sink and Wt(misc) > sink, "items don't follow the order")
assert(Wt(other) < sink and Wt(other) > Wt(cloth), "unset items aren't next to the Empty Space")
assert(W.HasOwnRule(potion) and not W.HasOwnRule(other), "HasOwnRule wrong")
-- The most specific entry decides: an item entry beats its group, wherever it sits.
W.WriteRankingList({ { rules = { { kind = "class", key = 0 } } }, { divider = true },
	{ rules = { { kind = "item", key = 1 } } } })
assert(Wt(potion) > W.EmptySpace() and Wt(Item(5, 0)) < W.EmptySpace(), "the item entry didn't beat its group")
local levels, winner = W.Explain(potion)
assert(levels[winner].kind == "item" and levels[winner].place == Wt(potion), "Explain disagrees with Resolve")

-- Start Fresh's default order (2026-11-28): Hearthstone, Potions, Bandages, Consumable, Quest Items, BoE Gear,
-- the Empty Space, Weapon, Armor, Recipe, Trade Goods, Gray Quality; everything else isn't ordered yet and sits
-- next to the Empty Space.
Fresh(nil)
W.DefaultOrder()
Expect("item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear default | class:2 class:4 "
	.. "class:9 class:7 flag:gray", "default order")
CheckSaved()

-- A longer order to move rows in, with a row holding two rules (Quest Items).
local function Rung(...)
	local rules = {}
	for i = 1, select("#", ...), 2 do
		rules[#rules + 1] = { kind = select(i, ...), key = select(i + 1, ...) }
	end
	return { rules = rules }
end
W.WriteRankingList({ Rung("item", HS), Rung("subclass", "0:1"), Rung("subclass", "0:7"), Rung("class", 0),
	Rung("flag", "quest", "class", 12), Rung("flag", "unboundGear"), Rung("class", 1), Rung("class", 9),
	{ divider = true }, Rung("class", 2), Rung("class", 4), Rung("class", 7), Rung("class", 15), Rung("flag", "gray") })
Expect("item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 class:9 default | "
	.. "class:2 class:4 class:7 class:15 flag:gray", "a longer order")
-- One entry, and inside it the first rule nearest the edge (2026-12-03): above Free Space, the quest flag's items
-- before the Quest group's.
local quest = Item(10, 12)
quest.isQuestItem = true
local questGroup = Item(11, 12)
assert(math.floor(Wt(quest)) == math.floor(Wt(questGroup)), "the quest rules aren't one entry")
assert(Wt(quest) < Wt(questGroup), "above Free Space, the entry's first rule isn't nearest the top")
-- Below Free Space it mirrors: the first rule nearest the bottom, so its place is the larger. Still one entry, and
-- still between its neighbours.
W.WriteRankingList({ Rung("item", HS), { divider = true }, Rung("class", 7), Rung("class", 2, "class", 4),
	Rung("flag", "gray") })
local weapon, armor, goods = Item(20, 2), Item(21, 4), Item(22, 7)
local gray = Item(23, 15)
gray.quality = 0
assert(math.floor(Wt(weapon)) == math.floor(Wt(armor)) and Wt(weapon) > Wt(armor),
	"below Free Space, the entry's first rule isn't nearest the bottom")
assert(Wt(goods) < Wt(armor) and Wt(weapon) < Wt(gray) and Wt(armor) > W.EmptySpace(), "sub-places leaked out of the entry")
W.WriteRankingList({ Rung("item", HS), Rung("subclass", "0:1"), Rung("subclass", "0:7"), Rung("class", 0),
	Rung("flag", "quest", "class", 12), Rung("flag", "unboundGear"), Rung("class", 1), Rung("class", 9),
	{ divider = true }, Rung("class", 2), Rung("class", 4), Rung("class", 7), Rung("class", 15), Rung("flag", "gray") })

-- MoveRow (drag and drop): positions among the shown rows (unset items not counted); the Empty Space too.
-- Shown rows now: 1 Hearthstone ... 8 class:9, 9 Empty Space, 10 Weapon ... 14 Gray.
assert(W.MoveRow(14, 1))
Expect("flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 class:9 "
	.. "default | class:2 class:4 class:7 class:15", "Gray dragged to the top")
assert(W.MoveRow(10, 1)) -- the Empty Space to the top
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 "
	.. "class:9 class:2 class:4 class:7 class:15", "Empty Space dragged to the top")
assert(not W.MoveRow(3, 3) and not W.MoveRow(0, 2) and not W.MoveRow(2, 99), "bad moves accepted")
CheckSaved()

-- RemoveRule (x): one rule out of a two-rule entry leaves the other; the last rule takes the entry with it.
W.RemoveRule("class", 12)
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest flag:unboundGear class:1 "
	.. "class:9 class:2 class:4 class:7 class:15", "one quest rule removed")
W.RemoveRule("flag", "quest")
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 class:2 "
	.. "class:4 class:7 class:15", "the entry went with its last rule")

-- AddRuleAbove (a Select Mode pick, the popup's Add): right above the entry deciding the item now; an unset item
-- goes next to the unset items; an item entry keeps the item's name.
local rod = Item(2218, 7, 5)
rod.name = "Runed Copper Rod"
assert(W.AddRuleAbove("item", 2218, rod))
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 class:2 "
	.. "class:4 item:2218 class:7 class:15", "a pick right above the entry that decided it")
assert(W.ItemName(2218) == "Runed Copper Rod", "the pick didn't keep the item's name")
assert(not W.AddRuleAbove("item", 2218, rod), "a second pick of the same item added another entry")
assert(W.AddRuleAbove("item", 3, Item(3, 13)))
Expect("| default item:3 flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 "
	.. "class:2 class:4 item:2218 class:7 class:15", "an unset item's pick, after the unset items below the Empty Space")
-- ReplaceRule ("Sort X as"): the wider rule takes the entry's place; if it already has one, the old rule just goes.
W.ReplaceRule("item", 2218, "subclass", "7:5")
Expect("| default item:3 flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 "
	.. "class:2 class:4 subclass:7:5 class:7 class:15", "widened in place")
W.ReplaceRule("subclass", "7:5", "class", 7)
Expect("| default item:3 flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 "
	.. "class:2 class:4 class:7 class:15", "widened onto an existing entry")

-- Copy and restore; a copy shares nothing with the live list.
local copy = W.CopyOrder()
W.RemoveRule("class", 7)
W.SetOrder(copy)
Expect("| default item:3 flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 "
	.. "class:2 class:4 class:7 class:15", "restoring a copy didn't undo")
copy[2].rules[1].key = 999
assert(Order():find("item:3 ", 1, true), "the copy shares tables with the live list")

print("ranking OK")
