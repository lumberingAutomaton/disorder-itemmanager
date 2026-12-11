-- Rules: the Ordering, a list of entries top to bottom, and what decides each item's place.
-- An item's place is the position of the entry that decides it, most specific match first:
--   item > Custom (Custom.lua; the higher entry first) > flags (Equipment Set > Quest Items > Gray Quality >
--   BoE Gear) > group/part > group > not ordered yet
-- Inside a combined entry, the first rule's items sit nearest the edge that side fills from (Index).
-- The Empty Space is an entry too: entries above it pack from the top, entries below it from the bottom, and
-- items not ordered yet stay next to it (PinDefault). Rules are account-wide.
--
-- Saved (DisorderItemManagerDB), since the list version (user, 2026-11-28; docs/HISTORY.md, Phase 4):
--   order          the list: { rules = { { kind, key }, ... } } per entry (Quest Items holds two rules), and one
--                  { divider = true }, the Empty Space. Items not ordered yet aren't stored: they attach to it.
--   orderHistory   History (below), each entry holding an order. orderActiveId, orderPreviousId, orderNextId.
--   itemNames      item ID -> name, learned whenever the game names an item, so an item entry never shows as
--                  "item 6218" when the game hasn't loaded it this session.
--   keepOut        Keep out of special bags (Bags.lua).
-- No backward compatibility (user, 2026-11-28): the weights format (weights, history, activeSaveId, ...) is
-- neither read nor converted nor cleared; those rules are backed up in the SedimentSort repo.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Rules.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Rules = {}
ns.Rules = Rules

-- Text.lua (the words) is new in 0.17.1, and a /reload doesn't load new files. Without it, words show as
-- their keys instead of erroring, and the login check says to restart the game.
if not ns.L then
	ns.L = function(key) return key end
	ns.Noun, ns.Btn = ns.L, ns.L
end

-- Equipment set comes first: if you put something in a set, you're keeping it, even if it's gray.
local FLAG_ORDER = { "equipmentSet", "quest", "gray", "unboundGear" }
local FLAG_LABELS = { -- Title Case, like the game's own group names (user, 2026-11-25)
	equipmentSet = "Equipment Set",
	quest = "Quest Items",
	gray = "Gray Quality",
	unboundGear = "BoE Gear", -- equippable and not soulbound yet (internal name unboundGear)
}

-- Equip locations that don't count as gear for the BoE gear flag.
local NOT_GEAR = {
	[""] = true,
	INVTYPE_NON_EQUIP_IGNORE = true,
	INVTYPE_BAG = true,
	INVTYPE_QUIVER = true,
	INVTYPE_AMMO = true,
}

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

-- Where each rule sits: position in the list with the unordered items attached (PinDefault), built once per
-- change. Resolve runs for every item on every planning pass, so it only looks things up here.
local index
local NoteChange -- Undo and Redo, below: every change while the window is open is a step

local function Changed()
	index = nil
	NoteChange()
end

function Rules.Init()
	local db = DisorderItemManagerDB
	db.order = Clean(db.order or {})
	db.itemNames = db.itemNames or {}
	Changed()
	Rules.PurgeDeleted() -- deletes not undone before the last logout
	Rules.NoteActive()
end

-- For the settings panel: flags in priority order with their labels.
Rules.FLAG_ORDER = FLAG_ORDER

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

-- Do these rules say anything (an entry, or a keep-out rule)?
function Rules.HasRules()
	if Rules.HasEntries() then
		return true
	end
	local ko = DisorderItemManagerDB.keepOut
	return ko ~= nil and ((ko.items and next(ko.items)) or (ko.subclasses and next(ko.subclasses))) and true or false
end

-- History ------------------------------------------------------------------------------------
-- A safety net of the rules (the order and keep-out), newest first, in DisorderItemManagerDB.orderHistory.
-- Two kinds of entry (user, 2026-11-25; a design with named rulesets was parked as "Profiles"):
--   Created:  made by Start Fresh. Always a new entry, even if identical to another.
--   Snapshot: made automatically at logout (and /reload), before Load and Start Fresh; only if no entry
--             already holds the rules in use.
-- Each entry: { id, kind, character, time, pinned, deleted, order, keepOut }. One entry can be pinned: it's
-- listed first and never dropped. Of the rest, the newest 20 are kept. A delete only marks the entry (the row
-- shows Undo) until the settings window closes (PurgeDeleted). Timing isn't part of an entry. Titles: "Rook —
-- Snapshot — Nov 25, 10:32" (EntryTitle).
local HISTORY_KEEP = 20

