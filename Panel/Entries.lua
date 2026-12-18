-- Entries: the order's entries as the bag panel's list shows them (List.lua, SortingView.lua): their names (each a
-- part per rule, Quest Items' two rules one part), their row ids, and Remove, Combine and Split by row id. The edits
-- themselves are Rules' (Rules.lua, "Editing"). Items not ordered yet stay attached to Free Space (Rules.PinDefault).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Entries.lua"] = true -- see ns.FILES (Core.lua)
local Entries = {}
ns.Entries = Entries

local GAP_ID = "gap" -- Free Space's row id
Entries.GAP_ID = GAP_ID

-- Entries -----------------------------------------------------------------------------------------------

-- An entry's parts, as named: { label, icon, rules }, one a rule, but the Quest Items row's quest flag and Quest
-- category one part, "Quest Items"; anything combined into it follows it (user, 2026-12-15: a combined Quest Items
-- showed only "Quest Items").
local function EntryParts(e)
	local quest
	for _, r in ipairs(e.rules) do
		if r.kind == "flag" and r.key == "quest" then
			quest = { label = ns.Rules.FlagLabel("quest"), rules = { r } }
		end
	end
	local parts = {}
	for _, r in ipairs(e.rules) do
		if quest and r.kind == "flag" and r.key == "quest" then
			parts[#parts + 1] = quest
		elseif quest and r.kind == "class" and tonumber(r.key) == ns.Rules.QUEST_CLASS then
			quest.rules[#quest.rules + 1] = r
		else
			local label, ic = ns.Names.Rule(r.kind, r.key)
			parts[#parts + 1] = { label = label, icon = ic, rules = { r } }
		end
	end
	return parts
end
Entries.EntryParts = EntryParts

local function EntryLabel(e)
	local names, icon = {}, nil
	for _, p in ipairs(EntryParts(e)) do
		names[#names + 1] = p.label
		icon = icon or p.icon
	end
	return table.concat(names, ", "), icon
end
Entries.EntryLabel = EntryLabel

-- The unset items' entry (Rules.PinDefault): attached to Free Space, never a row of its own.
function Entries.IsUnset(e)
	return e.rules and #e.rules == 1 and e.rules[1].kind == "default"
end

local function RowId(e)
	if e.divider then
		return GAP_ID
	end
	return ns.Rules.RuleKey(e.rules[1].kind, e.rules[1].key)
end
Entries.RowId = RowId

-- The place of the row with this id (Rules' positions: entries and Free Space, top to bottom), and its entry.
local function PositionOf(id)
	for i, e in ipairs(ns.Rules.CopyOrder()) do
		if RowId(e) == id then
			return i, e
		end
	end
end
Entries.PositionOf = PositionOf

-- Changing the order ------------------------------------------------------------------------------------
-- By row id, as the panel knows its rows; the edits themselves are Rules' (Rules.lua, "Editing").

-- An entry dragged out (off the bag panel) goes at once (user, 2026-12-03: dragging in adds,
-- dragging out removes), all its rules in one change, so one Undo brings it back. Its items fall back to the next
-- broader rule, or to not ordered.
local function Remove(id)
	local pos = PositionOf(id)
	if pos then
		ns.Rules.RemoveEntry(pos)
	end
end
Entries.Remove = Remove

-- Entry `fromId`'s rules join entry `toId`, after its own; one change, so one Undo splits them again. (The bag panel
-- asks first, with its menu.)
function Entries.Combine(fromId, toId)
	local from, to = PositionOf(fromId), PositionOf(toId)
	if from and to then
		ns.Rules.Combine(from, to)
	end
end

-- A combined entry's rules each become an entry of their own, in its place, in the order they were added (user,
-- 2026-12-03: a right-click, then Split). One change, so one Undo joins them again.
function Entries.Split(id)
	local pos = PositionOf(id)
	if pos then
		ns.Rules.Split(pos)
	end
end
