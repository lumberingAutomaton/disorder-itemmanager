-- Offline simulation of the Sediment sort. Not loaded by the game.
-- Usage: lua dev/sim.lua <WTF SavedVariables/Disorder_ItemManager.lua (or its _Debug.lua)> [seed] [show|bench]
-- "bench" runs realistic events from a sorted bag and reports the average moves each costs. (Every sort
-- uses the full order since 0.20; the partial order and its SEDIMENT_AUTO switch are gone.)
-- Loads the bag scan saved by Debug > Tools > Scan bags, shuffles it into simulated bags, runs the real sort code
-- against mocked game APIs, and checks the result.

local svPath, seed = arg[1], tonumber(arg[2] or "1")
local root = arg[0]:match("^(.*)/dev/") or "."
-- Either save will do: the Item Manager's (Disorder_ItemManager.lua: the rules, for SIM_KEEP_RULES) and the debug
-- addon's beside it (Disorder_ItemManager_Debug.lua: the scan since 2026-11-29; before that it was in the first).
local mainPath = svPath:gsub("_Debug%.lua$", ".lua")
local debugPath = mainPath:gsub("%.lua$", "_Debug.lua")
for _, path in ipairs({ mainPath, debugPath }) do
	local f = io.open(path)
	if f then f:close() dofile(path) end
end
-- Scans saved before the rename (0.20 and earlier) are under the old variable name.
DisorderItemManagerDB = DisorderItemManagerDB or SedimentDB or {}
local scanned = DisorderItemManagerDebugDB and DisorderItemManagerDebugDB.lastScan or DisorderItemManagerDB.lastScan
local scan = assert(scanned, "no bag scan in either save: Debug > Tools > Scan bags, then /reload").rows
local savedOrder = DisorderItemManagerDB.order -- for SIM_KEEP_RULES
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
-- Split some full stacks into partials so the merge step gets exercised.
local extra = {}
for _, t in ipairs(templates) do
	if t.maxStack > 1 and t.count >= 6 and math.random() < 0.5 then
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
	if not placed then
		local i = math.random(#free)
		local pos = table.remove(free, i)
		bags[pos[1]][pos[2]] = t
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
	OnSortFinished = function() end, OnSortProgress = function() end,
	AutoSort = { BagsOpen = function() return simBagsOpen end, Resume = function() end,
		BattlegroundOver = function() return simBattlegroundOver end } }
simBattlegroundOver = false

MuteSoundFile, UnmuteSoundFile = function() end, function() end
-- The sort trace: every move must land as Sort.lua predicted (ExpectMove). A wrong prediction would make real
-- sorts stall CONFIRM_TIMEOUT seconds a round, so count any "not landed" and fail on it at the end.
NotLanded = 0
Ignored = 0 -- swaps the trace called ignored (the game never carried them out)
Transfers = 0 -- moves into a special bag of items not already stacked there
ns.SortTrace = function(what, verdict)
	if what == "not landed after" then NotLanded = NotLanded + 1 end
	if what == "gave up on swap:" and verdict == "ignored" then Ignored = Ignored + 1 end
	if what == "move" and verdict == "transfer" then Transfers = Transfers + 1 end
end
C_Timer.After = function(_, fn) fn() end
-- SEDIMENT_MEASURE=1: after every placement plan, compare Sediment's swap count with the proven
-- minimum for the same target (dev/min_swaps.lua). Results in Measured, printed by bench mode.
local MEASURE = os.getenv("SEDIMENT_MEASURE") == "1"
local MinSwaps = MEASURE and dofile(root .. "/dev/min_swaps.lua").MinSwaps
Measured = { plans = 0, ours = 0, best = 0, worse = 0, unproven = 0, oursUnproven = 0, worst = 0 }
for _, f in ipairs({ "Rules.lua", "Bags.lua", "Sound.lua", "Sort.lua" }) do
	local fh = assert(io.open(root .. "/" .. f))
	local src = fh:read("a")
	fh:close()
	if MEASURE and f == "Sort.lua" then
		src = src:gsub("(\t\twant%[p%] = targets%[p%] or EMPTY\n\tend\n)", "%1\tlocal cur0 = {} for i = 1, n do cur0[i] = cur[i] end\n", 1)
		src = src:gsub("(\n\tlocal rounds = {}\n)", "\n\tif SimMeasure then SimMeasure(cur0, want, #round1 + #round2, slots) end%1", 1)
		assert(src:find("SimMeasure%(cur0"), "measurement hook not inserted")
	end
	assert(load(src, "@" .. f))("Disorder_ItemManager", ns)
