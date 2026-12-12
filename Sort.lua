-- Sort: the engine that moves items, and the view's order (Sort.Arrange, for BagView.lua and Items).
--
-- Nothing is sorted by moving items any more (user, 2026-12-11: the bags are shown in order instead, BagView.lua;
-- the full sort, its placement planner and its moves into profession bags were removed). Two kinds of run move
-- items: the stack consolidator (auto-sort, AutoSort.lua), which merges partial stacks in the normal bags, and the
-- debug addon's scramble (Sort.Scramble), which swaps items about to check the view doesn't change.
--
-- It works in rounds. Each round sends every move that can go out at once (no slot used twice) and
-- waits for the game to confirm them. Every round re-reads the bags and checks them against
-- the plan, so looting or the user moving something mid-sort just triggers a fresh plan.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Sort.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Sort = {}
ns.Sort = Sort

local TICK = 0.05         -- seconds between checks
local UPDATE_TIMEOUT = 2  -- seconds to wait for the game to confirm a move
local CURSOR_TIMEOUT = 3  -- seconds to wait for the user to drop something from the cursor
local MAX_MOVES = 1000
local MAX_REPEATS = 3     -- same batch this many times in a row = stuck
-- Swap lanes: how many of our swaps may wait for the game at once, per kind of sort (see SortKind). Players get
-- these; the debug addon can set others (Debug > Tools) to find what the game takes. 6 lanes, one swap sent per
-- frame (user, 2026-11-28: "6x1 seems solid"). Every stuck swap ever traced came from Ordering edit sorts, which are
-- gone with button sorts: auto-sort is the only sort (docs/NOTES.md, "Swap lanes testing").
local LANES = { auto = 6, hurry = 6 }
local ONE_PER_FRAME = true -- at most one swap sent per frame, however many lanes
local LAND_WAIT = 2       -- seconds to wait for our swaps to land before carrying on around whatever is still locked
local LAND_CHECK = 0.05   -- seconds between looks at the bags while waiting for swaps to land

local ticker
local moves, rounds, startedAt, lastKey, repeats
local waitingForUpdate, waitStarted, cursorSince
local flying, lastLandCheck -- our swaps sent and not yet landed (see Fly)
local skipTraced -- locked slots this sort has already noted in the trace
local ignored -- slots of swaps the game ignored this sort: left where they are until the next sort (WaitingToLand)
local lanesNoted, lanesPath -- the lanes last written to the trace, and every kind/lanes this sort ran with


-- The debug addon's sort trace (Debug.lua, ns.SortTrace): what the sort does, step by step. Nothing without it.
local function Trace(...)
	if ns.SortTrace then
		ns.SortTrace(...)
	end
end

local function SlotText(s)
	return ("%d/%d %s"):format(s.bag, s.slot, s.item and (s.item.link or s.item.itemID) or "empty")
end
local quiet    -- auto-sort, paced; false only for the debug addon's scramble, at full speed
local cpuMs = 0 -- our own Lua time during the current sort
local movesByKind = {} -- this run's moves per kind (merge, swap), for tests
local sendMs, maxSwapMs = 0, 0 -- of which: making the swaps (including handlers the game runs inside them)
local movesDone = 0 -- swaps sent so far in this sort, for the progress sweep
local sending  -- { batch, keys, i }: a round being streamed out over several frames
local hurry    -- an auto-sort finishing at full speed because the bags opened
local mode = "merge" -- the stack consolidator; or "scramble": the test bench's swaps (Sort.Scramble)
local scrambleSwaps, scrambleNext -- the scramble's swaps ({ a, b } positions) and the next one to send

