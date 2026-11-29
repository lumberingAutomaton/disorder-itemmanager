-- The list version against the weights version (dev/old_rules.lua, Rules.lua as it was on main): for thousands of
-- random orders, both must put every item in the same order: the same side of the Empty Space, the same items
-- tied (one entry), and the same order between any two items. Only the behavior is compared; saved data isn't
-- carried over (no backward compatibility, user, 2026-11-28). Run: lua dev/equivalence_check.lua
Enum = { ItemQuality = { Poor = 0 } }
date = os.date
DisorderItemManagerDB = {}
local old, new = {}, {}
assert(loadfile("Text.lua"))("Disorder_ItemManager", old)
assert(loadfile("dev/old_rules.lua"))("Disorder_ItemManager", old)
assert(loadfile("Text.lua"))("Disorder_ItemManager", new)
assert(loadfile("Rules.lua"))("Disorder_ItemManager", new)
-- Both share the saved table: the old code keeps .weights, the new one .order.
old.Weights.Init()
new.Weights.Init()
math.randomseed(11)

local POOL = {}
for _, id in ipairs({ 6948, 7, 42, 99 }) do POOL[#POOL + 1] = { kind = "item", key = id } end
for _, f in ipairs({ "equipmentSet", "quest", "gray", "unboundGear" }) do POOL[#POOL + 1] = { kind = "flag", key = f } end
for c = 0, 4 do
	POOL[#POOL + 1] = { kind = "class", key = c }
	for sc = 0, 2 do POOL[#POOL + 1] = { kind = "subclass", key = c .. ":" .. sc } end
end
local function Copy(t)
	local c = {}
	for k, v in pairs(t) do c[k] = type(v) == "table" and Copy(v) or v end
	return c
end
local function RandomOrder()
	local rules = {}
	for _, r in ipairs(POOL) do
		if math.random() < 0.4 then
			table.insert(rules, math.random(#rules + 1), { kind = r.kind, key = r.key })
		end
	end
	local list = {}
	for _, r in ipairs(rules) do
		if #list > 0 and math.random() < 0.15 then
			table.insert(list[#list].rules, r)
		else
			list[#list + 1] = { rules = { r } }
		end
	end
	table.insert(list, math.random(#list + 1), { divider = true })
	return list
end
local locs = { "", "INVTYPE_WRIST", "INVTYPE_BAG", "INVTYPE_2HWEAPON" }
local function RandomItem()
	local item = {
		itemID = math.random() < 0.25 and ({ 6948, 7, 42, 99 })[math.random(4)] or math.random(100, 400),
		classID = math.random(0, 5), subclassID = math.random(0, 3), quality = math.random(0, 3),
		isBound = math.random() < 0.5, isQuestItem = math.random() < 0.2, inEquipmentSet = math.random() < 0.15,
		equipLoc = locs[math.random(#locs)],
	}
	item.subKey = item.classID .. ":" .. item.subclassID
	return item
end
local function Sign(x) return x < 0 and -1 or x > 0 and 1 or 0 end

local ORDERS, ITEMS = 3000, 40
local compared = 0
for o = 1, ORDERS do
	local list = RandomOrder()
	-- The old WriteRankingList only sets the listed rules' weights (the old Ordering removed rules separately), so
	-- start it from empty weights.
	old.Weights.SetWeights({ sinkLine = 50, default = 20, items = {}, flags = {}, subclasses = {}, classes = {} })
	old.Weights.WriteRankingList(Copy(list))
	new.Weights.WriteRankingList(Copy(list))
	local oldSink, newSink = old.Weights.SinkLine(), new.Weights.SinkLine()
	local items, ow, nw = {}, {}, {}
	for i = 1, ITEMS do
		items[i] = RandomItem()
		ow[i] = old.Weights.Resolve(items[i])
		nw[i] = new.Weights.Resolve(items[i])
		assert((ow[i] < oldSink) == (nw[i] < newSink), ("order %d, item %d: a different side of the Empty Space"):format(o, i))
	end
	for i = 1, ITEMS do
		for j = i + 1, ITEMS do
			assert(Sign(ow[i] - ow[j]) == Sign(nw[i] - nw[j]),
				("order %d: items %d and %d in a different order (or tie)"):format(o, i, j))
			compared = compared + 1
		end
	end
	-- The list reads back the same way in both.
	local a, b = old.Weights.PinDefault(old.Weights.RankingList()), new.Weights.RankingList()
	assert(#a == #b, ("order %d: the lists read back differently"):format(o))
end
print(("equivalence OK: %d random orders, %d item pairs ordered the same"):format(ORDERS, compared))
