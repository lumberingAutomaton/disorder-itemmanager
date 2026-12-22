-- Checks the rules' lifecycle: a new install starts with an empty order, a save in the old weights format is
-- ignored and left alone (no backward compatibility), and the profiles (one per character, made on its first change,
-- shared, copied, new, renamed, deleted, each with its undo history) behave. Run: lua Tests/rules_check.lua (from the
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
	assert(loadfile("Order/Profiles.lua"))("Disorder_ItemManager", ns)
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

-- A new install: just the free-space line.
DisorderItemManagerDB = {}
local W, wns = Load()
local S, U, P = wns.Profiles, wns.Undo, wns.Place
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
S, U, P = wns.Profiles, wns.Undo, wns.Place
W.Init() S.Init()
assert(not W.HasEntries() and #DisorderItemManagerDB.profiles == 0, "the old weights were read")
assert(DisorderItemManagerDB.weights == oldWeights and DisorderItemManagerDB.history[1].weights == oldWeights
	and DisorderItemManagerDB.activeSaveId == 1, "the old weights were changed or cleared")

-- Item names are kept for item entries (and any item the game named).
W.RememberName(2218, "Runed Copper Rod")
assert(W.ItemName(2218) == "Runed Copper Rod" and W.ItemName(1) == nil, "an item name wasn't kept")
-- A character's full name: Forever gives the first name and surname apart, and two characters can share a first name.
UnitName = function() return "Alba", "Stone" end
assert(S.FullName("player") == "Alba Stone", "full name: " .. tostring(S.FullName("player")))
Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "_" } }
assert(S.FullName("player") == "Alba_Stone", "the game's separator isn't used")
Constants = nil
UnitName = function() return "Bram", "" end
assert(S.FullName("player") == "Bram", "no surname: just the first name")
UnitName = function() return "Bram", nil end
assert(S.FullName("player") == "Bram", "nil surname: just the first name")
UnitClass = function() return "Priest", "PRIEST" end
assert(S.ClassOf("player") == "PRIEST", "the class as the game names it")