-- The same text for the same contents, whatever order pairs() visits them in.
local function Serialize(v)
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
		parts[#parts + 1] = tostring(k) .. "=" .. Serialize(v[k])
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function VersionKey(order, keepOut)
	keepOut = keepOut or {}
	return Serialize(Clean(order or {})) .. "|"
		.. Serialize({ items = keepOut.items or {}, subclasses = keepOut.subclasses or {} })
end

local function CurrentKey()
	return VersionKey(DisorderItemManagerDB.order, DisorderItemManagerDB.keepOut)
end

local function Now()
	return date("%Y-%m-%d %H:%M")
end

-- The character entries are labelled with (set at login; rules themselves are account-wide).
function Rules.SetCharacter(name)
	Rules.character = name
end

function Rules.History()
	DisorderItemManagerDB.orderHistory = DisorderItemManagerDB.orderHistory or {}
	return DisorderItemManagerDB.orderHistory
end

-- Are these the rules in use now?
function Rules.IsCurrent(entry)
	return VersionKey(entry.order, entry.keepOut) == CurrentKey()
end

local function Prune(h)
	local unpinned, i = 0, 1
	while i <= #h do
		if h[i].pinned then
			i = i + 1
		else
			unpinned = unpinned + 1
			if unpinned > HISTORY_KEEP then
				table.remove(h, i)
			else
				i = i + 1
			end
		end
	end
end

-- The entry holding the rules in use, if any (the newest such).
function Rules.ActiveSave()
	for _, e in ipairs(Rules.History()) do
		if not e.deleted and Rules.IsCurrent(e) then
			return e
		end
	end
end

local function SaveById(id)
	if id then
		for _, e in ipairs(Rules.History()) do
			if e.id == id and not e.deleted then
				return e
			end
		end
	end
end

-- Which entry is Active, and which was Active before it (Previous: what you'd roll back to). Kept by id
-- (orderActiveId / orderPreviousId; table references don't survive a reload), updated whenever the rules or
-- History change. While the rules match no entry (edited, not saved yet), the last Active one stays recorded,
-- so it's Previous: the rules from before the edits.
function Rules.NoteActive()
	local db = DisorderItemManagerDB
	local a = Rules.ActiveSave()
	if a and a.id ~= db.orderActiveId then
		db.orderPreviousId = db.orderActiveId
		db.orderActiveId = a.id
	end
end

local function AddEntry(kind)
	local db = DisorderItemManagerDB
	local h = Rules.History()
	db.orderNextId = (db.orderNextId or 0) + 1
	table.insert(h, 1, {
		id = db.orderNextId,
		kind = kind,
		character = Rules.character,
		time = Now(),
		order = Clean(db.order),
		keepOut = db.keepOut and DeepCopy(db.keepOut) or nil,
	})
	Prune(h)
	Rules.NoteActive()
	return h[1]
end

-- A Snapshot of the rules in use, unless an entry already holds them (then that one is returned second) or
-- there are no rules at all.
function Rules.Snapshot()
	local same = Rules.ActiveSave()
	if same then
		Rules.NoteActive()
		return nil, same
	end
	if not Rules.HasRules() then
		return nil
	end
	return AddEntry("snapshot")
end

-- A Created entry (Start Fresh): always new.
function Rules.Created()
	return AddEntry("created")
end

-- One pin at a time: pinning an entry unpins any other (user, 2026-11-25).
function Rules.Pin(entry)
	for _, e in ipairs(Rules.History()) do
		e.pinned = nil
	end
	entry.pinned = true
end

function Rules.Unpin(entry)
	entry.pinned = nil
end

-- History as the section lists it: the pinned entry first, then the rest newest first. Entries waiting to be
-- deleted stay in place (shown greyed, with Undo).
function Rules.HistoryForDisplay()
	local list, pinned = {}, nil
	for _, e in ipairs(Rules.History()) do
		if e.pinned and not pinned then
			pinned = e
		else
			list[#list + 1] = e
		end
	end
	if pinned then
		table.insert(list, 1, pinned)
	end
	return list
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- "2026-11-25 10:32" -> "Nov 25, 10:32".
local function ShortTime(t)
	local _, m, d, hm = (t or ""):match("^(%d+)%-(%d+)%-(%d+) (%d+:%d+)$")
	if not m then
		return t or "?"
	end
	return ("%s %d, %s"):format(MONTHS[tonumber(m)] or m, tonumber(d), hm)
end

-- "Rook — Snapshot — Nov 25, 10:32". Older entries without kind/character show their name or reason.
function Rules.EntryTitle(entry)
	local parts = {}
	if entry.character then
		parts[#parts + 1] = entry.character
	elseif entry.name or entry.reason then
		parts[#parts + 1] = entry.name or entry.reason
	end
	parts[#parts + 1] = ns.L(entry.kind == "created" and "EntryCreated" or "EntrySnapshot")
	parts[#parts + 1] = ShortTime(entry.time)
	return table.concat(parts, " — ")
end

-- x marks an entry; Undo unmarks it; closing the settings window removes the marked ones for good.
function Rules.DeleteVersion(entry)
	entry.deleted = true
end

function Rules.UndeleteVersion(entry)
	entry.deleted = nil
end

function Rules.PurgeDeleted()
	local h = Rules.History()
	for i = #h, 1, -1 do
		if h[i].deleted then
			table.remove(h, i)
		end
	end
end

-- What you'd roll back to (History marks it Previous): the entry that was Active before the current one; or,
-- while the rules match no entry, the last Active one. Falls back to the newest entry that isn't in use.
function Rules.PreviousSave()
	Rules.NoteActive()
	local active = Rules.ActiveSave()
	local p = SaveById(active and DisorderItemManagerDB.orderPreviousId or DisorderItemManagerDB.orderActiveId)
	if p and not Rules.IsCurrent(p) then
		return p
	end
	for _, e in ipairs(Rules.History()) do
		if not e.deleted and not Rules.IsCurrent(e) then
			return e
		end
	end
end

-- Put an entry's rules back. The rules in use get a Snapshot first (if not saved), so loading can be undone.
function Rules.LoadVersion(entry)
	Rules.Snapshot()
	DisorderItemManagerDB.order = Clean(entry.order or {})
	DisorderItemManagerDB.keepOut = entry.keepOut and DeepCopy(entry.keepOut) or nil
	Changed()
	Rules.NoteActive()
end

-- How an entry reads in a list: "23 ordered, 1 held out" (no numbers: hovering the entry lists the order).
function Rules.VersionSummary(entry)
	local n = 0
	for _, e in ipairs(entry.order or {}) do
		n = n + (e.rules and #e.rules or 0)
	end
	local ko, k = entry.keepOut or {}, 0
	for _, t in ipairs({ ko.items or {}, ko.subclasses or {} }) do
		for _ in pairs(t) do
			k = k + 1
		end
	end
	local text = ("%d ordered"):format(n)
	if k > 0 then
		text = text .. (", %d held out"):format(k) -- short: the row has little room; hover lists them
	end
	return text
end

-- Start Fresh: a Snapshot of the rules (if not saved), then an empty order (just the Empty Space) and no
-- keep-out rules.
function Rules.ClearAll()
	Rules.Snapshot()
	DisorderItemManagerDB.order = { { divider = true } }
	DisorderItemManagerDB.keepOut = nil
	Changed()
	Rules.NoteActive()
end

-- Undo and Redo ---------------------------------------------------------------------------------
-- For everything in the window (user, 2026-12-03): the order and what's held out. Each change while the window is
-- open puts the rules from before it on the Undo stack; Undo and Redo step back and forth; a new change clears
-- Redo. Both stacks go when the window closes. A step is the whole set of rules, compared by VersionKey, so an
-- edit that changes nothing isn't one.
local UNDO_KEEP = 200
local back, ahead, now -- the Undo stack, the Redo stack, the rules as they are (nil: the window is closed)

local function State()
	local db = DisorderItemManagerDB
	return { order = Clean(db.order), keepOut = db.keepOut and DeepCopy(db.keepOut) or nil, key = CurrentKey() }
end

NoteChange = function()
	if not now then
		return
	end
	local s = State()
	if s.key == now.key then
		return
	end
	back[#back + 1] = now
	if #back > UNDO_KEEP then
		table.remove(back, 1)
	end
	ahead, now = {}, s
end
Rules.NoteChange = NoteChange -- for changes made outside this file (Bags.SetKeepOut)

local function Restore(s)
	now = s -- first, so the write below isn't a step of its own
	DisorderItemManagerDB.order = Clean(s.order)
	DisorderItemManagerDB.keepOut = s.keepOut and DeepCopy(s.keepOut) or nil
	Changed()
	Rules.NoteActive()
end

-- The window opens: a fresh start, nothing to undo. It closes: both stacks go.
function Rules.UndoStart()
	back, ahead, now = {}, {}, State()
end

function Rules.UndoStop()
	back, ahead, now = nil, nil, nil
end

function Rules.CanUndo()
	return back ~= nil and #back > 0
end

function Rules.CanRedo()
	return ahead ~= nil and #ahead > 0
end

function Rules.Undo()
	if Rules.CanUndo() then
		ahead[#ahead + 1] = now
		Restore(table.remove(back))
		return true
	end
end

function Rules.Redo()
	if Rules.CanRedo() then
		back[#back + 1] = now
		Restore(table.remove(ahead))
		return true
	end
end

-- Rule positions -----------------------------------------------------------------------------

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

local SUB_PLACE = 0.001 -- a rule's step inside its entry: entries hold far fewer than 1000 rules

local function Index()
	if index then
		return index
	end
	local list = Rules.PinDefault(DeepCopy(DisorderItemManagerDB.order))
	index = { item = {}, custom = {}, customs = {}, flag = {}, subclass = {}, class = {} }
	local below = false
	for pos, e in ipairs(list) do
		if e.divider then
			index.emptySpace = pos
			below = true
		else
			-- Inside a combined entry, its first rule's items sit nearest the edge that side fills from (user,
			-- 2026-12-03: "Hearthstone, Cozy Sleeping Bag" keeps the Hearthstone in the corner): a sub-place per rule,
			-- mirrored below the Empty Space, since the last place there is the bottom slot.
			local n = #e.rules
			for k, r in ipairs(e.rules) do
				local place = pos + (below and n - k or k - 1) * SUB_PLACE
				if r.kind == "default" then
					index.default = place
				else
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

-- The Empty Space's position: entries before it pack from the top, entries after it from the bottom.
function Rules.EmptySpace()
	return Index().emptySpace
end

-- Which flags this item carries, in priority order.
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
Rules.ItemFlags = ItemFlags

-- Returns every level of the cascade for this item, most specific first:
-- { { kind, key, label, place = position or nil, applies = bool }, ... }
-- plus the index of the winning level. place is the position of the entry holding that rule, if any.
function Rules.Explain(item)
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
		Add("flag", flag, FLAG_LABELS[flag], at.flag[flag], flags[flag] or false)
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

-- The same answer as Explain, without building any tables: the sort calls this for every item on every
-- planning pass. Returns the position of the deciding entry. An item entry learns the item's name here too.
function Rules.Resolve(item)
	local at = Index()
	local v = at.item[item.itemID]
	if v ~= nil then
		Rules.RememberName(item.itemID, item.name)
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

-- Does this item have a rule of its own (anything but "not ordered yet")? Outlined orange in the bags if not.
function Rules.HasOwnRule(item)
	local levels, winner = Rules.Explain(item)
	return levels[winner].kind ~= "default"
end

-- Runs fn with `list` standing in for the order, then puts the real one back: what an edit would do, without making
-- it (the Custom editor's preview). Not a change, so not a step for Undo.
function Rules.TryOrder(list, fn)
	local db = DisorderItemManagerDB
	local order, saved = db.order, index
	db.order, index = Clean(list), nil
	local ok, err = pcall(fn)
	db.order, index = order, saved
	if not ok then
		error(err, 0)
	end
end

-- A copy of the order, and putting one back (the checks in dev/).
function Rules.CopyOrder()
	return Clean(DisorderItemManagerDB.order)
end

function Rules.SetOrder(list)
	DisorderItemManagerDB.order = Clean(list)
	Changed()
end

-- Ordering ---------------------------------------------------------------------------------------
-- The Ordering list works on the order as entries ("rungs"), with the unordered items' entry attached to the
-- Empty Space (PinDefault). Its position is the layout (user, 2026-11-25): at the top, everything packs toward the
-- bottom; at the bottom, everything packs from the top; in between, the gap is in the middle.

-- The order as a list to edit: a copy, with the unordered items attached to the Empty Space.
function Rules.RankingList()
	return Rules.PinDefault(DeepCopy(DisorderItemManagerDB.order))
end

-- Save an edited list (the unordered items' entry and any extra fields are dropped).
function Rules.WriteRankingList(list)
	DisorderItemManagerDB.order = Clean(list)
	Changed()
end

-- Take one rule out of the order (x on a row takes out each of its rules).
function Rules.RemoveRule(kind, key)
	local list = DeepCopy(DisorderItemManagerDB.order)
	TakeOut(list, kind, key)
	Rules.WriteRankingList(list)
end

-- Move the Empty Space one row up (dir -1) or down (+1) past the next entry. Returns true if it moved.
function Rules.MoveEmptySpace(dir)
	local list = Rules.RankingList()
	TakeOut(list, "default")
	local d = DividerIndex(list)
	local j = d + dir
	if j < 1 or j > #list then
		return false
	end
	list[d], list[j] = list[j], list[d]
	Rules.WriteRankingList(list)
	return true
end

-- Can the Empty Space move that way (is there a row other than the unset items to pass)?
function Rules.CanMoveEmptySpace(dir)
	local list = Rules.RankingList()
	TakeOut(list, "default")
	local j = DividerIndex(list) + dir
	return j >= 1 and j <= #list
end

-- Select Mode's pick, and the popup's Add: give a rule its own row right above the row that decides this item
-- today, so the sort barely changes until it's moved (for an unset item, next to the unset items by the Empty
-- Space). Returns false if the rule already has a row.
function Rules.AddRuleAbove(kind, key, item)
	local list = Rules.RankingList()
	if FindRule(list, kind, key) then
		return false
	end
	local levels, winner = Rules.Explain(item)
	local deciding = levels[winner]
	local at = FindRule(list, deciding.kind, deciding.key)
	if deciding.kind == "default" and at > DividerIndex(list) then
		at = at + 1 -- unset items below the Empty Space: just after them
	end
	table.insert(list, at, { rules = { { kind = kind, key = key } } })
	if kind == "item" then
		Rules.RememberName(key, item.name)
	end
	Rules.WriteRankingList(list)
	return true
end

-- Widening a pick: the new rule takes the old one's place in its row (all Cloth where Mageweave Cloth was).
-- If the new rule already has a row, the old one just goes.
function Rules.ReplaceRule(oldKind, oldKey, newKind, newKey)
	local list = Rules.RankingList()
	local i, j = FindRule(list, oldKind, oldKey)
	if not i then
		return
	end
	if FindRule(list, newKind, newKey) then
		TakeOut(list, oldKind, oldKey)
	else
		list[i].rules[j] = { kind = newKind, key = newKey }
	end
	Rules.WriteRankingList(list)
end

-- Start Fresh's order (user, 2026-11-27: just Hearthstone, the Empty Space and Gray Quality; 2026-11-28: plus the
-- basic groups, since with the partial order a group that isn't ordered keeps its items where they are). Places as
-- in the 2026-11-25 default: what you use near the top, quest items and BoE gear just above the Empty Space, gear,
-- recipes and trade goods below it, gray last. Everything else isn't ordered yet and sits next to the Empty Space.
function Rules.DefaultOrder()
	Rules.WriteRankingList({
		{ rules = { { kind = "item", key = 6948 } } },          -- Hearthstone
		{ rules = { { kind = "subclass", key = "0:1" } } },     -- Consumable/Potions
		{ rules = { { kind = "subclass", key = "0:7" } } },     -- Consumable/Bandages
		{ rules = { { kind = "class", key = 0 } } },            -- Consumable
		{ rules = { { kind = "flag", key = "quest" }, { kind = "class", key = 12 } } }, -- Quest Items: both quest rules
		{ rules = { { kind = "flag", key = "unboundGear" } } }, -- BoE Gear
		{ divider = true },
		{ rules = { { kind = "class", key = 2 } } },            -- Weapon
		{ rules = { { kind = "class", key = 4 } } },            -- Armor
		{ rules = { { kind = "class", key = 9 } } },            -- Recipe
		{ rules = { { kind = "class", key = 7 } } },            -- Trade Goods
		{ rules = { { kind = "flag", key = "gray" } } },        -- Gray Quality
	})
end

-- Move a row (any rung but the unset items', or the Empty Space) to a new place among the rows shown: drag
-- and drop in the Order list. from / to are positions in the list without the unset items' rung; to is where it ends
-- up. The unset items re-attach to the Empty Space on the write.
function Rules.MoveRow(from, to)
	local list = Rules.RankingList()
	TakeOut(list, "default")
	if from < 1 or from > #list or to < 1 or to > #list or from == to then
		return false
	end
	local e = table.remove(list, from)
	table.insert(list, to, e)
	Rules.WriteRankingList(list)
	return true
end
