-- Check that Rules.Resolve (fast) always agrees with Rules.Explain (full) on random items, over random
-- orders: random entries (some with two rules), in random order, the Empty Space anywhere. Customs among them, on
-- names "item<ID>" and a tooltip line "<ID mod 3>".
Enum = { ItemQuality = { Poor = 0 } }
DisorderItemManagerDB = {}
C_Item = {}
C_TooltipInfo = { GetItemByID = function(id)
	return { lines = { { leftText = "item" .. id }, { leftText = "line " .. id % 3 } } }
end }
local ns = {}
assert(loadfile("Core/Errors.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Custom.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Rules.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Place.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Undo.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Order/Profiles.lua"))("Disorder_ItemManager", ns)
local W = ns.Rules
local S, U, P = ns.Profiles, ns.Undo, ns.Place
W.Init()
math.randomseed(7)
local POOL = {
	{ kind = "item", key = 6948 }, { kind = "item", key = 7 }, { kind = "item", key = 42 },
	{ kind = "custom", key = "n:item1::" }, { kind = "custom", key = "n:::5" }, { kind = "custom", key = "t::line 2:" },
	{ kind = "custom", key = "nt::1:" },
	{ kind = "flag", key = "equipmentSet" }, { kind = "flag", key = "quest" }, { kind = "flag", key = "gray" },
	{ kind = "flag", key = "unboundGear" },
	{ kind = "subclass", key = "0:1" }, { kind = "subclass", key = "2:0" }, { kind = "subclass", key = "4:2" },
	{ kind = "class", key = 0 }, { kind = "class", key = 2 }, { kind = "class", key = 4 }, { kind = "class", key = 1 },
}
local function RandomOrder()
	local rules = {}
	for _, r in ipairs(POOL) do
		if math.random() < 0.5 then
			table.insert(rules, math.random(#rules + 1), { kind = r.kind, key = r.key })
		end
	end
	local list = {}
	for _, r in ipairs(rules) do
		if #list > 0 and math.random() < 0.2 then
			table.insert(list[#list].rules, r) -- two rules on one entry
		else
			list[#list + 1] = { rules = { r } }
		end
	end
	table.insert(list, math.random(#list + 1), { divider = true })
	return list
end
local locs = { "", "INVTYPE_NON_EQUIP_IGNORE", "INVTYPE_WRIST", "INVTYPE_BAG", "INVTYPE_2HWEAPON" }
for i = 1, 20000 do
	if i % 50 == 1 then
		W.SetOrder(RandomOrder())
	end
	local item = {
		itemID = math.random() < 0.2 and ({ 6948, 7, 42 })[math.random(3)] or math.random(100, 200),
		classID = math.random(0, 4), subclassID = math.random(0, 2),
		quality = math.random(0, 3), isBound = math.random() < 0.5,
		isQuestItem = math.random() < 0.2, inEquipmentSet = math.random() < 0.2,
		equipLoc = locs[math.random(#locs)], className = "C", subclassName = "S",
	}
	item.subKey = item.classID .. ":" .. item.subclassID
	local levels, winner = P.Explain(item)
	local fast = P.Resolve(item)
	assert(fast == levels[winner].place, ("mismatch on case %d"):format(i))
	assert(fast ~= P.EmptySpace(), "an item placed on the Empty Space itself")
	-- The entry that place belongs to (the borders' group) is the one holding Explain's winning rule, by its position in
	-- the order as saved; none for the items not ordered yet.
	local w, want = levels[winner], nil
	if w.kind ~= "default" then
		for pos, e in ipairs(W.CopyOrder()) do
			for _, r in ipairs(e.rules or {}) do
				if r.kind == w.kind and r.key == w.key then want = pos end
			end
		end
	end
	assert(P.EntryAt(fast) == want, ("the place's entry differs on case %d"):format(i))
end
print("Resolve matches Explain on 20000 random items, and so does the entry each place belongs to")
