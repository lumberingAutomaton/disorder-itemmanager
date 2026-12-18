-- Rules: the order, a list of entries top to bottom (each one or more rules: an item, a Custom, a flag, a group/part,
-- a group) with Free Space among them, and every edit of it. Where an item goes by it: Place.lua. Saves of it, and of
-- the options: Saves.lua. Undo and Redo: Undo.lua. The order is account-wide.
--
-- Saved (DisorderItemManagerDB), since the list version (user, 2026-11-28):
--   order          the list: { rules = { { kind, key }, ... } } per entry (Quest Items holds two rules), and one
--                  { divider = true }, Free Space. Items not ordered yet aren't stored: they attach to it.
--   itemNames      item ID -> name, learned whenever the game names an item, so an item entry never shows as
--                  "item 6218" when the game hasn't loaded it this session.
-- No backward compatibility (user, 2026-11-28): the weights format (weights, history, activeSaveId, ...) is
-- neither read nor converted nor cleared; those rules are backed up in the SedimentSort repo.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Rules.lua"] = true -- see ns.FILES (Core.lua)
local Rules = {}
ns.Rules = Rules

local FLAG_LABELS = { -- Title Case, like the game's own group names (user, 2026-11-25)
	equipmentSet = "Equipment Set",
	quest = "Quest Items",
	gray = "Gray Quality",
	unboundGear = "BoE Gear", -- equippable and not soulbound yet (internal name unboundGear)
}

-- Game data named in more than one place: the Hearthstone, and the Quest group, whose items go with the quest flag's in
-- one entry, Quest Items.
Rules.HEARTHSTONE = 6948
Rules.QUEST_CLASS = 12

-- Quest Items' two rules, as an entry holds them (a new table each time).
function Rules.QuestRules()
	return { { kind = "flag", key = "quest" }, { kind = "class", key = Rules.QUEST_CLASS } }
end

-- Is this rule one of Quest Items' two?
function Rules.IsQuestRule(r)
	return (r.kind == "flag" and r.key == "quest") or (r.kind == "class" and tonumber(r.key) == Rules.QUEST_CLASS)
end

local function DeepCopy(t)
	local copy = {}
	for k, v in pairs(t) do
		copy[k] = type(v) == "table" and DeepCopy(v) or v
	end
	return copy
end