-- Profiles. A character runs on the defaults until it changes something; then its profile is made, named after it,
-- holding the order, the options and the undo steps so far. Settings switched are kept too, with no undo step.
do
	local R, rns = Load()
	local S, U = rns.Profiles, rns.Undo
	DisorderItemManagerDB = {}
	local db = DisorderItemManagerDB
	R.Init() S.Init()
	rns.Borders = { Look = function(id) return id == "glow" or id == "glass" end }
	local applied = 0
	S.OptionsApplied = function() applied = applied + 1 end
	S.Login("Alba Stone", "PRIEST")
	assert(S.Current() == nil and #db.profiles == 0, "a profile before any change")
	R.SetOrder(Order(1, 2, 4))
	local a = S.Current()
	assert(a and a.name == "Alba Stone" and a.order[1].rules[1].key == 2 and #db.profiles == 1,
		"the first change made no profile, or not named after the character")
	assert(U.CanUndo() and U.Stacks() == a.undo, "the first change isn't an undo step, or the profile hasn't the steps")
	db.categoryBorders = "glass"
	S.Store()
	assert(a.options.categoryBorders == "glass" and #a.undo.back == 1, "an option switched isn't kept, or is an undo step")
	-- Another character: the defaults until it loads one. Loading: the profile's setup, shared, not an undo step.
	S.Login("Brin Vale", "MAGE")
	assert(S.Current() == nil and not R.HasEntries() and db.categoryBorders == nil, "a new character not on the defaults")
	assert(not U.CanUndo(), "the other character's undo steps came along")
	applied = 0
	S.Load(a)
	assert(S.Current() == a and First() == 2 and db.categoryBorders == "glass" and applied == 1,
		"loading didn't put the order and the options in place")
	local users = S.Users(a)
	assert(#users == 2 and users[1] == "Alba Stone" and users[2] == "Brin Vale", "the profile's users")
	local classes = S.Classes(a)
	assert(#classes == 2 and classes[1] == "PRIEST" and classes[2] == "MAGE", "the profile's classes")
	assert(#a.undo.back == 1 and U.CanUndo(), "loading was an undo step, or the shared history isn't there")
	R.SetOrder(Order(1, 7))
	assert(a.order[1].rules[1].key == 7, "an edit on the second character didn't change the shared profile")
	S.Login("Alba Stone", "PRIEST")
	assert(First() == 7 and #a.undo.back == 2, "the first character doesn't see the shared edit, or its history")
	assert(U.Undo() and First() == 2, "undo across characters and sessions doesn't step back")
	assert(U.Redo() and First() == 7, "redo")
	-- Copying: the setup in use under L("CopyOfName") with its name, switched to, its own fresh history; a copy of a copy is named
	-- from the original, with the next free number.
	local c1 = S.Copy()
	assert(c1 and c1.name == rns.L("CopyOfName"):format("Alba Stone") and S.Current() == c1 and First() == 7
		and not U.CanUndo(), "a copy: its name, switched to, the setup, a fresh history")
	R.SetOrder(Order(1, 8))
	assert(a.order[1].rules[1].key == 7 and c1.order[1].rules[1].key == 8, "editing the copy changed the original")
	local c2 = S.Copy()
	assert(c2.name == rns.L("CopyOfName"):format("Alba Stone") .. " 2", "a copy of a copy: " .. c2.name)
	-- New: blank, every option its default, named after the character with the next free number.
	applied = 0
	local n = S.New()
	assert(n.name == "Alba Stone 2" and S.Current() == n and not R.HasEntries() and db.categoryBorders == nil
		and applied == 1, "a new profile: its name, blank, defaults: " .. n.name)
	-- Renaming: trimmed; blank keeps the name; a name taken gets a number.
	S.Rename(n, "  Main  ")
	assert(n.name == "Main", "renaming: " .. n.name)
	S.Rename(n, "   ")
	assert(n.name == "Main", "a blank name was taken")
	S.Rename(n, "Alba Stone")
	assert(n.name == "Alba Stone 2", "a name taken: " .. n.name)
	-- The list: this character's first, then the most recently used.
	local list = S.List()
	assert(list[1] == n and list[2] == c2 and list[3] == c1 and list[4] == a, "the list's order")
	-- Deleting: not a profile any character uses; otherwise marked, brought back, or gone when purged.
	local ok, who = S.Delete(a)
	assert(not ok and who[1] == "Brin Vale", "a profile in use was deleted")
	assert(not S.Delete(n), "this character's own profile was deleted")
	assert(S.Delete(c1) and c1.deleted, "an unused profile wasn't marked")
	S.Undelete(c1)
	assert(not c1.deleted, "a deleted profile didn't come back")
	S.Delete(c1)
	S.PurgeDeleted()
	for _, p in ipairs(db.profiles) do assert(p ~= c1, "a deleted profile stayed") end
	-- A look taken out, at rest or on hover: loading keeps the current look, the rest loads.
	local gone = { id = 900, name = "Gone", order = Order(1, 3), options = { categoryBorders = "stripes",
		hoverLook = "stripes", hoverEffects = { breathe = true } }, undo = { back = {}, ahead = {} } }
	table.insert(db.profiles, gone)
	db.categoryBorders, db.hoverLook = "glow", "tray"
	S.Load(gone)
	assert(First() == 3 and db.categoryBorders == "glow" and db.hoverLook == "tray" and db.hoverEffects.breathe,
		"a missing look didn't keep the current one, or the rest didn't load")
	-- The next session: the character's profile put in place, its history with it.
	local R2, rns2 = Load()
	R2.Init() rns2.Profiles.Init()
	rns2.Profiles.Login("Alba Stone", "PRIEST")
	assert(rns2.Profiles.Current().id == gone.id and First() == 3, "the next session didn't load the profile")
end

-- The first time: the old saves go, and the setup in use becomes the first character's profile.
do
	local R, rns = Load()
	DisorderItemManagerDB = { order = Order(1, 5), categoryBorders = "glass", orderHistory = { { id = 1 } },
		orderActiveId = 1, orderNextId = 1 }
	local db = DisorderItemManagerDB
	R.Init() rns.Profiles.Init()
	assert(db.orderHistory == nil and db.orderActiveId == nil and db.orderNextId == nil, "the old saves stayed")
	rns.Profiles.Login("Alba Stone", "PRIEST")
	local p = rns.Profiles.Current()
	assert(p and p.name == "Alba Stone" and p.order[1].rules[1].key == 5 and p.options.categoryBorders == "glass",
		"the setup in use didn't become the first profile")
	rns.Profiles.Login("Brin Vale", "MAGE")
	assert(rns.Profiles.Current() == nil and not R.HasEntries(), "the second character took the setup too")
end
print("rules check: new install, old saves ignored, profiles, undo and the first start all OK")