-- Watchers (the debug addon's test bench and frame timing): fn(event, info) when a sort starts ("start") and when it
-- stops ("finish", with what it did). None for players.
local watchers = {}
function Sort.Watch(fn)
	watchers[#watchers + 1] = fn
end
local function Notify(event, info)
	for _, fn in ipairs(watchers) do
		fn(event, info)
	end
end


-- Planning ------------------------------------------------------------------------------------

local EMPTY = ""

local function SigAt(s)
	return s.item and s.item.sig or EMPTY
end

-- All stack merges for this round, in the normal bags only (user, 2026-12-11: never touch a class bag or trade
-- bag). For each item with two or more partial stacks, pair them up from both ends (first <- last, second <-
-- second-to-last, ...), so no slot is used twice.
local function MergeMoves(slots)
	local partials, order = {}, {}
	for _, s in ipairs(slots) do
		local item = s.item
		if item and s.zone == "main" and item.maxStack > 1 and item.count < item.maxStack then
			local list = partials[item.sig]
			if not list then
				list = {}
				partials[item.sig] = list
				order[#order + 1] = item.sig
			end
			list[#list + 1] = s
		end
	end
	local batch = {}
	for _, sig in ipairs(order) do
		local list = partials[sig]
		local i, j = 1, #list
		while i < j do
			local dst, src = list[i], list[j]
			local amount = math.min(src.item.count, dst.item.maxStack - dst.item.count)
			batch[#batch + 1] = { kind = "merge", src = src, dst = dst, amount = amount }
			i, j = i + 1, j - 1
		end
	end
	return batch
end

-- The scramble's next round (the debug addon's test bench, Sort.Scramble): swaps from the front of its list, in
-- order, up to the first that shares a slot with one already in the round (that one waits for the next round, so
-- the swaps happen in the order given). Positions are normal-bag slots in on-screen order. A swap of two empty
-- slots, or of two stacks of the same item (the game would merge them), does nothing and is dropped; so is one
-- touching a slot the game has locked.
local function ScrambleRound(all)
	local batch, used = {}, {}
	while scrambleSwaps[scrambleNext] do
		local swap = scrambleSwaps[scrambleNext]
		local sa, sb = all[swap[1]], all[swap[2]]
		if used[swap[1]] or used[swap[2]] then
			break
		end
		scrambleNext = scrambleNext + 1
		if sa and sb and sa.zone == "main" and sb.zone == "main" and SigAt(sa) ~= SigAt(sb)
			and not (sa.item and sa.item.isLocked) and not (sb.item and sb.item.isLocked) then
			used[swap[1]], used[swap[2]] = true, true
			-- The game moves from a slot with an item; if one side is empty, start from the other.
			if sa.item then
				batch[#batch + 1] = { kind = "swap", src = sa, dst = sb }
			else
				batch[#batch + 1] = { kind = "swap", src = sb, dst = sa }
			end
		end
	end
	return batch
end

-- The view's order (docs/REDESIGN.md, "Next"; the Slot probe in the debug addon): nothing moves, so every item gets
-- an exact place instead of the partial order (user, 2026-12-11). By its entry's place, then within an entry: class,
-- subclass, item ID (copies of one item together), then bigger stacks away from Free Space, the partial stack
-- nearest it. Below Free Space the order inside an entry reads from the bottom edge, as a combined entry's rules do
-- (Rules.lua's Index), so a stack's place mirrors too. Items not ordered yet, attached to Free Space, are ordered the
-- same way. Returns: per normal-bag slot in on-screen order the item shown there or nil, the
-- slot count, and the slots.
local function FromEdge(a, b)
	if a.classID ~= b.classID then
		return a.classID < b.classID
	end
	if a.subclassID ~= b.subclassID then
		return a.subclassID < b.subclassID
	end
	if a.itemID ~= b.itemID then
		return a.itemID < b.itemID
	end
	if a.sig ~= b.sig then
		return a.sig < b.sig
	end
	if a.count ~= b.count then
		return a.count > b.count
	end
	return a.index < b.index
end

function Sort.Arrange()
	local main = {}
	for _, s in ipairs(ns.Bags.Read()) do
		if s.zone == "main" then
			main[#main + 1] = s
		end
	end
	local out = {}
	if not ns.Rules.HasEntries() then
		for p, s in ipairs(main) do
			out[p] = s.item
		end
		return out, #main, main
	end
	local emptySpace = ns.Rules.EmptySpace()
	local floaters, sinkers = {}, {}
	for index, s in ipairs(main) do
		local item = s.item
		if item then
			item.place, item.index = ns.Rules.Resolve(item), index
			local list = item.place < emptySpace and floaters or sinkers
			list[#list + 1] = item
		end
	end
	table.sort(floaters, function(a, b)
		if a.place ~= b.place then
			return a.place < b.place
		end
		return FromEdge(a, b)
	end)
	table.sort(sinkers, function(a, b)
		if a.place ~= b.place then
			return a.place < b.place
		end
		return FromEdge(b, a) -- on screen top to bottom, so the bottom edge's first item comes last
	end)
	for i, item in ipairs(floaters) do
		out[i] = item
	end
	local first = #main - #sinkers
	for i, item in ipairs(sinkers) do
		out[first + i] = item
	end
	return out, #main, main
end

-- Executing ----------------------------------------------------------------------------------

-- success = the sort finished normally. msg says how it ended: for the trace and the watchers (the debug addon),
-- never chat (user, 2026-12-01: no chat for sorts; the trace has it).
local function Stop(msg, success)
	Trace("stop", success and "ok" or "not ok", msg)
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	waitingForUpdate = false
	sending = nil
	flying = nil
	hurry = false
	if Sort.sender then
		Sort.sender:Hide()
	end
	if GetCursorInfo() then
		ClearCursor()
	end
	ns.Sound.UnmuteItemSounds()
	Sort.lastCpuMs, Sort.lastMoves, Sort.lastRounds = cpuMs, moves, rounds
	Sort.lastMovesByKind = movesByKind
	Sort.lastSendMs, Sort.lastMaxSwapMs = sendMs, maxSwapMs
	local wasScramble = mode == "scramble"
	local info = {
		kind = wasScramble and "scramble" or "merge",
		lanes = table.concat(lanesPath or {}, ", "), startedAt = startedAt, seconds = GetTime() - (startedAt or 0),
		moves = moves or 0, rounds = rounds or 0, cpuMs = cpuMs, finished = success or false, message = msg,
	}
	mode, scrambleSwaps, scrambleNext = "merge", nil, nil
	ns.OnSortFinished(success)
	Notify("finish", info)
	if wasScramble and success then
		ns.AutoSort.Resume() -- the scramble's own moves didn't count as changes; let auto-sort clean up
	end
end

-- Moving items is forbidden in combat (the game blocks it with ADDON_ACTION_BLOCKED), so every
-- path that sends a swap checks first. An auto-sort stops and finishes after combat through auto-sort, without a
-- word (user, 2026-11-29 and 12-01); a scramble just stops.
local function CombatStop()
	if quiet then
		Trace("combat: auto-sort stops until combat is over")
		Stop("stopped: combat")
		ns.AutoSort.Resume()
	else
		Trace("combat: the scramble stops")
		Stop("stopped: combat")
	end
end

-- An auto-sort that finds the bags open finishes at full speed: everything left goes out at once, in the
-- same order, so the bags settle within a round or two of opening (user, 2026-11-26: always "finish"; the
-- old "pause" mode, which waited with the plan kept until the bags closed, was removed in 0.20).
local function HurryIfBagsOpen()
	if quiet and not hurry and ns.AutoSort.BagsOpen() then
		hurry = true
	end
end

function Sort.IsQuiet()
	return quiet
end

function Sort.OnCombatStart()
	if ticker then
		CombatStop()
	end
end

-- A move left the item on the cursor: the game refused it. The run stops (Stop clears the cursor). Returns true if
-- the run can continue: never, now that the moves into special bags are gone.
local function HandleFailedMove(move, key)
	Stop("stopped: a move didn't go through: " .. key)
	return false
end

local ExecuteSwap

-- Moves in flight (user, 2026-11-27): once a swap is sent, neither of its slots is touched again until the game
-- shows it landed, and no more swaps wait for the game at once than the sort has lanes (Sort.Lanes). Each swap
-- records when it was sent and what its two slots should hold once it lands (bag*1000+slot -> { sig, count }).
local function Fly(move)
	local src, dst = move.src, move.dst
	local si, di = src.item, dst.item
	local f = {}
	-- What the two slots held when it was sent, to tell a swap the game ignored (see WaitingToLand).
	local before = {
		[src.bag * 1000 + src.slot] = { sig = si.sig, count = si.count },
		[dst.bag * 1000 + dst.slot] = { sig = di and di.sig or EMPTY, count = di and di.count or 0 },
	}
	local flight = { at = GetTime(), slots = f, before = before, move = move }
	if move.kind == "merge" then
		-- Part (or all) of the source stack onto the destination stack of the same item.
		local left = si.count - move.amount
		f[src.bag * 1000 + src.slot] = { sig = left > 0 and si.sig or EMPTY, count = left > 0 and left or 0 }
		f[dst.bag * 1000 + dst.slot] = { sig = di.sig, count = di.count + move.amount }
	else
		-- A swap (or a move into an empty slot): the two slots trade contents.
		f[src.bag * 1000 + src.slot] = { sig = di and di.sig or EMPTY, count = di and di.count or 0 }
		f[dst.bag * 1000 + dst.slot] = { sig = si.sig, count = si.count }
	end
	flying = flying or {}
	flying[#flying + 1] = flight
end

-- The kind of sort running, which picks its swap lanes: auto-sort with the bags closed ("auto"), or at full speed
-- ("hurry": an auto-sort finishing because the bags opened, and the test bench's scramble).
local function SortKind()
	return quiet and not hurry and "auto" or "hurry"
end

Sort.LANE_KINDS = { "auto", "hurry" } -- in the order Debug > Tools lists them
Sort.LANES = LANES

-- Test settings, set only by the debug addon (Debug > Tools): lanes per kind of sort ({ kind = n }, kinds not in it
-- get LANES) and one per frame (true or false). nil for players.
Sort.testLanes, Sort.testOnePerFrame = nil, nil

-- Swap lanes for a kind of sort (the one running if none given).
function Sort.Lanes(kind)
	kind = kind or SortKind()
	return Sort.testLanes and Sort.testLanes[kind] or LANES[kind]
end

-- At most one swap sent per frame (user, 2026-11-28): with several lanes, several swaps could go out in one
-- frame, and each costs the game several ms (four at once pulled a crowded city's frame rate down). This keeps the
-- lanes, so several still wait for the game at once, but sends them a frame apart.
function Sort.OnePerFrame()
	if Sort.testOnePerFrame ~= nil then
		return Sort.testOnePerFrame
	end
	return ONE_PER_FRAME
end

-- The trace (and the sort's record) get the kind, lanes and one-per-frame whenever they change: at the start, when
-- the bags open mid-sort, or when Debug > Tools changes them mid-sort.
local function NoteLanes()
	local kind = SortKind()
	local lanes, perFrame = Sort.Lanes(kind), Sort.OnePerFrame()
	local note = ("%s %d %s"):format(kind, lanes, perFrame and "one" or "any")
	if note ~= lanesNoted then
		lanesNoted = note
		lanesPath[#lanesPath + 1] = ("%s %d%s"):format(kind, lanes, perFrame and " one per frame" or "")
		Trace("lanes", kind, lanes, "per-frame", perFrame and "one" or "any")
	end
end

-- Drop the swaps that have landed: both slots hold what they should and neither is locked.
local function Land(slots)
	if not flying then
		return
	end
	local now = {}
	for _, sl in ipairs(slots) do
		now[sl.bag * 1000 + sl.slot] = sl
	end
	local still, ages, t = {}, {}, GetTime()
	for _, f in ipairs(flying) do
		local landed = true
		for key, e in pairs(f.slots) do
			local item = now[key] and now[key].item
			if (item and item.sig or EMPTY) ~= e.sig or (item and item.count or 0) ~= e.count or (item and item.isLocked) then
				landed = false
			end
		end
		if not landed then
			still[#still + 1] = f
		else
			ages[#ages + 1] = ("%.0f"):format((t - f.at) * 1000)
		end
	end
	if #ages > 0 then
		Trace("landed", #ages, "still waiting", #still, "ms", table.concat(ages, " "))
	end
	flying = #still > 0 and still or nil
end

-- Wait for our swaps to land: true while `need` or more are still waiting for the game. A swap not answered within
-- LAND_WAIT is given up on (its slots, still locked, are planned around); each swap has its own clock, so with
-- several lanes one lost swap doesn't hold up the others. Landings are looked for whenever any swap is waiting, so
-- the answer times in the trace are true to within LAND_CHECK.
local function WaitingToLand(need)
	if not flying then
		return false
	end
	local now = GetTime()
	if now - (lastLandCheck or 0) >= LAND_CHECK then
		lastLandCheck = now
		Land((ns.Bags.Read()))
	end
	if flying then
		local still, gaveUp = {}, {}
		for _, f in ipairs(flying) do
			if now - f.at < LAND_WAIT then
				still[#still + 1] = f
			else
				gaveUp[#gaveUp + 1] = f
			end
		end
		if #gaveUp > 0 then
			Trace("not landed after", LAND_WAIT, "s:", #gaveUp, "swaps; carrying on around them")
			-- For each, whether its slots are still locked (stuck: the red that stays), free and holding what they
			-- held before (ignored: the game never carried it out), or free but holding something else (unmatched:
			-- the swap went through; our expectation was off).
			for _, f in ipairs(gaveUp) do
				local parts, stuck, unchanged = {}, false, true
				for key, e in pairs(f.slots) do
					local bag, slot = math.floor(key / 1000), key % 1000
					local item = ns.Bags.ReadSlot(bag, slot)
					stuck = stuck or (item and item.isLocked) or false
					local was = f.before[key]
					if (item and item.sig or EMPTY) ~= was.sig or (item and item.count or 0) ~= was.count then
						unchanged = false
					end
					parts[#parts + 1] = ("%d/%d %s, holds %s x%d, expected x%d%s"):format(bag, slot,
						item and item.isLocked and "locked" or "free", item and (item.link or item.itemID) or "nothing",
						item and item.count or 0, e.count, (item and item.sig or EMPTY) == e.sig and "" or " of another item")
				end
				local verdict = stuck and "stuck" or (unchanged and "ignored" or "unmatched")
				Trace("gave up on swap:", verdict, table.concat(parts, "; "))
				-- Ignored (user, 2026-11-29; seen at the end of a battleground): sending it again would only be
				-- ignored again, so its two slots are left where they are, without a word, until the next sort.
				if verdict == "ignored" then
					for key in pairs(f.slots) do
						ignored[key] = true
					end
					Trace("leaving the ignored swap's slots for the next sort")
				end
			end
		end
		flying = #still > 0 and still or nil
	end
	return flying ~= nil and #flying >= need
end

-- Is this slot locked right now (a swap of ours landing, an item in use, anything the game holds)?
local function IsLocked(s)
	local item = ns.Bags.ReadSlot(s.bag, s.slot)
	return item and item.isLocked or false
end

-- One swap, timed. The time includes every event handler the game runs inside the pick-up and
-- drop calls (Blizzard's UI and other addons), since those run before the call returns.
local function Execute(move)
	Trace("move", move.kind, SlotText(move.src), "->", SlotText(move.dst))
	local t = debugprofilestop()
	ExecuteSwap(move)
	local spent = debugprofilestop() - t
	sendMs = sendMs + spent
	if spent > maxSwapMs then
		maxSwapMs = spent
	end
	movesDone = movesDone + 1
end

-- Progress for the sweep: swaps done out of swaps known (done + left in this round + planned rounds).
-- Work, not a time estimate: estimates made the sweep finish early (then start a second one) or
-- crawl long after the sort was done.
local function ReportProgress(leftInRound)
	local planned = scrambleSwaps and #scrambleSwaps - scrambleNext + 1 or 0
	ns.OnSortProgress(movesDone, movesDone + leftInRound + planned)
end

function ExecuteSwap(move)
	local src, dst = move.src, move.dst
	if move.kind == "merge" and move.amount < src.item.count then
		C_Container.SplitContainerItem(src.bag, src.slot, move.amount)
	else
		C_Container.PickupContainerItem(src.bag, src.slot)
	end
	C_Container.PickupContainerItem(dst.bag, dst.slot)
end

Sort.lastCpuMs, Sort.lastMoves, Sort.lastRounds = 0, 0, 0
Sort.lastSendMs, Sort.lastMaxSwapMs = 0, 0

local StepWork

local function Step()
	local t = debugprofilestop()
	StepWork()
	cpuMs = cpuMs + (debugprofilestop() - t)
end

function StepWork()
	if sending then
		return -- a round is still streaming out
	end
	HurryIfBagsOpen()
	if InCombatLockdown() then
		CombatStop()
		return
	end
	-- An auto-sort running when a battleground ends: stop quietly; auto-sort finishes once you've left
	-- (AutoSort.BattlegroundOver). Other sorts carry on; any swaps the game ignores are left for later.
	if quiet and ns.AutoSort.BattlegroundOver() then
		Trace("battleground over: auto-sort stops until you leave it")
		Stop("stopped: battleground over")
		ns.AutoSort.Resume()
		return
	end

	if waitingForUpdate then
		if GetTime() - waitStarted < UPDATE_TIMEOUT then
			return
		end
		Trace("no bag update after", UPDATE_TIMEOUT, "s")
		waitingForUpdate = false -- no confirmation; carry on and let the re-read sort it out
	end

	if GetCursorInfo() then
		if not cursorSince then
			Trace("cursor holds", GetCursorInfo())
		end
		cursorSince = cursorSince or GetTime()
		if GetTime() - cursorSince > CURSOR_TIMEOUT then
			cursorSince = nil
			Stop("stopped: something is on the cursor.")
		end
		return
	end
	cursorSince = nil

	-- Our last round has to land before anything new is planned (up to LAND_WAIT).
	if WaitingToLand(1) then
		return
	end
	-- Locked slots, whatever the reason, are left out of this plan: their items stay where they are for now and
	-- everything else sorts around them. No waiting and no message (user, 2026-11-27); once a slot unlocks it's
	-- planned again. (Bag Master does the same.) The slots of a swap the game ignored are left out the same way,
	-- for the rest of this sort.
	local all, lockedList = ns.Bags.Read()
	local slots = all
	if lockedList or next(ignored) then
		local skip = {}
		for key in pairs(ignored) do
			skip[key] = true
		end
		for _, s in ipairs(lockedList or {}) do
			local key = s.bag * 1000 + s.slot
			skip[key] = true
			if not skipTraced[key] then
				skipTraced[key] = true
				Trace("skipping locked", SlotText(s))
			end
		end
		slots = {}
		for _, s in ipairs(all) do
			if not skip[s.bag * 1000 + s.slot] then
				slots[#slots + 1] = s
			end
		end
	end

	local batch
	if mode == "scramble" then
		batch = ScrambleRound(all) -- by position, so from the whole list; it drops swaps on locked slots itself
		if #batch == 0 then
			Stop(("scrambled: %d moves. The bag still shows them in order."):format(moves), true)
			return
		end
	else
		batch = MergeMoves(slots)
		if #batch == 0 then
			Stop(moves == 0 and ("no stacks to merge, our code %.1f ms"):format(cpuMs)
				or ("merged: %d moves in %d rounds, %.1f s, our code %.1f ms"):format(
					moves, rounds, GetTime() - startedAt, cpuMs), true)
			return
		end
	end

	local keys = {}
	for i, move in ipairs(batch) do
		keys[i] = ("%s %d/%d>%d/%d"):format(move.kind, move.src.bag, move.src.slot, move.dst.bag, move.dst.slot)
	end
	local key = table.concat(keys, ", ")
	repeats = key == lastKey and repeats + 1 or 1
	lastKey = key
	if repeats > MAX_REPEATS then
		Stop("stopped: stuck repeating " .. keys[1] .. ". Bags left as they are.")
		return
	end
	moves = moves + #batch
	rounds = rounds + 1
	Trace("round", rounds, batch[1].kind, #batch, "moves")
	movesByKind[batch[1].kind] = (movesByKind[batch[1].kind] or 0) + #batch
	if moves > MAX_MOVES then
		Stop("stopped: too many moves.")
		return
	end

	ReportProgress(#batch)
	-- Every round streams out through the sender: auto-sorts paced for smoothness, a hurried one or a scramble as
	-- fast as the in-flight limit allows.
	sending = { batch = batch, keys = keys, i = 1 }
	Sort.sender:Show()
end

-- Streaming. Each swap makes the game fire events right away, and Blizzard's UI and other addons
-- run their handlers inside that same frame: measured in game at about 5ms per swap, nearly all of
-- it outside Sediment. One swap can't be made cheaper, so auto-sort controls how often a swap lands
-- on a frame instead. The budget is an average: every frame adds BudgetMs of allowance, every swap
-- spends what it actually cost (handlers included), and a swap only goes out while the allowance
-- isn't overdrawn. With ~8ms swaps and the 0.3ms default that's one swap every ~27 frames. We don't wait
-- for the server between frames, so the round is still one round to the server.
local DEFAULT_BUDGET_MS = 0.3 -- picked in game 2026-11-24: Drift clean-ups ~1s (was 2s+ at 0.1), worst second about -6%
local MAX_SAVED_MS = 5 -- allowance can't pile up beyond this, so a quiet spell can't buy a burst

-- Fixed since 2026-12-11 (user: Timing goes; merges are a few moves). Sort.testBudgetMs: dev/sim.lua's only.
Sort.testBudgetMs = nil
function Sort.BudgetMs()
	return Sort.testBudgetMs or DEFAULT_BUDGET_MS
end

local allowance = 0

Sort.sender = CreateFrame("Frame")
Sort.sender:Hide()
-- The allowance is set once when a sort starts (Sort.Start), not per round: resetting it every
-- round let each round's first swap go straight out, so a two-round sort's two hitches landed a
-- quarter-second apart, which reads as one obvious stutter (seen in game after a quest reward).
Sort.sender:SetScript("OnUpdate", function(self)
	if not sending then
		self:Hide()
		return
	end
	Sort.lastFrames = (Sort.lastFrames or 0) + 1
	HurryIfBagsOpen() -- bags opened mid-stream: the rest goes out unpaced
	NoteLanes()
	-- Paced only for an auto-sort that isn't hurrying; a hurried one or a scramble sends the rest at once.
	local paced = quiet and not hurry
	local budget = paced and Sort.BudgetMs() or math.huge
	allowance = math.min(allowance + budget, MAX_SAVED_MS)
	if paced and allowance < budget then
		return -- still paying off the last swap
	end
	local start = debugprofilestop()
	local batch = sending.batch
	local lanes, onePerFrame, sent = Sort.Lanes(), Sort.OnePerFrame(), 0
	repeat
		if InCombatLockdown() then
			cpuMs = cpuMs + (debugprofilestop() - start)
			CombatStop()
			return
		end
		-- No more of our swaps waiting for the game at once than this kind of sort has lanes.
		if WaitingToLand(lanes) then
			break
		end
		local i = sending.i
		local move = batch[i]
		-- A slot that got locked since the plan (an item put to use, say): drop the rest of this round and
		-- plan again around it.
		if IsLocked(move.src) or IsLocked(move.dst) then
			Trace("locked since planning; planning again", SlotText(IsLocked(move.src) and move.src or move.dst))
			sending = nil
			self:Hide()
			cpuMs = cpuMs + (debugprofilestop() - start)
			return
		end
		local before = debugprofilestop()
		Execute(move)
		sent = sent + 1
		allowance = allowance - (debugprofilestop() - before)
		if GetCursorInfo() then
			if not HandleFailedMove(move, sending.keys[i]) then
				cpuMs = cpuMs + (debugprofilestop() - start)
				return
			end
		else
			Fly(move)
		end
		sending.i = i + 1
		ReportProgress(#batch - i)
	until sending.i > #batch or (paced and allowance < budget) or (onePerFrame and sent >= 1)
	if sent > 1 then
		Trace("sent", sent, "in one frame")
	end
	cpuMs = cpuMs + (debugprofilestop() - start)
	if sending.i > #batch then
		sending = nil
		self:Hide()
		waitingForUpdate = true
		waitStarted = GetTime()
	end
end)

function Sort.OnBagUpdateDelayed()
	if ticker then
		Trace("bag update")
	end
	waitingForUpdate = false
end

function Sort.IsRunning()
	return ticker ~= nil
end

-- isQuiet: the stack consolidator, from auto-sort (paced): merge partial stacks and stop (user, 2026-12-11).
-- Otherwise the debug addon's scramble (Sort.Scramble), at full speed.
function Sort.Start(isQuiet)
	if ticker then
		return
	end
	if InCombatLockdown() then
		Trace("not started: in combat")
		return
	end
	quiet = isQuiet or false
	mode = "merge"
	movesDone = 0
	allowance = Sort.BudgetMs() -- the sort's first swap can go straight away
	movesByKind = {}
	cpuMs, sendMs, maxSwapMs = 0, 0, 0
	Sort.lastFrames = 0
	ns.Sound.MuteItemSounds()
	moves, rounds, startedAt, lastKey, repeats = 0, 0, GetTime(), nil, 0
	waitingForUpdate, cursorSince, hurry, flying, skipTraced, ignored = false, nil, false, nil, {}, {}
	lanesNoted, lanesPath = nil, {}
	Trace("start", quiet and "auto" or "scramble", mode)
	NoteLanes()
	ticker = C_Timer.NewTicker(TICK, Step)
	Notify("start")
end

-- Test bench (the debug addon): swap items about in the normal bags at full speed, to check the bag view doesn't
-- change with the real bags (user, 2026-12-11). swaps: a list of { a, b }, positions among the normal-bag slots in
-- on-screen order, made in that order (ScrambleRound). In the engine because it runs like any other run.
-- Returns false if a run is already going (nothing started).
function Sort.Scramble(swaps)
	if ticker then
		return false
	end
	Sort.Start(false)
	if ticker then
		mode, scrambleSwaps, scrambleNext = "scramble", swaps, 1
	end
	return true
end

function Sort.Cancel()
	if ticker then
		Stop(("cancelled after %d moves."):format(moves))
	end
end
