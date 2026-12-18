-- Saves: a safety net of setups, the order (Rules.lua) and its options, newest first, in
-- DisorderItemManagerDB.orderHistory (the bag panel's Saves view: SavesView.lua). Two kinds (user, 2026-11-25; named
-- rulesets were parked as "Profiles"):
--   Created:  made by Reset all settings. Always a new save, even if identical to another.
--   Snapshot: made by itself at logout (and /reload), and before a Load or a Reset; only if no save already holds the
--             setup in use.
-- Each save: { id, kind, character, who, options, time, pinned, deleted, order }. One can be pinned: listed first and
-- never dropped. Of the rest, the newest HISTORY_KEEP are kept. A delete only marks a save (shown greyed, a click
-- brings it back) until the panel closes (PurgeDeleted). No compatibility for older saves (user, 2026-12-17).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Saves.lua"] = true -- see ns.FILES (Core.lua)
local Saves = {}
ns.Saves = Saves
local Rules = ns.Rules

local HISTORY_KEEP = 20

-- Options ---------------------------------------------------------------------------------------------------------

-- The options a save holds with its order (step 5b, 2026-12-16: "saves store everything"). nil is each one's default.
Saves.OPTION_KEYS = { "mergeStacks", "categoryBorders", "categoryBordersShow", "hideGameQuestBorders" }

function Saves.CurrentOptions()
	local db, out = DisorderItemManagerDB, {}
	for _, k in ipairs(Saves.OPTION_KEYS) do
		out[k] = db[k]
	end
	return out
end

local function OptionsKey(opts)
	return Rules.Serialize(opts or {})
end

-- Put a save's options in place. A look that isn't installed any more (looks are files, which can be taken out:
-- user, 2026-12-16) keeps the current one. Saves.OptionsApplied (Options.lua) redraws what shows them.
function Saves.ApplyOptions(opts)
	local db = DisorderItemManagerDB
	for _, k in ipairs(Saves.OPTION_KEYS) do
		local v = opts[k]
		if not (k == "categoryBorders" and v ~= nil and ns.Borders and not ns.Borders.Look(v)) then
			db[k] = v
		end
	end
	if Saves.OptionsApplied then
		Saves.OptionsApplied()
	end
end

-- Whose save ------------------------------------------------------------------------------------------------------

-- A character's full name: on Forever UnitName gives the first name and the surname apart (elsewhere the second is the
-- realm), joined by the game's own separator, a space if it has none. Two characters can share a first name (user,
-- 2026-12-16), so saves keep the full name.
function Saves.FullName(unit)
	local first, surname = UnitName(unit)
	if type(surname) ~= "string" or surname:match("^%s*$") then
		return first
	end
	local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
	local sep = type(consts) == "table" and consts.CHARACTERNAME_SURNAME_SEPARATOR
	return first .. (type(sep) == "string" and sep ~= "" and sep or " ") .. surname:match("^%s*(.-)%s*$")
end

-- Faction, race, sex and class, as the game names them: the Saves view's icons for a save.
function Saves.WhoIs(unit)
	local _, race = UnitRace(unit)
	local _, class = UnitClass(unit)
	return { faction = UnitFactionGroup(unit), race = race, sex = UnitSex(unit), class = class }
end

-- The character saves are labelled with (set at login; the order itself is account-wide): the full name, and `info`
-- (faction, race, sex, class, as the game names them) for the icons the Saves view gives each save (user, 2026-12-16).
function Saves.SetCharacter(name, info)
	Saves.character, Saves.who = name, info
end

-- Whose save it is, as it kept it: { faction, race, sex, class }, or nil.
function Saves.CharacterInfo(entry)
	return entry and entry.who
end

-- History ---------------------------------------------------------------------------------------------------------

function Saves.History()
	DisorderItemManagerDB.orderHistory = DisorderItemManagerDB.orderHistory or {}
	return DisorderItemManagerDB.orderHistory
end

-- Is this save the setup in use now: its order and its options?
function Saves.IsCurrent(entry)
	return Rules.OrderKey(entry.order) == Rules.OrderKey(DisorderItemManagerDB.order)
		and OptionsKey(entry.options) == OptionsKey(Saves.CurrentOptions())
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

-- The save holding the setup in use, if any (the newest such).
function Saves.ActiveSave()
	for _, e in ipairs(Saves.History()) do
		if not e.deleted and Saves.IsCurrent(e) then
			return e
		end
	end
end

local function SaveById(id)
	if id then
		for _, e in ipairs(Saves.History()) do
			if e.id == id and not e.deleted then
				return e
			end
		end
	end
end

