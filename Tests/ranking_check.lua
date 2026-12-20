-- Checks the order and its edits (Rules.RankingList, Rules.SetOrder, Rules.PinDefault, and "Editing": Rules.MoveRow,
-- Rules.RemoveEntry, Rules.Combine, Rules.Split, Rules.WithAdded): the free-space line's position is the layout, unset items stay attached to it, an entry
-- can hold two rules, and items sort the way the list shows (an item's place is its entry's position; entries before
-- the free-space line pack from the top).
-- Run: lua Tests/ranking_check.lua (from the addon folder).
Enum = { ItemQuality = { Poor = 0 } }
date = os.date
local ns = {}
assert(loadfile("Core/Errors.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Core/Text.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Rules.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Place.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Undo.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Profiles.lua"))("Disorder_ItemManager", ns)
local W = ns.Rules
local S, U, P = ns.Profiles, ns.Undo, ns.Place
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
	W.SetOrder(list)
end
Fresh(nil)
Expect("| default", "a new install: just the Empty Space")
ClassRows({ 0, 2, 4, 7 })
Expect("class:0 class:2 class:4 class:7 default |", "fresh order")
CheckSaved()

-- Moving the Empty Space (MoveRow, positions in the list as saved); unset items stay attached on the side with items.
assert(W.MoveRow(5, 4))
Expect("class:0 class:2 class:4 default | class:7", "Empty Space up one")
assert(W.MoveRow(4, 1))
Expect("| default class:0 class:2 class:4 class:7", "Empty Space at the top")
CheckSaved()
assert(W.MoveRow(1, 5))
Expect("class:0 class:2 class:4 class:7 default |", "Empty Space back at the bottom")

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
assert(W.MoveRow(4, 3)) -- class 15 (Miscellaneous) below the Empty Space
local function Item(itemID, classID, subclassID)
	subclassID = subclassID or 0
	return { itemID = itemID, classID = classID, subclassID = subclassID, subKey = classID .. ":" .. subclassID,
		quality = 1, isBound = true, equipLoc = "" }
end
local potion, cloth, misc, other = Item(1, 0), Item(2, 7), Item(3, 15), Item(4, 9)
local function Wt(item) return (P.Resolve(item)) end
local sink = P.EmptySpace()
assert(Wt(potion) < Wt(cloth) and Wt(cloth) < sink and Wt(misc) > sink, "items don't follow the order")
assert(Wt(other) < sink and Wt(other) > Wt(cloth), "unset items aren't next to the Empty Space")
local function Own(item)
	local levels, winner = P.Explain(item)
	return levels[winner].kind ~= "default"
end
assert(Own(potion) and not Own(other), "Explain: an ordered item without its rule, or an unset one with one")
-- The most specific entry decides: an item entry beats its group, wherever it sits.
W.SetOrder({ { rules = { { kind = "class", key = 0 } } }, { divider = true },
	{ rules = { { kind = "item", key = 1 } } } })
assert(Wt(potion) > P.EmptySpace() and Wt(Item(5, 0)) < P.EmptySpace(), "the item entry didn't beat its group")
local levels, winner = P.Explain(potion)
assert(levels[winner].kind == "item" and levels[winner].place == Wt(potion), "Explain disagrees with Resolve")

