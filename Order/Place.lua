-- Place: where an item goes in the order (Rules.lua). An item's place is the position of the entry that decides it,
-- most specific match first:
--   item > Custom (Custom.lua; the higher entry first) > flags (Equipment Set > Quest Items > Gray Quality >
--   BoE Gear) > group/part > group > not ordered yet
-- Inside a combined entry, the first rule's items sit nearest the edge that side fills from (Index). Free Space is an
-- entry too: entries above it pack from the top, entries below it from the bottom, and items not ordered yet stay next
-- to it (Rules.PinDefault).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Place.lua"] = true -- see ns.FILES (Core.lua)
local Place = {}
ns.Place = Place

-- Equipment set comes first: if you put something in a set, you're keeping it, even if it's gray.
local FLAG_ORDER = { "equipmentSet", "quest", "gray", "unboundGear" }

-- Equip locations that don't count as gear for the BoE gear flag.
local NOT_GEAR = {
	[""] = true,
	INVTYPE_NON_EQUIP_IGNORE = true,
	INVTYPE_BAG = true,
	INVTYPE_QUIVER = true,
	INVTYPE_AMMO = true,
}

local SUB_PLACE = 0.001 -- a rule's step inside its entry: entries hold far fewer than 1000 rules

-- Where each rule sits: its position in the list with the unordered items attached, built once per order. Every change
-- to the order saves a new list (Rules.lua), so a different one means build again. Resolve runs for every item on
-- every layout, so it only looks things up here.
local index, indexFor

local function Index()
	local order = DisorderItemManagerDB.order
	if index and indexFor == order then
		return index
	end
	indexFor = order
	-- entryAt: each place's entry, as its position in the order as saved (Rules.CopyOrder: the unset items' entry isn't
	-- one), for the borders' groups (Place.EntryAt).
	index = { item = {}, custom = {}, customs = {}, flag = {}, subclass = {}, class = {}, entryAt = {} }
	local below, saved = false, 0
	for pos, e in ipairs(ns.Rules.RankingList()) do
		local unset = not e.divider and #e.rules == 1 and e.rules[1].kind == "default"
		if not unset then
			saved = saved + 1
		end
		if e.divider then
			index.emptySpace = pos
			below = true
		else
			-- Inside a combined entry, its first rule's items sit nearest the edge that side fills from (user,
			-- 2026-12-03: "Hearthstone, Cozy Sleeping Bag" keeps the Hearthstone in the corner): a sub-place per rule,
			-- mirrored below Free Space, since the last place there is the bottom slot.
			local n = #e.rules
			for k, r in ipairs(e.rules) do
				local place = pos + (below and n - k or k - 1) * SUB_PLACE
				if r.kind == "default" then
					index.default = place
				else
					index.entryAt[place] = saved
					index[r.kind][r.key] = place
					if r.kind == "custom" then
						-- Tried in list order, so the higher entry wins (user, 2026-12-04).
						index.customs[#index.customs + 1] = { key = r.key, place = place }
					end
				end
			end
		end
	end
	return index
end

-- Free Space's position: entries before it pack from the top, entries after it from the bottom.
function Place.EmptySpace()
	return Index().emptySpace
end

-- The entry a place (from Resolve) belongs to: its position in the order as saved; nil for the items not ordered yet.
function Place.EntryAt(place)
	return Index().entryAt[place]
end

-- Which flags this item carries.
local function ItemFlags(item)
	local flags = {}
	if item.inEquipmentSet then
		flags.equipmentSet = true
	end
	if item.isQuestItem then
		flags.quest = true
	end
	if item.quality == Enum.ItemQuality.Poor then
		flags.gray = true
	end
	if not item.isBound and not NOT_GEAR[item.equipLoc or ""] then
		flags.unboundGear = true
	end
	return flags
end

-- Every level of the cascade for this item, most specific first:
-- { { kind, key, label, place = position or nil, applies = bool }, ... }
-- plus the index of the winning level. place is the position of the entry holding that rule, if any.
function Place.Explain(item)
	local at = Index()
	local levels = {}
	local function Add(kind, key, label, place, applies)
		levels[#levels + 1] = { kind = kind, key = key, label = label, place = place, applies = applies }
	end

	-- Labelled with the item's name (covers every stack of that item).
	Add("item", item.itemID, item.name or "This item", at.item[item.itemID], true)
	-- Only the Customs in the order: one isn't made from an item, so it's never offered as a choice.
	for _, c in ipairs(at.customs) do
		Add("custom", c.key, ns.Custom.Label(c.key), c.place, ns.Custom.Matches(c.key, item.itemID))
	end
	local flags = ItemFlags(item)
	for _, flag in ipairs(FLAG_ORDER) do
		Add("flag", flag, ns.Rules.FlagLabel(flag), at.flag[flag], flags[flag] or false)
	end
	local subKey = item.classID .. ":" .. item.subclassID
	Add("subclass", subKey, item.subclassName or ("Subclass " .. subKey), at.subclass[subKey], true)
	Add("class", item.classID, item.className or ("Class " .. item.classID), at.class[item.classID], true)
	Add("default", nil, "Not set", at.default, true)

	for i, level in ipairs(levels) do
		if level.applies and level.place ~= nil then
			return levels, i
		end
	end
	return levels, #levels
end

-- The same answer as Explain, without building any tables: every layout calls this for every item. Returns the
-- position of the deciding entry. An item entry learns the item's name here too. Tests/resolve_check.lua keeps the two
-- in step.
function Place.Resolve(item)
	local at = Index()
	local v = at.item[item.itemID]
	if v ~= nil then
		ns.Rules.RememberName(item.itemID, item.name)
		return v
	end
	local customs = at.customs
	for i = 1, #customs do
		if ns.Custom.Matches(customs[i].key, item.itemID) then
			return customs[i].place
		end
	end
	local flags = at.flag
	if item.inEquipmentSet and flags.equipmentSet ~= nil then
		return flags.equipmentSet
	end
	if item.isQuestItem and flags.quest ~= nil then
		return flags.quest
	end
	if item.quality == Enum.ItemQuality.Poor and flags.gray ~= nil then
		return flags.gray
	end
	if flags.unboundGear ~= nil and not item.isBound and not NOT_GEAR[item.equipLoc or ""] then
		return flags.unboundGear
	end
	v = at.subclass[item.subKey or (item.classID .. ":" .. item.subclassID)]
	if v ~= nil then
		return v
	end
	v = at.class[item.classID]
	if v ~= nil then
		return v
	end
	return at.default
end
