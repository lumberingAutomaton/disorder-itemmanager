-- Offline simulation of what still moves items (Sort.lua's engine): the stack consolidator's merges, and swaps from
-- a plan of the sim's own, and of the view's order (BagView.Arrange). Not loaded by the game. The full sort was
-- removed 2026-12-11.
-- Usage: lua Tests/sim.lua [seed]
-- Shuffles the items in Tests/sim_bags.lua into simulated bags, runs the real code against mocked game APIs, and
-- checks the result.

local seed = tonumber(arg[1] or "1")
local root = arg[0]:match("^(.*)/Tests/") or "."
local scan = dofile(root .. "/Tests/sim_bags.lua")
-- SIM_RULES=<a save, SavedVariables/Disorder_ItemManager.lua>: its rules in place of the sim's own (to reproduce what
-- a player sees).
local savedOrder
if os.getenv("SIM_RULES") then
	dofile(os.getenv("SIM_RULES"))
	savedOrder = DisorderItemManagerDB and DisorderItemManagerDB.order
end
DisorderItemManagerDB = {}
math.randomseed(seed)

-- Bags 0-4 are the normal bag slots; 5 is the reagent bag slot. By seed, slot 5 holds a big
-- reagent bag, a small one (reagents overflow), or an herb bag (the bug: Forever lets a profession
-- bag sit there). Every fourth seed, bag 3 is a mining bag instead of a normal bag.
local bag5 = ({ [0] = "reagent", "reagentSmall", "herb" })[seed % 3]
local bag3Mining = seed % 4 == 3
local HERB, MINING = 32, 1024
local BAG_SIZES = { [0] = 20, 16, 16, 16, 16, bag5 == "reagent" and 24 or 6 }
local bags = {}
for b = 0, 5 do bags[b] = {} end
local function IsSpecial(b) return b == 5 or (b == 3 and bag3Mining) end
-- What each bag accepts. "Simple Wood" is flagged as a crafting reagent but the reagent bag refuses
-- it, to exercise the case where Forever's rule differs from the flag.
local function Fits(b, t)
	if b == 5 then
		if bag5 == "herb" then return (t.family or 0) & HERB ~= 0 end
		return t.isCraftingReagent and not t.refuse
	end
	if b == 3 and bag3Mining then return (t.family or 0) & MINING ~= 0 end
	return true
end
local FAMILIES = { ["Light Leather"] = HERB, ["Rough Stone"] = MINING, ["Copper Bar"] = MINING }

-- Item templates from the scan.
local templates = {}
for _, r in ipairs(scan) do
	local stack = (r.classID == 7 or r.classID == 0 or r.classID == 12) and 20 or 1
	templates[#templates + 1] = {
		itemID = r.itemID, name = r.name, link = r.link, count = r.count, quality = r.quality,
		isBound = r.bound or r.isBound or false, classID = r.classID, subclassID = r.subclassID,
		equipLoc = r.equipLoc or "", isQuestItem = r.isQuestItem, maxStack = stack,
		isCraftingReagent = r.classID == 7, refuse = r.name == "Simple Wood", family = FAMILIES[r.name] or 0,
	}
