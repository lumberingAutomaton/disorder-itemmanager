-- Checks the rules' lifecycle: a new install starts with an empty order, a save in the old weights format is
-- ignored and left alone (no backward compatibility, user, 2026-11-28), and History (Snapshot, Created, Load,
-- Start Fresh, pin, delete, the 20-entry limit, Active / Previous) behaves. Run: lua Tests/rules_check.lua (from the
-- addon folder).
Enum = { ItemQuality = { Poor = 0 } }
date = os.date
local function Load()
	local ns = {}
	assert(loadfile("Core/Errors.lua"))("Disorder_ItemManager", ns)
	assert(loadfile("Core/Text.lua"))("Disorder_ItemManager", ns)
	assert(loadfile("Order/Rules.lua"))("Disorder_ItemManager", ns)
	assert(loadfile("Order/Place.lua"))("Disorder_ItemManager", ns)
	assert(loadfile("Order/Undo.lua"))("Disorder_ItemManager", ns)
	assert(loadfile("Order/Saves.lua"))("Disorder_ItemManager", ns)
	return ns.Rules, ns
end

-- An order with one entry per class given, top to bottom, the Empty Space after the first `above` of them.
local function Order(above, ...)
	local list = {}
	for i, class in ipairs({ ... }) do
		if i == above + 1 then
			list[#list + 1] = { divider = true }
		end
		list[#list + 1] = { rules = { { kind = "class", key = class } } }
	end
	if above >= select("#", ...) then
		list[#list + 1] = { divider = true }
	end
	return list
end
local function First() -- the first entry's class
	for _, e in ipairs(DisorderItemManagerDB.order) do
		if e.rules then return e.rules[1].key end
	end
end

-- New install: just the Empty Space.
DisorderItemManagerDB = {}
local W, wns = Load()
local S, U, P = wns.Saves, wns.Undo, wns.Place
W.Init() S.Init()
assert(#DisorderItemManagerDB.order == 1 and DisorderItemManagerDB.order[1].divider, "new install isn't empty")
assert(not W.HasEntries(), "empty rules report as having rules")
W.Init() S.Init() -- a second load changes nothing
assert(#DisorderItemManagerDB.order == 1, "a reload changed the order")

-- A save in the old weights format: neither read nor converted nor cleared.
local oldWeights = { sinkLine = 40, default = 39, items = { [6948] = 0 }, flags = {}, subclasses = {}, classes = { [7] = 80 } }
DisorderItemManagerDB = { weights = oldWeights, weightsVersion = 3, history = { { id = 1, weights = oldWeights } },
	activeSaveId = 1 }
W, wns = Load()
S, U, P = wns.Saves, wns.Undo, wns.Place
W.Init() S.Init()
assert(not W.HasEntries() and #S.History() == 0, "the old weights were read")
assert(DisorderItemManagerDB.weights == oldWeights and DisorderItemManagerDB.history[1].weights == oldWeights
	and DisorderItemManagerDB.activeSaveId == 1, "the old weights were changed or cleared")

-- History (user, 2026-11-25): Created by Start Fresh (always new); Snapshot before Load / Start Fresh and at
-- logout / login, only if no entry holds the rules in use; one pin; Active / Previous.
local function Count() return #S.History() end
S.SetCharacter("Bram")
W.SetOrder(Order(1, 7))
local before = Count()
S.ClearAll() -- Start Fresh
assert(not W.HasEntries(), "Start Fresh left rules behind")
assert(Count() == before + 1, "Start Fresh didn't take a Snapshot first")
local saved = S.History()[1]
assert(saved.kind == "snapshot" and saved.character == "Bram" and saved.order[1].rules[1].key == 7,
	"the Snapshot lacks kind, character or order")
assert(S.ShortTime(saved.time):match("^%a%a%a %d+, %d+:%d+$"), "time: " .. S.ShortTime(saved.time))
assert(S.VersionSummary(saved) == "1 ordered", "summary: " .. S.VersionSummary(saved))
S.LoadVersion(saved)
assert(First() == 7, "loading didn't bring rules back")
assert(S.ActiveSave() == saved, "the loaded entry isn't Active")
assert(Count() == before + 1, "loading took a Snapshot of empty rules")

-- Load when the rules in use are already an entry: no Snapshot; Previous follows what was Active.
W.SetOrder(Order(1, 61))
local x = S.Snapshot()
W.SetOrder(Order(1, 62))
local y = S.Snapshot()
assert(x and y and x ~= y, "Snapshots of different rules weren't made")
local was = Count()
assert(S.Snapshot() == nil and Count() == was, "a Snapshot of rules already saved")
S.LoadVersion(x)
local count = Count()
S.LoadVersion(y)
assert(Count() == count, "Load took a Snapshot of rules already saved")
assert(S.ActiveSave() == y and S.PreviousSave() == x, "Previous isn't the entry Active before the Load")
W.SetOrder(Order(1, 63)) -- an edit: nothing Active
assert(S.ActiveSave() == nil and S.PreviousSave() == y, "after an edit, Previous isn't the last Active entry")
S.LoadVersion(x)
assert(Count() == count + 1 and S.History()[1].order[1].rules[1].key == 63, "Load didn't take a Snapshot of unsaved rules")
-- The same entries, moved: a different order is different rules.
W.SetOrder(Order(1, 7, 4))
local a = S.Snapshot()
W.SetOrder(Order(1, 4, 7))
assert(not S.IsCurrent(a) and S.Snapshot(), "a reordered list counted as the same rules")
W.SetOrder(Order(2, 4, 7))
assert(S.Snapshot(), "moving the Empty Space counted as the same rules")

-- Created: always a new entry, even with rules identical to another.
local n = Count()
local c1 = S.Created()
local c2 = S.Created()
assert(Count() == n + 2 and c1.kind == "created" and c2 ~= c1, "Created didn't always add an entry")
assert(c1.kind == "created" and c1.character == "Bram", "a Created save lacks its kind or character")
assert(S.Snapshot() == nil, "a Snapshot right after Created (same rules)")

-- One pin: pinning another moves it; pinned is listed first.
S.Pin(x)
S.Pin(y)
local pins = 0
for _, e in ipairs(S.History()) do if e.pinned then pins = pins + 1 end end
assert(pins == 1 and y.pinned and not x.pinned, "more than one pin, or the pin didn't move")
assert(S.HistoryForDisplay()[1] == y, "the pinned entry isn't first")
S.Unpin(y)
assert(not y.pinned, "Unpin didn't")
S.Pin(y)

-- x marks; Undo unmarks; purge removes; a mark left at logout goes at the next login.
S.DeleteVersion(x)
assert(x.deleted, "x removed at once")
S.UndeleteVersion(x)
assert(not x.deleted, "Undo didn't")
S.DeleteVersion(x)
S.PurgeDeleted()
for _, e in ipairs(S.History()) do assert(e ~= x, "purge didn't remove") end
S.History()[3].deleted = true
local gone = S.History()[3]
W.Init() S.Init()
for _, e in ipairs(S.History()) do assert(e ~= gone, "a marked delete survived login") end
S.ClearAll()
assert(S.Snapshot() == nil, "a Snapshot of no rules")

-- The newest 20 unpinned entries are kept; the pinned one isn't dropped.
for i = 1, 30 do
	W.SetOrder(Order(1, 100 + i))
	S.Snapshot()
end
local unpinned = 0
for _, e in ipairs(S.History()) do if not e.pinned then unpinned = unpinned + 1 end end
assert(unpinned == 20 and y.pinned and S.HistoryForDisplay()[1] == y, "limit or pin wrong: " .. unpinned)

-- Item names are kept for item entries (and any item the game named).
W.RememberName(2218, "Runed Copper Rod")
assert(W.ItemName(2218) == "Runed Copper Rod" and W.ItemName(1) == nil, "an item name wasn't kept")
-- Whose save (user, 2026-12-16): Forever gives the first name and surname apart, and two characters can share a first
-- name. Saves keep the full name and the character's faction, race, sex and class, and show what they kept.
UnitName = function() return "Alba", "Stone" end
assert(S.FullName("player") == "Alba Stone", "full name: " .. tostring(S.FullName("player")))
Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "_" } }
assert(S.FullName("player") == "Alba_Stone", "the game's separator isn't used")
Constants = nil
UnitName = function() return "Bram", "" end
assert(S.FullName("player") == "Bram", "no surname: just the first name")
UnitName = function() return "Bram", nil end
assert(S.FullName("player") == "Bram", "nil surname: just the first name")
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Priest", "PRIEST" end
UnitFactionGroup = function() return "Alliance" end
UnitSex = function() return 3 end
local me = S.WhoIs("player")
assert(me.faction == "Alliance" and me.race == "Human" and me.sex == 3 and me.class == "PRIEST", "WhoIs")
S.SetCharacter("Alba Stone", me)
local fresh = S.Snapshot() or S.History()[1]
W.SetOrder(Order(1, 99))
fresh = S.Snapshot()
assert(fresh and fresh.character == "Alba Stone" and fresh.who == me, "a new save lacks the full name or who")
S.SetCharacter("Alba Other", { faction = "Alliance", race = "NightElf", sex = 3, class = "HUNTER" })
assert(S.CharacterInfo(fresh) == me, "a new save took the other Alba's icons")
assert(S.CharacterInfo({ character = "Alba Stone", order = {} }) == nil, "a save that kept no one got someone")
local then_ = { faction = "Alliance", race = "Human", sex = 3, class = "MAGE" } -- as the save was made, whatever's noted now
assert(S.CharacterInfo({ character = "Alba Stone", who = then_, order = {} }) == then_, "a save's own who isn't used")
-- Saves are the whole setup (step 5b, 2026-12-16): the order and the four options. A Snapshot when either differs from
-- every save; Load puts both back; a look that isn't installed keeps the
-- current one; Reset all settings: a Snapshot, then just Free Space and every option its default. Neither is an Undo
-- step: Undo and Redo start over.
do
	local R, rns = Load()
	local S, U, P = rns.Saves, rns.Undo, rns.Place
	DisorderItemManagerDB = {}
	R.Init() S.Init()
	rns.Borders = { Look = function(id) return id == "glow" or id == "glass" end }
	local applied = 0
	S.OptionsApplied = function() applied = applied + 1 end
	S.SetCharacter("Alba Stone", { class = "PALADIN" })
	local db = DisorderItemManagerDB
	R.SetOrder(Order(1, 2, 4))
	db.categoryBorders, db.mergeStacks = "glass", false
	local a = S.Snapshot()
	assert(a and a.options.categoryBorders == "glass" and a.options.mergeStacks == false, "a save without its options")
	assert(S.Snapshot() == nil, "a second Snapshot of the same setup")
	db.categoryBorders = "glow" -- only an option changes
	local b = S.Snapshot()
	assert(b and b ~= a and b.options.categoryBorders == "glow", "a changed option didn't make a Snapshot")
	assert(S.IsCurrent(b) and not S.IsCurrent(a), "Active: the options don't count")
	-- Load: both back; Undo can't step across it.
	U.Start()
	R.SetOrder(Order(1, 9))
	assert(U.CanUndo(), "an edit isn't an Undo step")
	applied = 0
	S.LoadVersion(a)
	assert(First() == 2 and db.categoryBorders == "glass" and db.mergeStacks == false and applied == 1,
		"Load didn't put the options back, or didn't say so")
	assert(not U.CanUndo() and not U.CanRedo(), "Undo or Redo across a Load")
	-- A save whose look was taken out: the current look stays, the rest loads.
	local gone = { id = 501, kind = "snapshot", order = Order(1, 3),
		options = { categoryBorders = "stripes", categoryBordersShow = "hover" } }
	table.insert(S.History(), gone)
	S.LoadVersion(gone)
	assert(First() == 3 and db.categoryBorders == "glass" and db.categoryBordersShow == "hover",
		"a missing look didn't keep the current one, or the rest didn't load")
	-- Reset all settings: the setup saved first, then Free Space and every default; no Undo.
	R.SetOrder(Order(1, 11))
	S.ClearAll()
	local saved = S.History()[1]
	assert(saved.order[1].rules[1].key == 11 and saved.options.categoryBorders == "glass"
		and saved.options.categoryBordersShow == "hover", "Reset didn't save the setup first")
	assert(not R.HasEntries() and db.categoryBorders == nil and db.categoryBordersShow == nil and db.mergeStacks == nil,
		"Reset left the order or an option")
	assert(not U.CanUndo(), "Undo across a Reset")
	U.Stop()
	-- An order's key is worked out once per order (an order is never edited in place): asking which save is in use
	-- serializes nothing new.
	S.ActiveSave()
	local serialized, realSerialize = 0, R.Serialize
	R.Serialize = function(...) serialized = serialized + 1 return realSerialize(...) end
	S.ActiveSave()
	S.PreviousSave()
	R.Serialize = realSerialize
	assert(serialized <= #S.History() * 2 + 2, "the orders were serialized again: " .. serialized .. " calls")
end
print("rules check: new install, old saves ignored, history, reset and restore all OK")
