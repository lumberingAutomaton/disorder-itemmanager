-- Choices (ns.Adding): what can be added to the order from the bag panel, and adding it. Types, the common kinds of
-- item the palette offers (Palette.lua); the ways an item from the bag could be added (Carry.lua's menu: Menu.lua);
-- and adding a choice where it was let go, a new entry between entries or into one.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Adding/Choices.lua"] = true -- see ns.FILES (Core.lua)
local Adding = {}
ns.Adding = Adding

local RuleKey = ns.Rules.RuleKey

-- Types: common kinds of item, in the order a list usually starts with (REDESIGN.md's starter list, user 2026-12-02).
-- Each is the rules one entry for it holds (Quest Items: the quest flag and the Quest group, as an entry made any
-- other way would hold them); it shows as a chip named like that entry.
Adding.TYPES = {
	{ rules = { { kind = "item", key = ns.Rules.HEARTHSTONE } } },
	{ rules = ns.Rules.QuestRules() },                                             -- Quest Items
	{ rules = { { kind = "subclass", key = "0:1" } } },                            -- Consumable/Potions
	{ rules = { { kind = "subclass", key = "0:5" } } },                            -- Consumable/Food & Drink
	{ rules = { { kind = "subclass", key = "0:7" } } },                            -- Consumable/Bandages
	{ rules = { { kind = "class", key = 0 } } },                                   -- Consumable
	{ rules = { { kind = "flag", key = "unboundGear" } } },                        -- BoE Gear
	{ rules = { { kind = "flag", key = "equipmentSet" } } },                       -- Equipment Set
	{ rules = { { kind = "class", key = 2 } } },                                   -- Weapon
	{ rules = { { kind = "class", key = 4 } } },                                   -- Armor
	{ rules = { { kind = "class", key = 7 } } },                                   -- Trade Goods
	{ rules = { { kind = "class", key = 9 } } },                                   -- Recipe
	{ rules = { { kind = "class", key = 15 } } },                                  -- Miscellaneous
	{ rules = { { kind = "flag", key = "gray" } } },                               -- Gray Quality
}

-- A type's name, as its entry would be named in the list (Quest Items for the quest flag and the Quest group).
function Adding.TypeLabel(t)
	return (ns.Names.Rule(t.rules[1].kind, t.rules[1].key))
end

-- The rules a type would add: those not in the order already (Quest Items' Quest group may have an entry of its own).
function Adding.TypeChoice(t, byRule)
	local rules = {}
	for _, r in ipairs(t.rules) do
		if not byRule[RuleKey(r.kind, r.key)] then
			rules[#rules + 1] = { kind = r.kind, key = r.key }
		end
	end
	return { kind = t.rules[1].kind, key = t.rules[1].key, rules = rules, label = Adding.TypeLabel(t) }
end

-- The ways to add an item that would move it: more specific than what decides it now, and not in the order yet
-- (user, 2026-12-01: a broader level can't move it, so offering one only confuses).
function Adding.Movers(item)
	local levels, winner = ns.Place.Explain(item)
	local out = {}
	for i = 1, winner - 1 do
		local l = levels[i]
		local echo = l.kind == "subclass" and ns.Names.PartSameAsGroup(l.key) -- "Quest/Quest": the group again
		if l.applies and l.place == nil and l.kind ~= "default" and not echo then
			out[#out + 1] = { kind = l.kind, key = l.key }
		end
	end
	return out
end

-- The order with a choice added where it was dropped: a new entry between entries (after `at` entries), or into an
-- entry (Rules.WithAdded). A choice is one rule, or for a type the rules its entry holds (`rules`). nil if the target
-- can't take it.
function Adding.WithAdded(target, choice)
	return ns.Rules.WithAdded(target, choice.rules or { choice })
end

-- Add it: an item entry keeps the item's name. The bag panel watches the order: it lays the bag out and redraws.
function Adding.Add(target, choice, item)
	local list = Adding.WithAdded(target, choice)
	if not list then
		return
	end
	if choice.kind == "item" and item then
		ns.Rules.RememberName(choice.key, item.name)
	end
	ns.Rules.SetOrder(list)
end
