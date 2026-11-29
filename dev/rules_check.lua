-- Checks the rules' lifecycle: a new install starts with an empty order, a save in the old weights format is
-- ignored and left alone (no backward compatibility, user, 2026-11-28), and History (Snapshot, Created, Load,
-- Start Fresh, pin, delete, the 20-entry limit, Active / Previous) behaves. Run: lua dev/rules_check.lua (from the
-- addon folder).
Enum = { ItemQuality = { Poor = 0 } }
date = os.date
local function Load()
	local ns = {}
	assert(loadfile("Text.lua"))("Disorder_ItemManager", ns)
	assert(loadfile("Rules.lua"))("Disorder_ItemManager", ns)
	return ns.Weights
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
local W = Load()
W.Init()
assert(#DisorderItemManagerDB.order == 1 and DisorderItemManagerDB.order[1].divider, "new install isn't empty")
assert(not W.HasRules() and not W.HasEntries(), "empty rules report as having rules")
W.Init() -- a second load changes nothing
assert(#DisorderItemManagerDB.order == 1, "a reload changed the order")

-- A save in the old weights format: neither read nor converted nor cleared.
local oldWeights = { sinkLine = 40, default = 39, items = { [6948] = 0 }, flags = {}, subclasses = {}, classes = { [7] = 80 } }
DisorderItemManagerDB = { weights = oldWeights, weightsVersion = 3, history = { { id = 1, weights = oldWeights } },
	activeSaveId = 1 }
W = Load()
W.Init()
assert(not W.HasEntries() and #W.History() == 0, "the old weights were read")
assert(DisorderItemManagerDB.weights == oldWeights and DisorderItemManagerDB.history[1].weights == oldWeights
	and DisorderItemManagerDB.activeSaveId == 1, "the old weights were changed or cleared")

-- History (user, 2026-11-25): Created by Start Fresh (always new); Snapshot before Load / Start Fresh and at
-- logout / login, only if no entry holds the rules in use; one pin; Active / Previous.
local function Count() return #W.History() end
W.SetCharacter("Rook")
W.SetOrder(Order(1, 7))
DisorderItemManagerDB.keepOut = { items = {}, subclasses = { ["7:5"] = true } }
local before = Count()
W.ClearAll() -- Start Fresh
assert(not W.HasRules() and DisorderItemManagerDB.keepOut == nil, "Start Fresh left rules behind")
assert(Count() == before + 1, "Start Fresh didn't take a Snapshot first")
local saved = W.History()[1]
assert(saved.kind == "snapshot" and saved.character == "Rook" and saved.order[1].rules[1].key == 7
	and saved.keepOut.subclasses["7:5"], "the Snapshot lacks kind, character, order or keep-out")
assert(W.EntryTitle(saved):match("^Rook — Snapshot — %a%a%a %d+, %d+:%d+$"), "title: " .. W.EntryTitle(saved))
assert(W.VersionSummary(saved) == "1 ordered, 1 kept out", "summary: " .. W.VersionSummary(saved))
W.LoadVersion(saved)
assert(First() == 7 and DisorderItemManagerDB.keepOut.subclasses["7:5"], "loading didn't bring rules back")
assert(W.ActiveSave() == saved, "the loaded entry isn't Active")
assert(Count() == before + 1, "loading took a Snapshot of empty rules")

-- Load when the rules in use are already an entry: no Snapshot; Previous follows what was Active.
W.SetOrder(Order(1, 61))
local x = W.Snapshot()
W.SetOrder(Order(1, 62))
local y = W.Snapshot()
assert(x and y and x ~= y, "Snapshots of different rules weren't made")
local was = Count()
assert(W.Snapshot() == nil and Count() == was, "a Snapshot of rules already saved")
W.LoadVersion(x)
local count = Count()
W.LoadVersion(y)
assert(Count() == count, "Load took a Snapshot of rules already saved")
assert(W.ActiveSave() == y and W.PreviousSave() == x, "Previous isn't the entry Active before the Load")
W.SetOrder(Order(1, 63)) -- an edit: nothing Active
assert(W.ActiveSave() == nil and W.PreviousSave() == y, "after an edit, Previous isn't the last Active entry")
W.LoadVersion(x)
assert(Count() == count + 1 and W.History()[1].order[1].rules[1].key == 63, "Load didn't take a Snapshot of unsaved rules")
-- The same entries, moved: a different order is different rules.
W.SetOrder(Order(1, 7, 4))
local a = W.Snapshot()
W.SetOrder(Order(1, 4, 7))
assert(not W.IsCurrent(a) and W.Snapshot(), "a reordered list counted as the same rules")
W.SetOrder(Order(2, 4, 7))
assert(W.Snapshot(), "moving the Empty Space counted as the same rules")

-- Created: always a new entry, even with rules identical to another.
local n = Count()
local c1 = W.Created()
local c2 = W.Created()
assert(Count() == n + 2 and c1.kind == "created" and c2 ~= c1, "Created didn't always add an entry")
assert(W.EntryTitle(c1):match("^Rook — Created — "), "Created title: " .. W.EntryTitle(c1))
assert(W.Snapshot() == nil, "a Snapshot right after Created (same rules)")

-- One pin: pinning another moves it; pinned is listed first.
W.Pin(x)
W.Pin(y)
local pins = 0
for _, e in ipairs(W.History()) do if e.pinned then pins = pins + 1 end end
assert(pins == 1 and y.pinned and not x.pinned, "more than one pin, or the pin didn't move")
assert(W.HistoryForDisplay()[1] == y, "the pinned entry isn't first")
W.Unpin(y)
assert(not y.pinned, "Unpin didn't")
W.Pin(y)

-- x marks; Undo unmarks; purge removes; a mark left at logout goes at the next login.
W.DeleteVersion(x)
assert(x.deleted, "x removed at once")
W.UndeleteVersion(x)
assert(not x.deleted, "Undo didn't")
W.DeleteVersion(x)
W.PurgeDeleted()
for _, e in ipairs(W.History()) do assert(e ~= x, "purge didn't remove") end
W.History()[3].deleted = true
local gone = W.History()[3]
W.Init()
for _, e in ipairs(W.History()) do assert(e ~= gone, "a marked delete survived login") end
W.ClearAll()
assert(W.Snapshot() == nil, "a Snapshot of no rules")

-- The newest 20 unpinned entries are kept; the pinned one isn't dropped.
for i = 1, 30 do
	W.SetOrder(Order(1, 100 + i))
	W.Snapshot()
end
local unpinned = 0
for _, e in ipairs(W.History()) do if not e.pinned then unpinned = unpinned + 1 end end
assert(unpinned == 20 and y.pinned and W.HistoryForDisplay()[1] == y, "limit or pin wrong: " .. unpinned)

-- Item names are kept for item entries (and any item the game named).
W.RememberName(2218, "Runed Copper Rod")
assert(W.ItemName(2218) == "Runed Copper Rod" and W.ItemName(1) == nil, "an item name wasn't kept")
print("rules check: new install, old saves ignored, history, reset and restore all OK")