end
if MEASURE then
	-- Target-choice bracket (bench events only, tagged with SimEvent): for each placement plan,
	-- "ours" = proven minimum swaps to the chosen layout; "found" = best layout a
	-- local search finds (move whole groups of identical items within each weight band, keep any
	-- change that lowers the proven count); "floor" = contents outside the region that may hold them
	-- must move, and one swap moves at most two, so no valid layout needs fewer.
	Bracket = {}
	local function GroupsOf(want, from, to)
		local groups, g = {}, nil
		for p = from, to do
			if not g or g.sig ~= want[p] then g = { sig = want[p], size = 0 } groups[#groups + 1] = g end
			g.size = g.size + 1
		end
		return groups
	end
	local function Fill(want, from, groups)
		local p = from
		for _, g in ipairs(groups) do for _ = 1, g.size do want[p] = g.sig p = p + 1 end end
	end
	function SimMeasure(cur, want, ours, slots)
		if ours == 0 then return end
		local best = MinSwaps(cur, want)
		Measured.plans = Measured.plans + 1
		if not best then
			Measured.unproven = Measured.unproven + 1
			Measured.oursUnproven = Measured.oursUnproven + ours
			return
		end
		assert(ours >= best, "the sort beat the proven minimum: the solver is wrong")
		Measured.ours, Measured.best = Measured.ours + ours, Measured.best + best
		if ours > best then
			Measured.worse = Measured.worse + 1
			Measured.worst = math.max(Measured.worst, ours - best)
		end
		if not SimEvent then return end
		-- Band regions in the chosen layout: runs of equal weight; empties are the gap.
		local weightOf = {}
		for _, sl in ipairs(slots) do if sl.item then weightOf[sl.item.sig] = sl.item.place end end
		local function Region(sig) return sig == "" and "gap" or weightOf[sig] end
		local n = #want
		local bands, p = {}, 1
		while p <= n do
			local w = Region(want[p])
			local q = p
			while q + 1 <= n and Region(want[q + 1]) == w do q = q + 1 end
			bands[#bands + 1] = { from = p, to = q, weight = w }
			p = q + 1
		end
		local regionAt = {}
		for _, b in ipairs(bands) do for k = b.from, b.to do regionAt[k] = b.place end end
		local mustMove = 0
		for k = 1, n do if regionAt[k] ~= Region(cur[k]) then mustMove = mustMove + 1 end end
		local floor = math.ceil(mustMove / 2)
		local cand = {}
		for k = 1, n do cand[k] = want[k] end
		local found, improved, passes = best, true, 0
		while improved and passes < 20 do
			improved, passes = false, passes + 1
			for _, b in ipairs(bands) do
				if b.place ~= "gap" then
					local groups = GroupsOf(cand, b.from, b.to)
					for i = 1, #groups do
						for j = 1, #groups do
							if i ~= j then
								local order = {}
								for k = 1, #groups do order[k] = groups[k] end
								table.insert(order, j, table.remove(order, i))
								Fill(cand, b.from, order)
								local c = MinSwaps(cur, cand)
								if c and c < found then
									found, improved, groups = c, true, order
								else
									Fill(cand, b.from, groups)
								end
							end
						end
					end
				end
			end
		end
		local e = Bracket[SimEvent] or { plans = 0, ours = 0, found = 0, floor = 0, better = 0 }
		e.plans, e.ours, e.found, e.floor = e.plans + 1, e.ours + best, e.found + found, e.floor + floor
		if found < best then e.better = e.better + 1 end
		Bracket[SimEvent] = e
	end
end
ns.Rules.Init()
-- Test fixture: the old starter rules as an order (the addon now starts with none), so the sorts have real rules.
-- SIM_KEEP_RULES=1 keeps the save's own rules instead (to reproduce what a player sees). A save from before the list
-- version has no order and gets the fixture.
local function E(...)
	local rules = {}
	for i = 1, select("#", ...), 2 do rules[#rules + 1] = { kind = select(i, ...), key = select(i + 1, ...) } end
	return { rules = rules }
end
if os.getenv("SIM_KEEP_RULES") == "1" and savedOrder then
	ns.Rules.SetOrder(savedOrder)
else
	ns.Rules.SetOrder({ E("item", 6948), E("item", 2901, "item", 6206, "item", 5956), E("item", 6256), E("item", 4471),
		E("subclass", "0:1"), E("subclass", "0:5"), E("class", 0), E("class", 15), E("class", 7),
		E("flag", "equipmentSet"), E("class", 2, "class", 4), E("flag", "unboundGear"), { divider = true },
		E("flag", "quest", "class", 12), E("flag", "gray") })
end
-- An item's own entry at the very top or bottom of the order, or none.
local function ItemEntry(itemID, where)
	ns.Rules.RemoveRule("item", itemID)
	if where then
		local list = ns.Rules.CopyOrder()
		table.insert(list, where == "top" and 1 or #list + 1, E("item", itemID))
		ns.Rules.SetOrder(list)
	end
end

local function Total()
	local n = {}
	for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		if t then n[t.itemID] = (n[t.itemID] or 0) + t.count end end end
	return n
end

-- Every sort reports its finish (Sort.Watch, as the debug addon uses it), with what it did and how it ended: the
-- sort says nothing in chat (user, 2026-12-01), so this is where its result is read.
ns.Sort.Watch(function(event, info)
	if event == "finish" then LastFinish = info end
end)

-- quiet: an auto-sort, paced; not quiet: a full-speed sort, the path the debug addon's scramble takes (since the
-- redesign there are no button or edit sorts; a full-speed sort plans exactly as auto-sort does).
local function Run(quiet, interrupt, starter)
	LastFinish = nil
	local before = Total()
	if starter then starter() else ns.Sort.Start(quiet) end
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

local function Check(show)

-- Print the layout and check it.
local sink = ns.Rules.EmptySpace()
local seenGapOrSinker, seenSinker, last = false, false, -math.huge
local lastFloat = -math.huge
for b = 0, 4 do
	if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do
		local t = bags[b][s]
		if t then
			local item = ns.Bags.ReadSlot(b, s)
			local w = ns.Rules.Resolve(item)
			if show then print(("%d/%-2d w%-5s %-30s x%d"):format(b, s, tostring(w), t.name, t.count)) end
			if w < sink then
				assert(not seenGapOrSinker, "floater after a gap or sinker at " .. b .. "/" .. s)
				assert(w >= lastFloat, "floaters out of order at " .. b .. "/" .. s)
				lastFloat = w
			else
				seenGapOrSinker, seenSinker = true, true
				assert(w >= last, "sinkers out of order at " .. b .. "/" .. s)
				last = w
			end
		else
			if seenSinker then error("gap inside the sinker block at " .. b .. "/" .. s) end
			seenGapOrSinker = true
			if show then print(("%d/%-2d   ·"):format(b, s)) end
		end
	end end
end
-- Each special bag: only items it accepts, light-to-heavy with its own gap, and if it has an empty
-- slot, nothing it would take (and hasn't refused) is left in the normal bags.
for sb = 0, 5 do if IsSpecial(sb) then
	local rFloat, rSink, rSeenGap, rSeenSinker, hasEmpty = -math.huge, -math.huge, false, false, false
	for s = 1, BAG_SIZES[sb] do
		local t = bags[sb][s]
		if t then
			assert(Fits(sb, t), ("%s in special bag %d, which doesn't take it"):format(t.name, sb))
			local w = ns.Rules.Resolve(ns.Bags.ReadSlot(sb, s))
			if show then print(("S%d/%-2d w%-5s %-30s x%d"):format(sb, s, tostring(w), t.name, t.count)) end
			if w < sink then
				assert(not rSeenGap and w >= rFloat, "special bag floaters out of order at " .. sb .. "/" .. s)
				rFloat = w
			else
				rSeenGap, rSeenSinker = true, true
				assert(w >= rSink, "special bag sinkers out of order at " .. sb .. "/" .. s)
				rSink = w
			end
		else
			assert(not rSeenSinker, "gap inside a special bag's sinker block at " .. sb .. "/" .. s)
			rSeenGap, hasEmpty = true, true
			if show then print(("S%d/%-2d   ·"):format(sb, s)) end
		end
	end
	if hasEmpty then
		for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do local t = bags[b][s]
			assert(not (t and Fits(sb, t)),
				("%s left in the normal bags with room in special bag %d"):format(t and t.name or "", sb))
		end end end
	end
end end
-- Identical stacks are never split: within each bag zone, every item signature forms one unbroken
-- run of slots.
local function CheckRuns(bagList)
	local seen, prev = {}, nil
	for _, b in ipairs(bagList) do
		for s = 1, BAG_SIZES[b] do
			local t = bags[b][s]
			local sig = t and (t.link .. tostring(t.isBound) .. (t.set or "")) or nil
			if sig and sig ~= prev then
				assert(not seen[sig], ("identical stacks split: %s at %d/%d"):format(t.name, b, s))
				seen[sig] = true
			end
			prev = sig
		end
	end
end
local mainBags = {}
for b = 0, 4 do if not IsSpecial(b) then mainBags[#mainBags + 1] = b end end
CheckRuns(mainBags)
for b = 0, 5 do if IsSpecial(b) then CheckRuns({ b }) end end
-- Within each run of identical stacks, a partial stack comes after the full ones.
local function CheckPartialLast(bagList)
	local prevSig, sawPartial = nil, false
	for _, b in ipairs(bagList) do
		for s = 1, BAG_SIZES[b] do
			local t = bags[b][s]
			local sig = t and (t.link .. tostring(t.isBound) .. (t.set or "")) or nil
			if sig ~= prevSig then sawPartial = false end
			if t and t.maxStack > 1 then
				if t.count < t.maxStack then
					sawPartial = true
				else
					assert(not sawPartial, ("partial stack before a full one: %s at %d/%d"):format(t.name, b, s))
				end
			end
			prevSig = sig
		end
	end
end
CheckPartialLast(mainBags)
for b = 0, 5 do if IsSpecial(b) then CheckPartialLast({ b }) end end
-- At most one partial stack per item.
local partial = {}
for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
	if t and t.maxStack > 1 and t.count < t.maxStack then
		local k = t.link .. tostring(t.isBound)
		assert(not partial[k], "two partial stacks of " .. t.name)
		partial[k] = true
	end end end
end

-- The stack consolidator (merge-only, the managed-slots branch's auto-sort): afterwards no item has two partial
-- stacks in the normal bags, the special bags are untouched, item counts are unchanged (Run checks), and nothing else moved: every slot holds what
-- it held, the same item topped up or emptied by a merge.
do
	-- One item split between a special bag and the normal bags, both partial: the merger must leave both.
	local split
	for sb = 0, 5 do if IsSpecial(sb) and not split then for s = 1, BAG_SIZES[sb] do local t = bags[sb][s]
		if t and t.maxStack > 1 and t.count >= 2 and not split then
			for b = 0, 4 do if not IsSpecial(b) and not split then for e = 1, BAG_SIZES[b] do
				if not bags[b][e] and not split then
					local c = Copy(t)
					c.count, t.count = 1, t.count - 1
					bags[b][e], split = c, t.name
				end
			end end end
		end
	end end end
	local before, beforeCount = {}, {}
	for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		before[Key(b, s)] = t and t.itemID or false
		beforeCount[Key(b, s)] = t and t.count or 0 end end
	local msg = Run(true, false, function() ns.Sort.Start(true, true) end)
	local partials = {}
	for b = 0, 5 do for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		local was = before[Key(b, s)]
		assert(t == nil or t.itemID == was, ("merge-only moved something into %d/%d"):format(b, s))
		-- Profession, reagent and class bags aren't touched (user, 2026-12-11).
		assert(not IsSpecial(b) or (t and t.count or 0) == beforeCount[Key(b, s)],
			("merge-only touched special bag slot %d/%d"):format(b, s))
		if t and t.maxStack > 1 and t.count < t.maxStack and not IsSpecial(b) then
			local k = t.link .. tostring(t.isBound)
			assert(not partials[k], "merge-only left two partial stacks of " .. t.name)
			partials[k] = true
		end
	end end
	local kinds = ns.Sort.lastMovesByKind
	for kind in pairs(kinds) do assert(kind == "merge", "merge-only made " .. kind .. " moves") end
	assert(LastFinish and LastFinish.kind == "merge", "merge-only didn't finish as a merge")
	print("merge only: " .. msg .. (split and ("; " .. split .. " split with a special bag, left alone") or ""))
end
print("first sort: " .. Run())
Check(arg[3] == "show")
print("second sort: " .. Run())
-- Auto-sort must be satisfied by its own result: right after an auto-sort, another auto-sort
-- (triggered by any later bag or quest-log event) must find nothing to move. Messed up first so the
-- auto-sort has real work to do.
do
	local function Mess()
		local filled, empty = {}, {}
		for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do
			if bags[b][s] then filled[#filled + 1] = { b, s } else empty[#empty + 1] = { b, s } end
		end end end
		for _ = 1, 4 do
			if #filled == 0 or #empty == 0 then break end
			local f = table.remove(filled, math.random(#filled))
			local e = table.remove(empty, 1)
			bags[e[1]][e[2]], bags[f[1]][f[2]] = bags[f[1]][f[2]], nil
		end
	end
	for round = 1, 15 do
		Mess()
		Run(true)
		Run(true)
		assert(ns.Sort.lastMoves == 0, ("auto-sort moved %d more after its own result (round %d)"):format(ns.Sort.lastMoves, round))
	end
	print("auto-sort settles: 15 rounds, a second auto-sort never moved anything")
end

-- Scramble test: shuffle the normal bags into a seeded target (as the test bench does), check every
-- slot got its target, then let auto-sort clean up.
do
	local mainSlots = {}
	for _, sl in ipairs(ns.Bags.Read()) do
		if sl.zone == "main" then mainSlots[#mainSlots + 1] = sl end
	end
	local layout = {}
	for i, sl in ipairs(mainSlots) do layout[i] = sl.item and sl.item.sig or false end
	for i = #layout, 2, -1 do
		local j = math.random(i)
		layout[i], layout[j] = layout[j], layout[i]
	end
	local targets = {}
	for i = 1, #layout do targets[i] = layout[i] or nil end
	local msg = Run(false, false, function() ns.Sort.Scramble(targets, #layout) end)
	for i, sl in ipairs(ns.Bags.Read()) do
		if sl.zone ~= "main" then break end
		local got = sl.item and sl.item.sig or nil
		assert(got == targets[i], ("scramble missed slot %d"):format(i))
	end
	print("scramble test: " .. msg)
	print("cleanup after scramble: " .. Run(true))
	Check(false)
	assert(LastFinish and LastFinish.kind == "auto" and LastFinish.finished, "the cleanup's finish wasn't reported")
end

-- Bags-open test: the same messy start sorted twice by auto-sort, once uninterrupted and once with the
-- bags opened and closed on alternate ticks. Finishing at full speed keeps the same plan, so the same moves.
do
	local function Snapshot()
		local copy = {}
		for b = 0, 5 do copy[b] = {} for s = 1, BAG_SIZES[b] do copy[b][s] = bags[b][s] end end
		return copy
	end
	local function Restore(copy)
		for b = 0, 5 do for s = 1, BAG_SIZES[b] do bags[b][s] = copy[b][s] end end
	end
	-- Make a long chain like the cloak case: the last light item suddenly weighs the least.
	local last
	for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do local t = bags[b][s]
		if t then
			local it = ns.Bags.ReadSlot(b, s)
			if ns.Rules.Resolve(it) < ns.Rules.EmptySpace() then last = it end
		end end end end
	if not last then
		print("bags-open test skipped: nothing floats with these rules")
	else
	ItemEntry(last.itemID, "top")
	local start = Snapshot()
	Run(true)
	local plain = ns.Sort.lastMovesByKind.place or 0
	Check(false)
	Restore(start)
	Run(true, true)
	local interrupted = ns.Sort.lastMovesByKind.place or 0
	Check(false)
	-- Bags opened mid-sort: the rest goes out at once, in the same order, so the placement moves match the
	-- uninterrupted run. Which of two same-item stacks ends where can differ, so the restack phase may
	-- differ by a move; Check above verifies both end states.
	print(("bags-open test: placement moves uninterrupted %d, bags opened every other tick %d"):format(plain, interrupted))
	assert(interrupted == plain, "opening the bags changed the number of placement moves")
	ItemEntry(last.itemID, nil)
	Run(true)
	end
end

if arg[3] == "bench" then
	-- Realistic events from a sorted bag; each followed by an auto-sort. Moves per event averaged.
	Measured = { plans = 0, ours = 0, best = 0, worse = 0, unproven = 0, oursUnproven = 0, worst = 0 } -- everyday events only
	local nextID = 900000
	local function MainSlots()
		local list = {}
		for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do list[#list + 1] = { b, s } end end end
		return list
	end
	local function FirstFree()
		for _, p in ipairs(MainSlots()) do if not bags[p[1]][p[2]] then return p end end
	end
	local function RandomItemSlot(filter)
		local found = {}
		for _, p in ipairs(MainSlots()) do
			local t = bags[p[1]][p[2]]
			if t and (not filter or filter(t)) then found[#found + 1] = p end
		end
		return #found > 0 and found[math.random(#found)] or nil
	end
	local function Clone(t, fresh)
		local c = {}
		for k, v in pairs(t) do c[k] = v end
		if fresh then
			nextID = nextID + 1
			c.itemID, c.link, c.name = nextID, "item:" .. nextID, t.name .. " (new)"
			byID[nextID] = c
		end
		c.count = 1
		return c
	end
	local function Moves() Run(true) return ns.Sort.lastMoves end
	local results = {}
	local function Record(name, m)
		SimEvent = nil
		local r = results[name] or { n = 0, total = 0 }
		r.n, r.total = r.n + 1, r.total + m
		results[name] = r
	end
	local isGear = function(t) return t.classID == 2 or t.classID == 4 end
	for trial = 1, 60 do
		-- 1. Loot and use: one item used up, one new item arrives (half match something already here).
		local used = RandomItemSlot()
		if used then bags[used[1]][used[2]] = nil end
		local pick = templates[math.random(#templates)]
		local p = FirstFree()
		if p then bags[p[1]][p[2]] = Clone(pick, math.random() < 0.5) end
		SimEvent = "loot + use" Record("loot + use", Moves())
		-- 2. Set swap: four gear pieces leave, four set pieces arrive.
		for _ = 1, 4 do
			local g = RandomItemSlot(isGear)
			if g then bags[g[1]][g[2]] = nil end
		end
		for _ = 1, 4 do
			local gearTemplates = {}
			for _, t in ipairs(templates) do if isGear(t) then gearTemplates[#gearTemplates + 1] = t end end
			local c = Clone(gearTemplates[math.random(#gearTemplates)], true)
			c.set = math.random() < 0.5 and "Tank" or "Healer"
			local f = FirstFree()
			if f then bags[f[1]][f[2]] = c end
		end
		SimEvent = "set swap" Record("set swap", Moves())
		-- 3. Ordering edit: move the entry deciding a random item one place up or down, sort, put it back, sort.
		local any = RandomItemSlot()
		local item = any and ns.Bags.ReadSlot(any[1], any[2])
		local levels, winner
		if item then levels, winner = ns.Rules.Explain(item) end -- ("item and Explain()" keeps one value only)
		if item and levels[winner].kind ~= "default" then
			local copy, list, at = ns.Rules.CopyOrder(), ns.Rules.CopyOrder(), nil
			for i, e in ipairs(list) do
				for _, r in ipairs(e.rules or {}) do
					if r.kind == levels[winner].kind and r.key == levels[winner].key then at = i end
				end
			end
			local to = math.max(1, math.min(#list, at + (math.random() < 0.5 and -1 or 1)))
			list[at], list[to] = list[to], list[at]
			ns.Rules.SetOrder(list)
			SimEvent = "weight edit" Record("weight edit", Moves())
			ns.Rules.SetOrder(copy)
			SimEvent = "weight edit" Record("weight edit", Moves())
		end
		-- 4. Multi-loot: three items arrive at once (half match something here), then later three
		-- random items are used up. Bands shift by up to 3, where group rotations should matter.
		for _ = 1, 3 do
			local f = FirstFree()
			if f then bags[f[1]][f[2]] = Clone(templates[math.random(#templates)], math.random() < 0.5) end
		end
		SimEvent = "loot 3" Record("loot 3", Moves())
		for _ = 1, 3 do
			local u = RandomItemSlot()
			if u then bags[u[1]][u[2]] = nil end
		end
		SimEvent = "use 3" Record("use 3", Moves())
		Check(false)
	end
	if MEASURE then
		for name, e in pairs(Bracket) do
			print(("BRACKET\t%s\t%d\t%d\t%d\t%d\t%d"):format(name, e.plans, e.ours, e.found, e.floor, e.better))
		end
		local m = Measured
		print(("MEASURE plans %d ours %d best %d worse %d worst %d unproven %d oursUnproven %d"):format(
			m.plans, m.ours, m.best, m.worse, m.worst, m.unproven, m.oursUnproven))
	end
	for _, name in ipairs({ "loot + use", "set swap", "weight edit", "loot 3", "use 3" }) do
		local r = results[name]
		print(("BENCH %-12s %.2f moves/event over %d events"):format(name, r.total / r.n, r.n))
	end
	os.exit(0)
end

-- Scenario: the user's "item 99 goes to the top": the last floater suddenly weighs less than
-- everything, so every floater above it shifts down by one.
local lastFloater
for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do local t = bags[b][s]
	if t then
		local item = ns.Bags.ReadSlot(b, s)
		if ns.Rules.Resolve(item) < ns.Rules.EmptySpace() then lastFloater = item end
	end end end end
if not lastFloater then
	print("top/bottom scenario skipped: nothing floats with these rules")
else
ItemEntry(lastFloater.itemID, "top")
print("to the top (" .. lastFloater.name .. "): " .. Run())
Check(false)
-- And back down again.
ItemEntry(lastFloater.itemID, "bottom")
print("to the bottom: " .. Run())
Check(false)
-- Auto-sort path: streamed and quiet. Clearing the weight sends the bracers back down.
ItemEntry(lastFloater.itemID, nil)
ns.Sort.testBudgetMs = 1
Run(true)
Check(false)
print(("streamed: %d moves, %d rounds, over %d frames"):format(ns.Sort.lastMoves, ns.Sort.lastRounds, ns.Sort.lastFrames))
end
-- Shuffle the normal bags (a big reshuffle, like clearing most of the Ordering), leaving out the given slots.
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
-- A full-speed sort after a big reshuffle (like closing the window after clearing most of the Ordering, with the
-- bags open): never more swaps waiting for the game at once than the players' lanes, same result as always.
ShuffleMain()
MostLocked = 0
print("full-speed sort after a big reshuffle: " .. Run(false, false))
assert(MostLocked <= 2 * ns.Sort.Lanes("hurry"), ("more than %d swaps waited for the game at once (%d slots)"):format(
	ns.Sort.Lanes("hurry"), MostLocked))
Check(false)
print(("full-speed sort: at most %d swaps waiting for the game at once"):format(MostLocked // 2))

-- Swap lanes per kind of sort (the debug addon's settings, Sort.testLanes): a full-speed sort with N lanes fills
-- them, never has more than N swaps waiting for the game, and gets the same result.
for _, lanes in ipairs({ 2, 4, 6 }) do
	ns.Sort.testLanes = { hurry = lanes }
	ShuffleMain()
	MostLocked, MostPerFrame = 0, 0
	local r = Run(false, false)
	assert(MostLocked <= 2 * lanes, ("%d lanes: %d swaps waited at once"):format(lanes, MostLocked // 2))
	assert(MostLocked > 2, ("%d lanes: never more than one swap waited"):format(lanes))
	Check(false)
	print(("%d swap lanes: %s (at most %d waiting at once, %d sent in one frame)"):format(lanes, r, MostLocked // 2,
		MostPerFrame))
end
-- One swap per frame (the players' default): the lanes still fill, but no frame sends two.
ns.Sort.testLanes, ns.Sort.testOnePerFrame = { hurry = 4 }, nil
ShuffleMain()
MostLocked, MostPerFrame = 0, 0
local onePer = Run(false, false)
assert(MostPerFrame == 1, MostPerFrame .. " swaps sent in one frame with one per frame on")
assert(MostLocked > 2, "one per frame kept the lanes from filling")
Check(false)
print(("4 swap lanes, one per frame: %s (at most %d waiting at once)"):format(onePer, MostLocked // 2))
-- Switched off for testing: still sorts the same.
ns.Sort.testOnePerFrame = false
ShuffleMain()
Run(false, false)
Check(false)
ns.Sort.testOnePerFrame = nil
-- Each kind keeps its own lanes: auto-sort with the bags closed set to 1 while full speed has 4.
ns.Sort.testLanes.auto = 1
ShuffleMain()
MostLocked = 0
Run(true, false)
assert(MostLocked <= 2, "auto-sort with the bags closed used the full-speed lanes")
Check(false)
-- An auto-sort that finds the bags open switches to the bags-open lanes.
ns.Sort.testLanes = { hurry = 3 }
ShuffleMain()
MostLocked = 0
Run(true, true)
assert(MostLocked <= 6 and MostLocked > 2, "an auto-sort with the bags open didn't use its lanes: " .. MostLocked)
Check(false)
assert(ns.Sort.Lanes("hurry") == 3 and ns.Sort.Lanes("auto") == ns.Sort.LANES.auto, "a kind not set lost its lanes")
-- Only the two kinds of auto-sort remain (the redesign: no edit or button sorts).
assert(#ns.Sort.LANE_KINDS == 2 and ns.Sort.LANES.edit == nil and ns.Sort.LANES.button == nil,
	"edit or button sorts still have lanes")
-- Without test settings (no debug addon), every kind gets the players' lanes.
ns.Sort.testLanes = nil
assert(ns.Sort.Lanes("auto") == 6 and ns.Sort.Lanes("hurry") == 6 and ns.Sort.OnePerFrame(),
	"players don't get 6 lanes, one per frame")
print("lanes per kind of sort OK")

-- A slot the game never unlocks: the sort leaves that item where it is, says nothing, sorts everything else
-- around it and finishes; the next sort finds nothing to do.
local stuckB, stuckS
for s = 1, BAG_SIZES[0] do if bags[0][s] and not stuckB then stuckB, stuckS = 0, s end end
local stuckItem = bags[stuckB][stuckS]
stuckLocked[Key(stuckB, stuckS)] = true
ShuffleMain({ [Key(stuckB, stuckS)] = true })
local before = #messages
local result = Run(false, false, EditSort)
print("with a stuck slot: " .. result)
assert(result:find("^sorted") or result:find("^already sorted"), "the sort didn't finish around a stuck slot: " .. result)
assert(bags[stuckB][stuckS] == stuckItem, "the stuck item moved")
for i = before + 1, #messages do
	assert(not messages[i]:find("locked"), "a message about the locked item: " .. messages[i])
end
local again = Run(false, false, EditSort)
assert(again:find("^already sorted"), "a second sort around the stuck slot still moved things: " .. again)
stuckLocked = {}
Run(true)
Check(false)
print("stuck slot: sorted around it without a word, and sorted normally once it unlocked")

-- A swap the game ignores (user, 2026-11-29: at the end of a battleground): the sort leaves those two slots where
-- they are, finishes everything else without a word (before, it repeated the swap and stopped with "stuck
-- repeating"), and the next sort, once the game takes moves again, sorts them too.
ShuffleMain()
local ignB, ignS
for s = 1, BAG_SIZES[0] do if bags[0][s] and not ignB then ignB, ignS = 0, s end end
local ignItem = bags[ignB][ignS]
ignoring[Key(ignB, ignS)] = true
local landedBefore = NotLanded
before = #messages
result = Run(false, false, EditSort)
print("with a swap the game ignores: " .. result .. (" (%d ignored)"):format(Ignored))
assert(result:find("^sorted") or result:find("^already sorted"), "the sort didn't finish around an ignored swap: " .. result)
assert(bags[ignB][ignS] == ignItem, "the ignored slot's item moved")
assert(Ignored > 0, "no swap was ignored: the test slot never needed to move")
for i = before + 1, #messages do
	assert(not messages[i]:find("stuck"), "a message about the ignored swap: " .. messages[i])
end
NotLanded = landedBefore -- the ignored swaps' "not landed" lines were expected
ignoring = {}
Run(true)
Check(false)
print("ignored swap: sorted around it without a word, and sorted normally once the game took moves again")

-- An auto-sort when a battleground has ended: it stops at once, moves nothing and says nothing (auto-sort tries
-- again once you've left).
ShuffleMain()
simBattlegroundOver = true
before = #messages
Run(true)
assert(ns.Sort.lastMoves == 0, "an auto-sort moved things after a battleground ended")
assert(#messages == before, "an auto-sort stopped by a battleground's end said something: " .. tostring(messages[#messages]))
simBattlegroundOver = false
Run(true)
Check(false)
print("battleground over: auto-sort waited, then sorted")

-- A class bag (quiver, soul bag) is left alone inside (user, 2026-11-29): its stacks aren't merged, restacked or
-- rearranged, however mixed up. Bag 3 plays it, so only on seeds where it's a special bag; its "arrows" are mining
-- items (what the simulated bag takes), two partial stacks of one with another between them, which a normal sort would
-- merge and group.
for _, family in ipairs(bag3Mining and { 1, 4 } or {}) do
	local function Arrow(id, name, count)
		byID[id] = byID[id] or { itemID = id, name = name, link = "item:" .. id, count = count, maxStack = 200, quality = 1,
			isBound = false, classID = 6, subclassID = 2, equipLoc = "INVTYPE_AMMO", family = MINING }
		local t = Copy(byID[id]); t.count = count
		return t
	end
	local keep = {}
	for s = 1, BAG_SIZES[3] do keep[s] = bags[3][s]; bags[3][s] = nil end
	bags[3][1], bags[3][2], bags[3][3] = Arrow(9201, "Razor Arrow", 120), Arrow(9202, "Rough Arrow", 200),
		Arrow(9201, "Razor Arrow", 50)
	local function Snapshot()
		local out = {}
		for s = 1, BAG_SIZES[3] do local t = bags[3][s]; out[s] = t and (t.itemID .. "x" .. t.count) or "-" end
		return table.concat(out, " ")
	end
	local snapshot = Snapshot()
	simFamily3 = family
	Run(true)
	Run(false, false)
	assert(Snapshot() == snapshot, ("a sort changed class bag %d: %s -> %s"):format(family, snapshot, Snapshot()))
	simFamily3 = nil
	for s = 1, BAG_SIZES[3] do bags[3][s] = keep[s] end
	Run(true)
	Check(false)
	print(("class bag (family %d): left alone inside, auto-sort and a full-speed sort"):format(family))
end
if not bag3Mining then
	print("class bags: skipped (no special bag 3 on this seed)")
end
-- A profession bag is still sorted inside: the same mix in bag 3 as a mining bag gets merged.
if bag3Mining then
	local keep = {}
	for s = 1, BAG_SIZES[3] do keep[s] = bags[3][s]; bags[3][s] = nil end
	local a, b, c = Copy(byID[9201]), Copy(byID[9202]), Copy(byID[9201])
	a.count, b.count, c.count = 120, 200, 50
	bags[3][1], bags[3][2], bags[3][3] = a, b, c
	Run(true)
	assert(bags[3][3] == nil or bags[3][1].count ~= 120, "a profession bag wasn't sorted inside")
	for s = 1, BAG_SIZES[3] do bags[3][s] = keep[s] end
	Run(true)
	print("profession bag: still sorted inside")
end

-- Sort.Preview, the Ordering's Your Bags: after a change to the order, the preview shows, slot by slot, the item the
-- sort then puts there (from settled bags, so no merges are pending).
do
	Run(true)
	local keep = ns.Rules.CopyOrder()
	local list = ns.Rules.CopyOrder()
	for i, e in ipairs(list) do if e.divider then table.remove(list, i) break end end
	table.insert(list, 1, { divider = true }) -- the Empty Space to the top: everything packs to the bottom
	ns.Rules.SetOrder(list)
	local pv = ns.Sort.Preview()
	Run(false)
	local i, checked = 0, 0
	for _, sl in ipairs(ns.Bags.Read()) do
		if sl.zone == "main" then
			i = i + 1
			local want, got = pv[i] and pv[i].sig or "-", sl.item and sl.item.sig or "-"
			assert(want == got, ("preview slot %d: %s, the sort put %s"):format(i, want, got))
			checked = checked + 1
		end
	end
	ns.Rules.SetOrder(keep)
	Run(true)
	print(("preview: %d slots shown as the sort then left them"):format(checked))
end

-- A full-speed sort (a scramble's path) cut short by combat: it stops at once and says nothing; nothing starts it
-- again (only auto-sort resumes after combat, through AutoSort). The next auto-sort finishes the job.
do
	ShuffleMain()
	local before = #messages
	ns.Sort.Start(false)
	for _ = 1, 3 do now = now + 0.05 tickFn() end
	InCombatLockdown = function() return true end
	ns.Sort.OnCombatStart()
	assert(not ns.Sort.IsRunning(), "combat didn't stop the full-speed sort")
	assert(LastFinish and LastFinish.message == "stopped: combat", "the sort's finish didn't say combat")
	InCombatLockdown = function() return false end
	assert(ns.Sort.OnCombatEnd == nil, "a sort still restarts itself after combat")
	local result = Run(true)
	assert(result:find("^sorted") or result:find("^already sorted"), "auto-sort didn't finish after combat: " .. result)
	Check(false)
	assert(#messages == before, "the combat stop said something in chat: " .. tostring(messages[#messages]))
	print("combat: a full-speed sort stops quietly; auto-sort finishes after combat")
end

-- Nothing ordered yet (user, 2026-12-02: no rules, no sorting): Your Bags shows the bags exactly as they are, gaps
-- included. (Auto-sort doesn't run then: dev/autosort_check.lua.)
do
	ShuffleMain()
	local keep = ns.Rules.CopyOrder()
	ns.Rules.SetOrder({ { divider = true } })
	assert(not ns.Rules.HasEntries(), "an Ordering of just the Empty Space has entries")
	local pv, n = ns.Sort.Preview()
	local i, gaps = 0, 0
	for _, sl in ipairs(ns.Bags.Read()) do
		if sl.zone == "main" then
			i = i + 1
			local want, got = sl.item and sl.item.sig or "-", pv[i] and pv[i].sig or "-"
			assert(want == got, ("no entries, preview slot %d: %s, the bags hold %s"):format(i, got, want))
			if not sl.item and i < n then gaps = gaps + 1 end
		end
	end
	assert(i == n and gaps > 0, "no entries: the preview's slot count is off, or the shuffle left no gaps to keep")
	ns.Rules.SetOrder(keep)
	Run(true)
	print(("no entries: the preview is the bags as they are (%d slots, %d gaps kept)"):format(n, gaps))
end

-- Sort.Arrange, the view's exact order (REDESIGN.md, "Next"; user, 2026-12-11): every item once; entries in their
-- order, floaters from the top, sinkers at the bottom, Free Space between; inside an entry by class, subclass, item
-- ID, then bigger stacks away from Free Space (mirrored below it); and the same answer however the bags are shuffled.
do
	ShuffleMain()
	local out, n = ns.Sort.Arrange()
	local seen, items = {}, 0
	for _, sl in ipairs(ns.Bags.Read()) do
		if sl.zone == "main" and sl.item then items = items + 1 end
	end
	local sink = ns.Rules.EmptySpace()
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
	local again = ns.Sort.Arrange()
	for p = 1, n do
		assert(first[p] == (again[p] and (again[p].sig .. "x" .. again[p].count) or "-"), "Arrange depends on the shuffle at " .. p)
	end
	Run(true)
	print(("arrange: %d items in an exact order, the same after a shuffle"):format(items))
end

-- A class bag is fill only (user, 2026-12-01): what fits is moved in; nothing is moved out of it. Bag 3 plays a class bag whose family the mining items share.
if bag3Mining then
	local keep = {}
	for s = 1, BAG_SIZES[3] do keep[s] = bags[3][s]; bags[3][s] = nil end
	local ore = Copy(byID[9201]); ore.count = 30
	local freeB, freeS
	for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do
		if not bags[b][s] and not freeB then freeB, freeS = b, s end
	end end end
	if freeB then
		bags[freeB][freeS] = ore
		simFamily3 = 1 + MINING
		Run(true)
		local inClassBag = false
		for s = 1, BAG_SIZES[3] do if bags[3][s] and bags[3][s].itemID == 9201 then inClassBag = true end end
		assert(inClassBag, "a class bag wasn't filled")
		Run(true)
		assert(ns.Sort.lastMoves == 0, "an item was moved back out of a class bag")
		simFamily3 = nil
		for b = 0, 4 do for s = 1, BAG_SIZES[b] do if bags[b][s] and bags[b][s].itemID == 9201 then bags[b][s] = nil end end end
		for s = 1, BAG_SIZES[3] do bags[3][s] = keep[s] end
		Run(true)
		print("class bag: filled; nothing moved out")
	end
else
	print("class bag fill: skipped (no special bag 3 on this seed)")
end

-- A spare bag or quiver (user, 2026-11-29): the game gives it the family of what it holds, but it goes in no
-- special bag itself.
byID[9100] = { itemID = 9100, name = "Spare Quiver", link = "item:9100", count = 1, maxStack = 1, quality = 1,
	isBound = false, classID = 11, subclassID = 2, equipLoc = "INVTYPE_QUIVER", family = MINING }
local keepSlot = bags[0][1]
bags[0][1] = byID[9100]
local quiver = ns.Bags.ReadSlot(0, 1)
assert(quiver.family == 0 and not ns.Bags.Fits(quiver, { kind = "family", family = MINING }),
	"a spare quiver counts as something its own kind of bag takes")
bags[0][1] = keepSlot
print("spare bag or quiver: never sent into a special bag")

-- A move into a special bag that the game ignores: refused for the session, not sent again every sort. (Top-ups of
-- a stack already in that bag, ignored too here, are tried again: an item stacked there clearly fits.)
local specialB, specialItem, specialS
for s = 1, BAG_SIZES[5] or 0 do if bags[5][s] and not specialItem then specialB, specialS, specialItem = 5, s, bags[5][s] end end
local freeB, freeS
for b = 0, 4 do if not IsSpecial(b) then for s = 1, BAG_SIZES[b] do
	if not bags[b][s] and not freeB then freeB, freeS = b, s end
end end end
if specialItem and freeB then
	bags[freeB][freeS], bags[specialB][specialS] = specialItem, nil
	for s = 1, BAG_SIZES[5] do ignoring[Key(5, s)] = true end
	ns.Bags.refused = {}
	landedBefore, Ignored = NotLanded, 0
	Run(true)
	assert(Ignored > 0 and next(ns.Bags.refused), "an ignored move into a special bag wasn't refused for the session")
	Transfers = 0
	Run(true)
	assert(Transfers == 0, "a refused item was sent into the special bag again")
	NotLanded = landedBefore
	ignoring, ns.Bags.refused = {}, {}
	Run(true)
	print("ignored move into a special bag: refused for the session, not sent again")
else
	print("ignored move into a special bag: skipped (nothing in the special bag, or no room in the normal bags)")
end

-- A second sort after auto-sort (user, 2026-11-28: "clicking the sort button should do nothing now"; the button has
-- gone since, but the check stands): every sort uses the same order, so once auto-sort has sorted, another finds
-- nothing to do, also after loot and use.
do
	local mainSlots = {}
	for b = 0, 4 do
		if not IsSpecial(b) then
			for s = 1, BAG_SIZES[b] do mainSlots[#mainSlots + 1] = { b, s } end
		end
	end
	Run(true)
	for event = 1, 30 do
		-- One item used up, and one of another item arrives in the first free slot.
		local filled, free = {}, nil
		for _, p in ipairs(mainSlots) do
			if bags[p[1]][p[2]] then filled[#filled + 1] = p elseif not free then free = p end
		end
		local used, from = filled[math.random(#filled)], filled[math.random(#filled)]
		local c = {}
		for k, v in pairs(bags[from[1]][from[2]]) do c[k] = v end
		c.count = 1
		bags[used[1]][used[2]] = nil
		if free then bags[free[1]][free[2]] = c end
		Run(true)
		local again = Run(false)
		assert(again:find("^already sorted"), ("event %d: a second sort moved things after auto-sort: %s"):format(event,
			again))
	end
	Check(false)
	print("a second sort after auto-sort: nothing to do, after each of 30 loot-and-use events")
end

print(("in-flight check: %d waits for the game timed out"):format(NotLanded))
assert(NotLanded == 0, "a swap didn't land the way Sort.lua predicted")
-- The sort never writes to chat (user, 2026-12-01).
assert(#messages == 0, "the sort wrote to chat: " .. tostring(messages[1]))
-- Without the debug addon (none here), nothing of it is saved in the player's save.
for _, key in ipairs({ "sortTrace", "benchHistory", "lastScan", "benchMode", "benchSeed", "benchStatusText",
	"swapLanes", "onePerFrame" }) do
	assert(DisorderItemManagerDB[key] == nil, "debug data in the player's save without the debug addon: " .. key)
end
print("OK")