-- Which save is Active, and which was Active before it (Previous: what you'd roll back to). Kept by id (orderActiveId,
-- orderPreviousId; table references don't survive a reload), noted whenever the order or the saves change. While the
-- setup matches no save (edited, not saved yet), the last Active one stays noted, so it's Previous: the setup from
-- before the edits.
function Saves.NoteActive()
	local db = DisorderItemManagerDB
	local a = Saves.ActiveSave()
	if a and a.id ~= db.orderActiveId then
		db.orderPreviousId = db.orderActiveId
		db.orderActiveId = a.id
	end
end

Rules.Watch(Saves.NoteActive)

-- At load: deletes not undone before the last logout go; Active noted.
function Saves.Init()
	Saves.PurgeDeleted()
	Saves.NoteActive()
end

local function AddEntry(kind)
	local db = DisorderItemManagerDB
	local h = Saves.History()
	db.orderNextId = (db.orderNextId or 0) + 1
	table.insert(h, 1, {
		id = db.orderNextId,
		kind = kind,
		character = Saves.character,
		who = Saves.who,
		options = Saves.CurrentOptions(),
		time = date("%Y-%m-%d %H:%M"),
		order = Rules.CopyOrder(),
	})
	Prune(h)
	Saves.NoteActive()
	return h[1]
end

-- A Snapshot of the setup in use, unless a save already holds it (then that one is returned second) or there's
-- nothing to keep (no entries, every option its default).
function Saves.Snapshot()
	for _, e in ipairs(Saves.History()) do
		if not e.deleted and Saves.IsCurrent(e) then
			Saves.NoteActive()
			return nil, e
		end
	end
	if not Rules.HasEntries() and not next(Saves.CurrentOptions()) then
		return nil
	end
	return AddEntry("snapshot")
end

-- A Created save (Reset all settings): always new.
function Saves.Created()
	return AddEntry("created")
end

-- One pin at a time: pinning a save unpins any other (user, 2026-11-25).
function Saves.Pin(entry)
	for _, e in ipairs(Saves.History()) do
		e.pinned = nil
	end
	entry.pinned = true
end

function Saves.Unpin(entry)
	entry.pinned = nil
end

-- The saves as the Saves view lists them: the pinned one first, then the rest newest first. Saves waiting to be
-- deleted stay in place (shown greyed).
function Saves.HistoryForDisplay()
	local list, pinned = {}, nil
	for _, e in ipairs(Saves.History()) do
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
function Saves.ShortTime(t)
	local _, m, d, hm = (t or ""):match("^(%d+)%-(%d+)%-(%d+) (%d+:%d+)$")
	if not m then
		return t or "?"
	end
	return ("%s %d, %s"):format(MONTHS[tonumber(m)] or m, tonumber(d), hm)
end

-- A delete marks a save; a click unmarks it; the panel closing removes the marked ones for good.
function Saves.DeleteVersion(entry)
	entry.deleted = true
end

function Saves.UndeleteVersion(entry)
	entry.deleted = nil
end

function Saves.PurgeDeleted()
	local h = Saves.History()
	for i = #h, 1, -1 do
		if h[i].deleted then
			table.remove(h, i)
		end
	end
end

-- What you'd roll back to (the Saves view marks it Previous): the save that was Active before the current one; or,
-- while the setup matches no save, the last Active one. Falls back to the newest save that isn't in use.
function Saves.PreviousSave()
	Saves.NoteActive()
	local active = Saves.ActiveSave()
	local p = SaveById(active and DisorderItemManagerDB.orderPreviousId or DisorderItemManagerDB.orderActiveId)
	if p and not Saves.IsCurrent(p) then
		return p
	end
	for _, e in ipairs(Saves.History()) do
		if not e.deleted and not Saves.IsCurrent(e) then
			return e
		end
	end
end

-- Put a save back, order and options. The setup in use gets a Snapshot first (if not saved), so loading can be undone
-- by loading that. Not an Undo step: Undo and Redo start over.
function Saves.LoadVersion(entry)
	Saves.Snapshot()
	Saves.ApplyOptions(entry.options or {})
	Rules.SetOrder(entry.order or {})
	ns.Undo.Forget()
end

-- How a save reads in a list: "23 ordered".
function Saves.VersionSummary(entry)
	local n = 0
	for _, e in ipairs(entry.order or {}) do
		n = n + (e.rules and #e.rules or 0)
	end
	return ("%d ordered"):format(n)
end

-- Reset all settings (step 5b): a Snapshot of the setup (if not saved), then an empty order (just Free Space) and every
-- option its default. Not an Undo step, as Load.
function Saves.ClearAll()
	Saves.Snapshot()
	Saves.ApplyOptions({})
	Rules.SetOrder({ { divider = true } })
	ns.Undo.Forget()
end