-- The list as saved: entries with their rules, one Empty Space; nothing else (no positions, no "not ordered
-- yet" entry, no extra fields a caller may have added).
local function Clean(list)
	local out, divided = {}, false
	for _, e in ipairs(list) do
		if e.divider then
			if not divided then
				out[#out + 1] = { divider = true }
				divided = true
			end
		elseif e.rules then
			local rules = {}
			for _, r in ipairs(e.rules) do
				if r.kind ~= "default" then
					rules[#rules + 1] = { kind = r.kind, key = r.key }
				end
			end
			if #rules > 0 then
				out[#out + 1] = { rules = rules }
			end
		end
	end
	if not divided then
		out[#out + 1] = { divider = true }
	end
	return out
end

-- Watchers (Rules.Watch): told after every change to the order, from anywhere (an edit, Undo, Load, Reset), in the
-- order they asked: Undo.lua (a step), Saves.lua (which save is Active), the bag panel (lays the bag out again, a frame
-- later). Every change saves a new list, never edits the one in place (Place.lua's index relies on it).
local watchers = {}

function Rules.Watch(fn)
	watchers[#watchers + 1] = fn
end

local function Changed()
	for _, fn in ipairs(watchers) do
		ns.Safe(fn)
	end
end

function Rules.Init()
	local db = DisorderItemManagerDB
	db.order = Clean(db.order or {})
	db.itemNames = db.itemNames or {}
	Changed()
end

-- A flag's name, as an entry shows it.
function Rules.FlagLabel(flag)
	return FLAG_LABELS[flag] or flag
end

-- Item names (user, 2026-11-27: "runed copper rod named like item 2218"): the game names an item only once it
-- has loaded it this session, so every name we see is kept.
function Rules.RememberName(itemID, name)
	local names = DisorderItemManagerDB.itemNames
	if itemID and name and names and names[itemID] ~= name then
		names[itemID] = name
	end
end

function Rules.ItemName(itemID)
	local names = DisorderItemManagerDB.itemNames
	return names and names[itemID]
end

-- Is anything ordered (any entry besides the Empty Space)?
function Rules.HasEntries()
	for _, e in ipairs(DisorderItemManagerDB.order) do
		if e.rules then
			return true
		end
	end
	return false
end


-- Comparing -------------------------------------------------------------------------------------------------------

-- The same text for the same contents, whatever order pairs() visits them in (saves and Undo compare setups so).
function Rules.Serialize(v)
	if type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in pairs(v) do
		keys[#keys + 1] = k
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = tostring(k) .. "=" .. Rules.Serialize(v[k])
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

-- An order's key: the same for the same order as saved. Kept per order table: an order is never edited in place (see
-- Watchers below), so its key can't go stale; the Saves view asks for every save's on each redraw.
local keys = setmetatable({}, { __mode = "k" })
function Rules.OrderKey(order)
	if not order then
		return Rules.Serialize(Clean({}))
	end
	local key = keys[order]
	if not key then
		key = Rules.Serialize(Clean(order))
		keys[order] = key
	end
	return key
end

-- Free Space and the unset items --------------------------------------------------------------------------------

local function FindRule(list, kind, key)
	for i, e in ipairs(list) do
		if e.rules then
			for j, r in ipairs(e.rules) do
				if r.kind == kind and r.key == key then
					return i, j
				end
			end
		end
	end
end

local function DividerIndex(list)
	for i, e in ipairs(list) do
		if e.divider then
			return i
		end
	end
end

local function TakeOut(list, kind, key)
	local i, j = FindRule(list, kind, key)
	if i then
		table.remove(list[i].rules, j)
		if #list[i].rules == 0 then
			table.remove(list, i)
		end
	end
end

-- Everything not ordered yet (the "default" rule) is attached to the Empty Space, on its own entry, on the side
-- that has items: just below it when nothing is above it, else just above it. It isn't a row you move (user,
-- 2026-11-24/25: a movable "Everything else" put random stuff among the packed items).
function Rules.PinDefault(list)
	TakeOut(list, "default")
	local rung = { rules = { { kind = "default" } } }
	local d = DividerIndex(list)
	if d == 1 then
		table.insert(list, 2, rung)
	else
		table.insert(list, d, rung)
	end
	return list
end

-- Runs fn with `list` standing in for the order, then puts the real one back: what an edit would do, without making
-- it (the Custom editor's preview). Not a change, so not a step for Undo.
function Rules.TryOrder(list, fn)
	local db = DisorderItemManagerDB
	local order = db.order
	db.order = Clean(list)
	local ok, err = pcall(fn)
	db.order = order
	if not ok then
		error(err, 0)
	end
end

-- A copy of the order, as saved, and saving one (each a change: one Undo step).
function Rules.CopyOrder()
	return Clean(DisorderItemManagerDB.order)
end

function Rules.SetOrder(list)
	DisorderItemManagerDB.order = Clean(list)
	Changed()
end

-- Editing ---------------------------------------------------------------------------------------------------------
-- Every edit of the order goes through here, on the list as saved. Positions are places in that list, which is also
-- the bag panel's list: entries and Free Space, top to bottom (the unset items' entry isn't one: it's attached to Free
-- Space, PinDefault). Free Space's position is the layout (user, 2026-11-25): entries above it pack from the top,
-- entries below it from the bottom. Each edit is one change, so one Undo step.

-- A rule's key, the same everywhere: "class:7", "flag:quest", "custom:n::well fed:".
function Rules.RuleKey(kind, key)
	return kind .. ":" .. tostring(key)
end

-- The order as the panel lists it: a copy, with the unset items' entry attached to Free Space.
function Rules.RankingList()
	return Rules.PinDefault(DeepCopy(DisorderItemManagerDB.order))
end

-- Move an entry, or Free Space, from one place to another (`to` is where it ends up: drag and drop). Returns true if
-- it moved.
function Rules.MoveRow(from, to)
	local list = Rules.CopyOrder()
	if from < 1 or from > #list or to < 1 or to > #list or from == to then
		return false
	end
	local e = table.remove(list, from)
	table.insert(list, to, e)
	Rules.SetOrder(list)
	return true
end

-- Take the entry at pos out (dragged off the panel, or Remove). Free Space can't be. Returns true if it went.
function Rules.RemoveEntry(pos)
	local list = Rules.CopyOrder()
	local e = list[pos]
	if not (e and e.rules) then
		return false
	end
	table.remove(list, pos)
	Rules.SetOrder(list)
	return true
end

-- Combine: the entry at `from` joins the one at `to`, its rules after the other's. Returns true if it did.
function Rules.Combine(from, to)
	local list = Rules.CopyOrder()
	local a, b = list[from], list[to]
	if from == to or not (a and a.rules and b and b.rules) then
		return false
	end
	for _, r in ipairs(a.rules) do
		table.insert(b.rules, r)
	end
	table.remove(list, from)
	Rules.SetOrder(list)
	return true
end

-- Split: a combined entry becomes one entry per rule, in its place, in its order. Returns true if it did.
function Rules.Split(pos)
	local list = Rules.CopyOrder()
	local e = list[pos]
	if not (e and e.rules and #e.rules >= 2) then
		return false
	end
	table.remove(list, pos)
	for k = #e.rules, 1, -1 do
		table.insert(list, pos, { rules = { e.rules[k] } })
	end
	Rules.SetOrder(list)
	return true
end

-- The order with `rules` added as one entry, without saving it: into the gap after place `at`
-- ({ type = "gap", at = n }, 0 for above the first), or onto the entry at `pos` after its rules
-- ({ type = "onto", pos = n }). nil if the target is neither. Save it with SetOrder, or try it with TryOrder (the Custom
-- editor's preview).
function Rules.WithAdded(target, rules)
	local list, copy = Rules.CopyOrder(), {}
	for _, r in ipairs(rules) do
		copy[#copy + 1] = { kind = r.kind, key = r.key }
	end
	if target.type == "onto" then
		local into = list[target.pos]
		if not (into and into.rules) then
			return nil
		end
		for _, r in ipairs(copy) do
			table.insert(into.rules, r)
		end
	elseif target.type == "gap" then
		table.insert(list, target.at + 1, { rules = copy })
	else
		return nil
	end
	return list
end