end
-- Split some full stacks into partials so the merge step gets exercised; only as many as the normal bags have room
-- for (with a mining bag in slot 3 they have 16 fewer slots, and the special bags take items only by chance), RESERVE
-- of their slots left empty for the checks below to split stacks into.
local RESERVE = 8
local room = 0
for b = 0, 4 do if not IsSpecial(b) then room = room + BAG_SIZES[b] end end
local extra = {}
for _, t in ipairs(templates) do
	if t.maxStack > 1 and t.count >= 6 and #templates + #extra < room - RESERVE and math.random() < 0.5 then
		local part = {}
		for k, v in pairs(t) do part[k] = v end
		part.count = 3
		t.count = t.count - 3
		extra[#extra + 1] = part
	end
end
for _, e in ipairs(extra) do templates[#templates + 1] = e end
for _, t in ipairs(templates) do
	if t.classID == 2 or t.equipLoc == "INVTYPE_CLOAK" then t.set = "Tank" end
end

-- Scatter into random slots.
local free = {}
for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do free[#free + 1] = { b, s } end end end
local specialFree = {}
for b = 0, 5 do if IsSpecial(b) then
	specialFree[b] = {}
	for s = 1, BAG_SIZES[b] do table.insert(specialFree[b], s) end
end end
for _, t in ipairs(templates) do
	local placed = false
	for b, list in pairs(specialFree) do
		if not placed and Fits(b, t) and #list > 0 and math.random() < 0.3 then
			bags[b][table.remove(list, math.random(#list))] = t
			placed = true
		end
	end
	if not placed and #free > RESERVE then
		local i = math.random(#free)
		local pos = table.remove(free, i)
		bags[pos[1]][pos[2]] = t
		placed = true
	end
	-- The normal bags full (but for RESERVE): a special bag that takes it, or it isn't carried (some seeds have more
	-- items than room).
	for b = 0, 5 do
		local list = specialFree[b]
		if not placed and list and Fits(b, t) and #list > 0 then
			bags[b][table.remove(list, math.random(#list))] = t
			placed = true
		end
	end
end

-- Mocks ---------------------------------------------------------------------------------------
local now, cursor = 0, nil
-- Slots touched this round stay locked until the round is "confirmed" at the end of the tick,
-- like the real game waiting on the server. Touching a locked slot fails.
local locked = {} -- slot -> when the game answers and unlocks it
local LAND_DELAY = 0.1 -- seconds from a move to the game's answer
MostLocked = 0 -- the most slots of ours waiting for the game at once (two per swap)
SentThisFrame, MostPerFrame = 0, 0 -- swaps sent in the frame being drawn, and the most in any one frame
local stuckLocked = {} -- slots the game never unlocks (a dropped move): only a client restart frees them
simFamily3 = nil -- bag 3, when it's a mining bag, says it's this family instead (1 a quiver, 4 a soul bag)
local ignoring = {} -- slots whose swaps the game ignores: nothing moves, nothing locks, no answer (a battleground's end)
local function Key(b, s) return b * 100 + s end
local tickFn
Enum = { BagIndex = { Backpack = 0, Bag_4 = 4, ReagentBag = 5 }, BagSlotFlags = { DisableAutoSort = 1 }, ItemQuality = { Poor = 0 } }
local function Copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
local byID = {}
for _, t in ipairs(templates) do byID[t.itemID] = t end
C_Container = {
	GetContainerNumSlots = function(b) return BAG_SIZES[b] or 0 end,
	GetContainerNumFreeSlots = function(b)
		local family = 0
		if b == 5 and bag5 == "herb" then family = HERB end
		if b == 3 and bag3Mining then family = simFamily3 or MINING end
		return 0, family
	end,
	ContainerIDToInventoryID = function(b) return 100 + b end,
	GetBackpackAutosortDisabled = function() return false end,
	GetBagSlotFlag = function() return false end,
	GetContainerItemInfo = function(b, s)
		local t = bags[b][s]
		if not t then return nil end
		return { itemID = t.itemID, itemName = t.name, hyperlink = t.link, stackCount = t.count,
			quality = t.quality, isBound = t.isBound, isLocked = locked[Key(b, s)] or stuckLocked[Key(b, s)] or false }
	end,
	GetContainerItemEquipmentSetInfo = function(b, s)
		local t = bags[b][s]
		if t and t.set then return true, t.set end
		return false, ""
	end,
	GetContainerItemQuestInfo = function(b, s)
		local t = bags[b][s]
		return { isQuestItem = t and t.isQuestItem or false }
	end,
	PickupContainerItem = function(b, s)
		if locked[Key(b, s)] or stuckLocked[Key(b, s)] then return end -- fails; a held cursor stays held
		local t = bags[b][s]
		if not cursor then
			if t then cursor = { b = b, s = s, count = t.count } end
			return
		end
		local src = bags[cursor.b][cursor.s]
		if cursor.b == b and cursor.s == s then cursor = nil return end
		if ignoring[Key(b, s)] or ignoring[Key(cursor.b, cursor.s)] then cursor = nil return end
		-- A special bag refuses anything that doesn't fit; the item stays on the cursor.
		if not Fits(b, src) then return end
		if t and not Fits(cursor.b, t) then return end
		if not t then
			if cursor.count == src.count then
				bags[b][s] = src; bags[cursor.b][cursor.s] = nil
			else
				local moved = Copy(src); moved.count = cursor.count
				src.count = src.count - cursor.count; bags[b][s] = moved
			end
		elseif t.link == src.link and t.isBound == src.isBound and t.maxStack > 1 then
			local n = math.min(cursor.count, t.maxStack - t.count)
			t.count = t.count + n; src.count = src.count - n
			if src.count == 0 then bags[cursor.b][cursor.s] = nil end
		else
			assert(cursor.count == src.count, "swap with a split stack on the cursor")
			bags[b][s], bags[cursor.b][cursor.s] = src, t
		end
		-- Locked until the game "answers" a moment later, like the real server.
		locked[Key(b, s)] = now + LAND_DELAY; locked[Key(cursor.b, cursor.s)] = now + LAND_DELAY
		local n = 0
		for _ in pairs(locked) do n = n + 1 end
		MostLocked = math.max(MostLocked, n)
		SentThisFrame = SentThisFrame + 1
		cursor = nil
	end,
	SplitContainerItem = function(b, s, n)
		if locked[Key(b, s)] or stuckLocked[Key(b, s)] then return end
		cursor = { b = b, s = s, count = n }
	end,
}
C_Item = {
	GetItemInfoInstant = function(id)
		-- The bags themselves: container class 1, subclass 11 reagent, 2 herb, 6 mining, 0 plain bag.
		local bagSub = ({ [9005] = 11, [9002] = 2, [9006] = 6, [9000] = 0 })[id]
		if bagSub then return id, nil, nil, "INVTYPE_BAG", nil, 1, bagSub end
		local t = byID[id] return id, nil, nil, t.equipLoc, nil, t.classID, t.subclassID
	end,
	GetItemFamily = function(id) return byID[id].family or 0 end,
	GetItemClassInfo = function(c) return "class" .. c end,
	GetItemSubClassInfo = function(c, s) return "sub" .. c .. ":" .. s end,
	GetItemMaxStackSizeByID = function(id) return byID[id].maxStack end,
	GetItemInfo = function(id)
		local t = byID[id]
		return t.name, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, t.isCraftingReagent
	end,
}
GetCursorInfo = function() return cursor and "item" or nil end
GetInventoryItemID = function(_, inv)
	local b = inv - 100
	if b == 5 then return bag5 == "herb" and 9002 or 9005 end
	if b == 3 and bag3Mining then return 9006 end
	return 9000
end
bit = { band = function(a, b) return a & b end }
ClearCursor = function() cursor = nil end
InCombatLockdown = function() return false end
GetTime = function() return now end
date = os.date
-- A fake clock that advances 0.3ms per reading, so streaming spreads swaps over several frames.
local fakeMs = 0
debugprofilestop = function() fakeMs = fakeMs + 0.3 return fakeMs end
local frames = {}
CreateFrame = function()
	local f = { shown = true }
	function f:Show() if not self.shown and self.OnShow then self.shown = true self:OnShow() end self.shown = true end
	function f:Hide() self.shown = false end
	function f:SetScript(name, fn) self[name] = fn end
	frames[#frames + 1] = f
	return f
end
C_Timer = { NewTicker = function(_, fn) tickFn = fn return { Cancel = function() tickFn = nil end } end }
local messages = {}
simBagsOpen = false
local ns = { Print = function(m) messages[#messages + 1] = m end,
	AutoSort = { BagsOpen = function() return simBagsOpen end, Resume = function() end,
		BattlegroundOver = function() return simBattlegroundOver end } }
simBattlegroundOver = false

MuteSoundFile, UnmuteSoundFile = function() end, function() end
-- The trace: every move must land as Sort.lua predicted. A wrong prediction would make real
-- runs stall LAND_WAIT seconds a round, so count any "not landed" and fail on it at the end.
NotLanded = 0
Ignored = 0 -- swaps the trace called ignored (the game never carried them out)
MovesByKind = {} -- the last run's moves per kind, from the trace's "move" lines
ns.SortTrace = function(what, verdict)
	if what == "move" then MovesByKind[verdict] = (MovesByKind[verdict] or 0) + 1 end
	if what == "not landed after" then NotLanded = NotLanded + 1 end
	if what == "gave up on swap:" and verdict == "ignored" then Ignored = Ignored + 1 end
end
C_Timer.After = function(_, fn) fn() end
for _, f in ipairs({ "Core/Errors.lua", "Core/Trace.lua", "Order/Rules.lua", "Order/Place.lua", "Order/Undo.lua", "Order/Saves.lua",
	"Bags/Bags.lua", "Bags/Sound.lua", "Bags/Sort.lua", "Bags/Merge.lua", "View/BagView.lua" }) do
	local fh = assert(io.open(root .. "/" .. f))
	local src = fh:read("a")
	fh:close()
	assert(load(src, "@" .. f))("Disorder_ItemManager", ns)
end
ns.Rules.Init()

-- Test fixture: the old starter rules as an order (the addon now starts with none), so the view has real rules.
-- SIM_RULES (above) gives a save's own rules instead.
local function E(...)
	local rules = {}
	for i = 1, select("#", ...), 2 do rules[#rules + 1] = { kind = select(i, ...), key = select(i + 1, ...) } end
	return { rules = rules }
end
if savedOrder then
	ns.Rules.SetOrder(savedOrder)
else
	ns.Rules.SetOrder({ E("item", 6948), E("item", 2901, "item", 6206, "item", 5956), E("item", 6256), E("item", 4471),
		E("subclass", "0:1"), E("subclass", "0:5"), E("class", 0), E("class", 15), E("class", 7),
		E("flag", "equipmentSet"), E("class", 2, "class", 4), E("flag", "unboundGear"), { divider = true },
		E("flag", "quest", "class", 12), E("flag", "gray") })
end
local function Total()
	local n = {}
	for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		if t then n[t.itemID] = (n[t.itemID] or 0) + t.count end end end
	return n
end

-- Every sort reports its finish (Sort.Watch), with what it did and how it ended: the sort says nothing in chat (user,
-- 2026-12-01), so this is where its result is read.
-- An outside tool's watcher that errors, watching first: what it throws is kept (Errors.lua), never raised, and the
-- run and the watchers after it carry on.
ns.Sort.Watch(function() error("a broken watcher", 0) end)
ns.Sort.Watch(function(event, info)
	if event == "finish" then LastFinish = info end
end)

-- A merge, as auto-sort starts it, paced; or whatever `starter` starts (the swaps below, at full speed).
local function Run(interrupt, starter)
	LastFinish, MovesByKind = nil, {}
	local before = Total()
	if starter then starter() else ns.Merge.Start() end
	local ticks = 0
	while tickFn do
		now = now + 0.05; ticks = ticks + 1
		-- interrupt: the user's pattern, bags opened and closed again on alternate ticks.
		if interrupt then simBagsOpen = ticks % 2 == 0 end
		tickFn()
		-- Frames drawn between ticks: run any OnUpdate handlers (the streaming sender).
		for _ = 1, 3 do
			SentThisFrame = 0
			for _, f in ipairs(frames) do
				if f.shown and f.OnUpdate then f:OnUpdate() end
			end
			MostPerFrame = math.max(MostPerFrame, SentThisFrame)
		end
		-- The game answers each move LAND_DELAY after it was made: those slots unlock and the bags-changed
		-- event fires.
		local answered = false
		for key, at in pairs(locked) do
			if at <= now then locked[key] = nil; answered = true end
		end
		if answered or not next(locked) then
			ns.Sort.OnBagUpdateDelayed()
		end
		assert(ticks < 20000, "sort never finished")
	end
	simBagsOpen = false
	local after = Total()
	for id, n in pairs(before) do assert(after[id] == n, "item count changed for " .. id) end
	return LastFinish and LastFinish.message or "nothing ran"
end


-- Helpers ---------------------------------------------------------------------------------------

-- Shuffle the normal bags, leaving out the given slots.
local function ShuffleMain(skip)
	local spots, items = {}, {}
	for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do
		if not (skip and skip[Key(b, s)]) then
			spots[#spots + 1] = { b, s }
			items[#items + 1] = bags[b][s] or false
		end
	end end end
	for i = #items, 2, -1 do local j = math.random(i); items[i], items[j] = items[j], items[i] end
	for i, p in ipairs(spots) do bags[p[1]][p[2]] = items[i] or nil end
end

-- The normal-bag slots in on-screen order, as { b, s }.
local function MainSpots()
	local spots = {}
	for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do spots[#spots + 1] = { b, s } end end end
	return spots
end

-- Break a few stacks in the normal bags into two partial stacks, the second in an empty normal slot, so a merge has
-- work. Returns how many it split.
local function SplitSome(count)
	local spots, empties, made = MainSpots(), {}, 0
	for _, p in ipairs(spots) do if not bags[p[1]][p[2]] then empties[#empties + 1] = p end end
	for _, p in ipairs(spots) do
		local t = bags[p[1]][p[2]]
		if made < count and #empties > 0 and t and t.maxStack > 1 and t.count >= 2 then
			local e = table.remove(empties, math.random(#empties))
			local part = Copy(t)
			part.count = math.random(t.count - 1)
			t.count = t.count - part.count
			bags[e[1]][e[2]] = part
			made = made + 1
		end
	end
	return made
end

-- No item has two partial stacks in the normal bags.
local function AssertMerged(what)
	local partial = {}
	for _, p in ipairs(MainSpots()) do
		local t = bags[p[1]][p[2]]
		if t and t.maxStack > 1 and t.count < t.maxStack then
			local k = t.link .. tostring(t.isBound) .. tostring(t.set)
			assert(not partial[k], what .. ": two partial stacks of " .. t.name)
			partial[k] = true
		end
	end
end

-- What the view shows, place by place: item and count, or "-".
local function ViewKey()
	local out, n = ns.BagView.Arrange()
	local key = {}
	for p = 1, n do key[p] = out[p] and (out[p].sig .. "x" .. out[p].count) or "-" end
	return key, n
end

-- Random swaps among the normal-bag slots (positions): a shuffle of every slot, then the whole order reversed.
local function RandomSwaps()
	local n, swaps = #MainSpots(), {}
	for i = n, 2, -1 do
		local j = math.random(i)
		if i ~= j then swaps[#swaps + 1] = { i, j } end
	end
	for i = 1, math.floor(n / 2) do swaps[#swaps + 1] = { i, n - i + 1 } end
	return swaps
end

-- The normal bags after the swaps, worked out here: a swap of two empty slots or two stacks of the same item does
-- nothing (SwapPlan drops it: the game would merge the stacks).
local function Expected(swaps)
	local spots, layout = MainSpots(), {}
	for i, p in ipairs(spots) do layout[i] = bags[p[1]][p[2]] or false end
	local function Sig(t) return t and (t.link .. tostring(t.isBound) .. tostring(t.set)) or "" end
	for _, sw in ipairs(swaps) do
		local a, b = sw[1], sw[2]
		if Sig(layout[a]) ~= Sig(layout[b]) then layout[a], layout[b] = layout[b], layout[a] end
	end
	return layout
end

-- A plan of swaps, to drive the engine at full speed: swaps from the front of the list, in order, up to the first that
-- shares a slot with one already in the round (it waits for the next round, so the swaps happen in the order given).
-- Positions are normal-bag slots in on-screen order. A swap of two empty slots, or of two stacks of the same item (the
-- game would merge them), does nothing and is dropped; so is one touching a slot the game has locked.
local function SwapPlan(swaps)
	local nextSwap = 1
	local function Sig(sl) return sl.item and sl.item.sig or "" end
	return function(_, all)
		local batch, used = {}, {}
		while swaps[nextSwap] do
			local swap = swaps[nextSwap]
			local sa, sb = all[swap[1]], all[swap[2]]
			if used[swap[1]] or used[swap[2]] then break end
			nextSwap = nextSwap + 1
			if sa and sb and sa.zone == "main" and sb.zone == "main" and Sig(sa) ~= Sig(sb)
				and not (sa.item and sa.item.isLocked) and not (sb.item and sb.item.isLocked) then
				used[swap[1]], used[swap[2]] = true, true
				-- The game moves from a slot with an item; if one side is empty, start from the other.
				batch[#batch + 1] = sa.item and { kind = "swap", src = sa, dst = sb } or { kind = "swap", src = sb, dst = sa }
			end
		end
		return batch
	end
end

local function StartSwaps(swaps)
	return ns.Sort.Run({ kind = "swaps", plan = SwapPlan(swaps), paced = false,
		finished = function(n) return ("scrambled: %d moves"):format(n) end })
end

local function Scramble(swaps)
	return Run(false, function() assert(StartSwaps(swaps), "the swaps didn't start") end)
end

-- Merges ----------------------------------------------------------------------------------------

-- The stack consolidator: afterwards no item has two partial stacks in the normal bags, the special bags are
-- untouched, item counts are unchanged (Run checks), and nothing else moved: every slot holds what it held, the same
-- item topped up or emptied by a merge.
do
	SplitSome(6)
	-- One item split between a special bag and the normal bags, both partial: the merger must leave both.
	local split
	for sb = 0, 5 do if IsSpecial(sb) and not split then for s = 1, BAG_SIZES[sb] do local t = bags[sb][s]
		if t and t.maxStack > 1 and t.count >= 2 and not split then
			for _, p in ipairs(MainSpots()) do
				if not bags[p[1]][p[2]] and not split then
					local c = Copy(t)
					c.count, t.count = 1, t.count - 1
					bags[p[1]][p[2]], split = c, t.name
				end
			end
		end
	end end end
	local before, beforeCount = {}, {}
	for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		before[Key(b, s)] = t and t.itemID or false
		beforeCount[Key(b, s)] = t and t.count or 0 end end
	local msg = Run()
	assert(msg:find("^merged"), "the merge didn't merge: " .. msg)
	for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		assert(t == nil or t.itemID == before[Key(b, s)], ("a merge moved something into %d/%d"):format(b, s))
		assert(not IsSpecial(b) or (t and t.count or 0) == beforeCount[Key(b, s)],
			("a merge touched special bag slot %d/%d"):format(b, s))
	end end
	AssertMerged("after a merge")
	for kind in pairs(MovesByKind) do assert(kind == "merge", "a merge made " .. kind .. " moves") end
	assert(LastFinish and LastFinish.kind == "merge", "a merge didn't finish as one")
	local kept = false
	for _, e in ipairs(ns.Errors()) do kept = kept or e.message == "a broken watcher" end
	assert(kept, "a watcher's error wasn't kept")
	local again = Run()
	assert(again:find("^no stacks to merge") and LastFinish.moves == 0, "a second merge still moved: " .. again)
	print("merge: " .. msg .. (split and ("; " .. split .. " split with a special bag, left alone") or "")
		.. "; a second merge has nothing to do")
end

-- Bags opened mid-merge: it finishes at full speed, with the same result.
SplitSome(6)
Run(true)
AssertMerged("with the bags opened mid-merge")
print("merge with the bags opened mid-merge: merged")

-- Scrambles -------------------------------------------------------------------------------------

-- The point of the scramble (user, 2026-12-11): the real bags change, the view doesn't. Every swap is made in order
-- (the bags end up as worked out here), and BagView.Arrange shows the same items in the same places as before.
do
	local view, n = ViewKey()
	local swaps = RandomSwaps()
	local want = Expected(swaps)
	local msg = Scramble(swaps)
	assert(msg:find("^scrambled"), "the scramble didn't finish: " .. msg)
	local moved = 0
	for i, p in ipairs(MainSpots()) do
		local got = bags[p[1]][p[2]] or false
		assert(got == want[i], ("scramble: slot %d/%d holds %s, expected %s"):format(p[1], p[2],
			got and got.name or "nothing", want[i] and want[i].name or "nothing"))
	end
	for kind in pairs(MovesByKind) do assert(kind == "swap", "a scramble made " .. kind .. " moves") end
	moved = LastFinish.moves
	assert(moved > 0, "the scramble moved nothing")
	local after = ViewKey()
	for p = 1, n do assert(view[p] == after[p], "the view changed with the real bags at place " .. p) end
	print(("scramble: %s; the view the same in all %d places"):format(msg, n))
end

-- Moves in flight (Sort.lua's IN_FLIGHT, 6): a run at full speed keeps several waiting for the game but never more
-- than 6, and never sends two in one frame.
do
	MostLocked, MostPerFrame = 0, 0
	local swaps = RandomSwaps()
	local want = Expected(swaps)
	Scramble(swaps)
	assert(MostLocked <= 2 * 6, ("%d swaps waited at once"):format(MostLocked // 2))
	assert(MostLocked > 2, "never more than one swap waited")
	assert(MostPerFrame == 1, MostPerFrame .. " swaps sent in one frame")
	for i, p in ipairs(MainSpots()) do assert((bags[p[1]][p[2]] or false) == want[i], "in flight: a swap went wrong") end
	print("moves in flight OK")
end

-- Trouble ---------------------------------------------------------------------------------------

-- A slot the game never unlocks: a merge leaves it where it is, says nothing, merges everything else and finishes.
do
	SplitSome(6)
	local stuckB, stuckS
	for _, p in ipairs(MainSpots()) do
		local t = bags[p[1]][p[2]]
		if t and t.maxStack > 1 and t.count < t.maxStack and not stuckB then stuckB, stuckS = p[1], p[2] end
	end
	local stuckItem, stuckCount = bags[stuckB][stuckS], bags[stuckB][stuckS].count
	stuckLocked[Key(stuckB, stuckS)] = true
	local before = #messages
	local result = Run()
	assert(result:find("^merged") or result:find("^no stacks"), "the merge didn't finish around a stuck slot: " .. result)
	assert(bags[stuckB][stuckS] == stuckItem and stuckItem.count == stuckCount, "the stuck stack changed")
	assert(#messages == before, "a message about the locked slot")
	stuckLocked = {}
	Run()
	AssertMerged("once the stuck slot unlocked")
	print("stuck slot: merged around it without a word, and merged once it unlocked")
end

-- A swap the game ignores (user, 2026-11-29: at the end of a battleground): the scramble leaves those two slots
-- where they are and finishes everything else without a word.
do
	local spots = MainSpots()
	local ia
	for i, p in ipairs(spots) do if bags[p[1]][p[2]] and not ia then ia = i end end
	local ib
	for i, p in ipairs(spots) do
		local t, a = bags[p[1]][p[2]], bags[spots[ia][1]][spots[ia][2]]
		if not ib and i ~= ia and (not t or t.link ~= a.link) then ib = i end
	end
	local ignItem = bags[spots[ia][1]][spots[ia][2]]
	ignoring[Key(spots[ia][1], spots[ia][2])] = true
	local landedBefore, before = NotLanded, #messages
	local swaps = { { ia, ib } }
	for _, sw in ipairs(RandomSwaps()) do if sw[1] ~= ia and sw[2] ~= ia then swaps[#swaps + 1] = sw end end
	local result = Scramble(swaps)
	assert(result:find("^scrambled"), "the scramble didn't finish around an ignored swap: " .. result)
	assert(bags[spots[ia][1]][spots[ia][2]] == ignItem, "the ignored slot's item moved")
	assert(Ignored > 0, "no swap was ignored")
	assert(#messages == before, "a message about the ignored swap")
	NotLanded = landedBefore -- the ignored swap's "not landed" line was expected
	ignoring = {}
	print("ignored swap: scrambled around it without a word")
end

-- A merge when a battleground has ended: it stops at once, moves nothing and says nothing (auto-sort tries again
-- once you've left).
do
	SplitSome(6)
	simBattlegroundOver = true
	local before = #messages
	Run()
	assert(LastFinish.moves == 0, "a merge moved things after a battleground ended")
	assert(#messages == before, "a merge stopped by a battleground's end said something")
	simBattlegroundOver = false
	Run()
	AssertMerged("after the battleground")
	print("battleground over: the merge waited, then merged")
end

-- A scramble cut short by combat: it stops at once and says nothing; nothing starts it again.
do
	local before = #messages
	StartSwaps(RandomSwaps())
	for _ = 1, 3 do now = now + 0.05 tickFn() end
	InCombatLockdown = function() return true end
	ns.Sort.OnCombatStart()
	assert(not ns.Sort.IsRunning(), "combat didn't stop the scramble")
	assert(LastFinish and LastFinish.message == "stopped: combat", "the scramble's finish didn't say combat")
	InCombatLockdown = function() return false end
	for _ = 1, 20 do now = now + 0.05 if tickFn then tickFn() end end
	assert(not ns.Sort.IsRunning(), "the scramble started again after combat")
	assert(#messages == before, "the combat stop said something in chat")
	print("combat: the scramble stops quietly")
end

-- The view's order -------------------------------------------------------------------------------

-- Nothing ordered yet: the view is the bags exactly as they are, gaps included.
do
	ShuffleMain()
	local keep = ns.Rules.CopyOrder()
	ns.Rules.SetOrder({ { divider = true } })
	assert(not ns.Rules.HasEntries(), "an Ordering of just Free Space has entries")
	local out, n = ns.BagView.Arrange()
	local i, gaps = 0, 0
	for _, sl in ipairs(ns.Bags.Read()) do
		if sl.zone == "main" then
			i = i + 1
			local want, got = sl.item and sl.item.sig or "-", out[i] and out[i].sig or "-"
			assert(want == got, ("no entries, place %d: %s, the bags hold %s"):format(i, got, want))
			if not sl.item and i < n then gaps = gaps + 1 end
		end
	end
	assert(i == n and gaps > 0, "no entries: the slot count is off, or the shuffle left no gaps to keep")
	ns.Rules.SetOrder(keep)
	print(("no entries: the view is the bags as they are (%d slots, %d gaps kept)"):format(n, gaps))
end

-- BagView.Arrange, the view's exact order (REDESIGN.md, "Next"; user, 2026-12-11): every item once; entries in their
-- order, floaters from the top, sinkers at the bottom, Free Space between; inside an entry by class, subclass, item
-- ID, then bigger stacks away from Free Space (mirrored below it); and the same answer however the bags are shuffled.
do
	ShuffleMain()
	local out, n = ns.BagView.Arrange()
	local seen, items = {}, 0
	for _, sl in ipairs(ns.Bags.Read()) do
		if sl.zone == "main" and sl.item then items = items + 1 end
	end
	local sink = ns.Place.EmptySpace()
	local lastFloat, firstSink, shown = 0, n + 1, 0
	for p = 1, n do
		local it = out[p]
		if it then
			local key = it.bag .. "/" .. it.slot
			assert(not seen[key], "Arrange showed a slot twice: " .. key)
			seen[key], shown = true, shown + 1
			if it.place < sink then lastFloat = p else firstSink = math.min(firstSink, p) end
		end
	end
	assert(shown == items, ("Arrange showed %d items of %d"):format(shown, items))
	assert(lastFloat < firstSink, "a sinker above a floater")
	for p = 1, lastFloat do assert(out[p], "a gap among the floaters at " .. p) end
	for p = firstSink, n do assert(out[p], "a gap among the sinkers at " .. p) end
	-- Inside an entry: the order from the edge it fills from.
	local function Before(a, b)
		if a.classID ~= b.classID then return a.classID < b.classID end
		if a.subclassID ~= b.subclassID then return a.subclassID < b.subclassID end
		if a.itemID ~= b.itemID then return a.itemID < b.itemID end
		if a.sig ~= b.sig then return a.sig < b.sig end
		return a.count >= b.count
	end
	for p = 2, n do
		local a, b = out[p - 1], out[p]
		if a and b then
			assert(a.place <= b.place, ("entries out of order at %d"):format(p))
			if a.place == b.place then
				local ok = a.place < sink and Before(a, b) or (a.place >= sink and Before(b, a))
				assert(ok, ("inside an entry out of order at %d: %s, %s"):format(p, a.name or "?", b.name or "?"))
			end
		end
	end
	-- Shuffled again, the same items in the same places (the exact order depends only on what's carried).
	local first = {}
	for p = 1, n do first[p] = out[p] and (out[p].sig .. "x" .. out[p].count) or "-" end
	ShuffleMain()
	local again = ns.BagView.Arrange()
	for p = 1, n do
		assert(first[p] == (again[p] and (again[p].sig .. "x" .. again[p].count) or "-"), "Arrange depends on the shuffle at " .. p)
	end
	print(("arrange: %d items in an exact order, the same after a shuffle"):format(items))
end

print(("in-flight check: %d waits for the game timed out"):format(NotLanded))
assert(NotLanded == 0, "a swap didn't land the way Sort.lua predicted")
-- Nothing writes to chat (user, 2026-12-01).
assert(#messages == 0, "something wrote to chat: " .. tostring(messages[1]))
print("OK")