-- A longer order to move rows in, with a row holding two rules (Quest Items).
local function Rung(...)
	local rules = {}
	for i = 1, select("#", ...), 2 do
		rules[#rules + 1] = { kind = select(i, ...), key = select(i + 1, ...) }
	end
	return { rules = rules }
end
W.SetOrder({ Rung("item", HS), Rung("subclass", "0:1"), Rung("subclass", "0:7"), Rung("class", 0),
	Rung("flag", "quest", "class", 12), Rung("flag", "unboundGear"), Rung("class", 1), Rung("class", 9),
	{ divider = true }, Rung("class", 2), Rung("class", 4), Rung("class", 7), Rung("class", 15), Rung("flag", "gray") })
Expect("item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 class:9 default | "
	.. "class:2 class:4 class:7 class:15 flag:gray", "a longer order")
-- One entry, and inside it the first rule nearest the edge: above the free-space line, the quest flag's items
-- before the Quest group's.
local quest = Item(10, 12)
quest.isQuestItem = true
local questGroup = Item(11, 12)
assert(math.floor(Wt(quest)) == math.floor(Wt(questGroup)), "the quest rules aren't one entry")
assert(Wt(quest) < Wt(questGroup), "above Free Space, the entry's first rule isn't nearest the top")
-- Below the free-space line it mirrors: the first rule nearest the bottom, so its place is the larger. Still one entry, and
-- still between its neighbours.
W.SetOrder({ Rung("item", HS), { divider = true }, Rung("class", 7), Rung("class", 2, "class", 4),
	Rung("flag", "gray") })
local weapon, armor, goods = Item(20, 2), Item(21, 4), Item(22, 7)
local gray = Item(23, 15)
gray.quality = 0
assert(math.floor(Wt(weapon)) == math.floor(Wt(armor)) and Wt(weapon) > Wt(armor),
	"below Free Space, the entry's first rule isn't nearest the bottom")
assert(Wt(goods) < Wt(armor) and Wt(weapon) < Wt(gray) and Wt(armor) > P.EmptySpace(), "sub-places leaked out of the entry")
W.SetOrder({ Rung("item", HS), Rung("subclass", "0:1"), Rung("subclass", "0:7"), Rung("class", 0),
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

-- Splitting and combining (the panel's right-click split; an entry dropped onto another, combine): positions in the
-- list as saved. Now: 1 the free-space line, 2 Gray, 3 Hearthstone, 4-5 subclasses, 6 class:0, 7 Quest Items (two rules), 8 BoE ...
assert(W.Split(7))
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest class:12 flag:unboundGear class:1 "
	.. "class:9 class:2 class:4 class:7 class:15", "Split: each rule its own entry, in place, in order")
assert(W.Combine(8, 7))
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 "
	.. "class:9 class:2 class:4 class:7 class:15", "Combine: the Quest group back after the quest flag")
assert(W.Combine(11, 12))
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 "
	.. "class:9 class:4+class:2 class:7 class:15", "Combine downward: joins the entry below, after its rules")
assert(W.Split(11))
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:quest+class:12 flag:unboundGear class:1 "
	.. "class:9 class:4 class:2 class:7 class:15", "Split after a Combine")
assert(not W.Split(3) and not W.Split(1) and not W.Combine(1, 3) and not W.Combine(3, 1) and not W.Combine(3, 3)
	and not W.RemoveEntry(1) and not W.RemoveEntry(99), "an edit of Free Space, one rule, or nothing, was taken")
CheckSaved()

-- RemoveEntry (dragged off the panel, or removed from its menu): the whole entry, both rules of a combined one.
assert(W.RemoveEntry(7))
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 class:4 "
	.. "class:2 class:7 class:15", "the combined entry went with both its rules")

-- WithAdded (a palette chip, an item from the bag, a custom rule, dropped on the panel): the order with the rules added, not
-- saved until SetOrder; into a gap (after `at` places) or onto an entry, after its rules; nil for anything else.
local added = W.WithAdded({ type = "gap", at = 0 }, { { kind = "item", key = 3 } })
Expect("| default flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 class:4 "
	.. "class:2 class:7 class:15", "WithAdded saved the order")
W.SetOrder(added)
Expect("item:3 default | flag:gray item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 class:9 "
	.. "class:4 class:2 class:7 class:15", "added into the gap above the first place")
W.SetOrder(W.WithAdded({ type = "onto", pos = 3 }, { { kind = "item", key = 2218 } }))
Expect("item:3 default | flag:gray+item:2218 item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 "
	.. "class:9 class:4 class:2 class:7 class:15", "added onto an entry, after its rules")
assert(W.WithAdded({ type = "onto", pos = 2 }, { { kind = "class", key = 1 } }) == nil
	and W.WithAdded({ type = "home" }, { { kind = "class", key = 1 } }) == nil, "WithAdded took Free Space or no target")
CheckSaved()

-- Copying and restoring; a copy shares nothing with the live list.
local copy = W.CopyOrder()
assert(W.RemoveEntry(13)) -- class:7
W.SetOrder(copy)
Expect("item:3 default | flag:gray+item:2218 item:6948 subclass:0:1 subclass:0:7 class:0 flag:unboundGear class:1 "
	.. "class:9 class:4 class:2 class:7 class:15", "restoring a copy didn't undo")
copy[1].rules[1].key = 999
assert(Order():find("item:3 ", 1, true), "the copy shares tables with the live list")

print("ranking OK")
