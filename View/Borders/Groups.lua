-- Borders (this folder): category borders, an outline round each group's run of slots (user, 2026-12-12). Drawn on
-- the real bag (BagView.lua, Options > Category borders) and on the bag panel's rows (BagPanel.lua), the same way in
-- both: which group each item is in, which sides of a slot get a piece of outline, and the colours.
-- - A group is the entry that decides an item's place; "gap" is Free Space: the empty slots and the items not ordered
--   yet, which sit there. An entry of a single item isn't a group (user, 2026-12-01): grey.
-- - Drawn by a look (View/Looks/*.lua, pluggable: Looks.lua): the core knows which sides of each slot are a run's
--   edge and what kind of corner each end is (Shape); a look decides what to put there.
-- - Colours: Free Space is sand, Quest Items the game's quest gold (the first entry holding the quest flag or the Quest
--   type), a single item grey. Every other group takes one of PALETTE by its place in the order (the first such
--   entry teal, the next pink, and so on, round again after the last; user, 2026-12-15: picking the first free colour
--   gave teal and pink over and over), changed only where two groups that touch, side by side or corner to corner,
--   would share one.
--   Sand, gold, grey and red (a locked item) are never in PALETTE.
-- Here: the groups. Which sides of a slot are a run's edge: Shape.lua. Colours: Colours.lua. What looks draw with:
-- Kit.lua. The looks, and drawing a slot in one: Looks.lua.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Borders/Groups.lua"] = true -- see ns.FILES (Core.lua)
local Borders = {}
ns.Borders = Borders

local RuleKey = ns.Rules.RuleKey

-- The order's entries, and the entry (its position) holding each rule.
function Borders.Groups()
	local entries, byRule = ns.Rules.CopyOrder(), {}
	for pos, e in ipairs(entries) do
		for _, r in ipairs(e.rules or {}) do
			byRule[RuleKey(r.kind, r.key)] = pos
		end
	end
	return entries, byRule
end

-- An item's group: the position of the entry that decides it, or "gap" (not ordered yet: it lives in Free Space).
-- From Place.Resolve, which builds no tables: every layout asks this for every item. (byRule: Borders.Groups', unused
-- here; outside tools may still pass it.)
function Borders.GroupOf(item, byRule)
	return ns.Place.EntryAt(ns.Place.Resolve(item)) or "gap"
end
