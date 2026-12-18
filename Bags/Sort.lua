-- Sort: the engine that moves items. It runs a plan (Sort.Run): every round it reads the bags and asks the plan for
-- the moves to make, and an empty round means the plan is done. The addon's own plan merges partial stacks in the
-- normal bags (Merge.lua, started by auto-sort: AutoSort.lua); an outside tool can bring its own. The
-- engine knows nothing of either: what a run waits for or stops at comes with its spec. Nothing is
-- sorted by moving items any more (user, 2026-12-11): the bags are shown in order instead (BagView.lua).
--
-- It works in rounds. Each round sends every move that can go out at once (no slot used twice) and waits for the game
-- to confirm them. Every round re-reads the bags, so looting or the user moving something mid-run just makes a fresh
-- plan.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Bags/Sort.lua"] = true -- see ns.FILES (Core.lua)
local Sort = {}
ns.Sort = Sort

local TICK = 0.05         -- seconds between checks
local UPDATE_TIMEOUT = 2  -- seconds to wait for the game to confirm a move
local CURSOR_TIMEOUT = 3  -- seconds to wait for the user to drop something from the cursor
local MAX_MOVES = 1000
local MAX_REPEATS = 3     -- same round this many times in a row = stuck
-- Moves waiting for the game at once, sent one a frame (user, 2026-11-28: "6x1 seems solid"): each move costs the game
-- several ms in its own handlers, and several in one frame pulled a crowded city's frame rate down.
local IN_FLIGHT = 6
local LAND_WAIT = 2       -- seconds to wait for a move to land before carrying on around whatever is still locked
local LAND_CHECK = 0.05   -- seconds between looks at the bags while waiting for moves to land
-- Pacing a paced run (below, "Sending"): every frame adds BUDGET_MS of allowance, every move spends what it cost.
local BUDGET_MS = 0.3     -- picked in game 2026-11-24: clean-ups ~1s (was 2s+ at 0.1), worst second about -6%
local MAX_SAVED_MS = 5    -- allowance can't pile up beyond this, so a quiet spell can't buy a burst

local run      -- the plan running (Sort.Run's spec), nil when none is
local sender   -- the frame whose updates send a round's moves (below, "Sending")
local ticker
local moves, rounds, startedAt, lastKey, repeats
local waitingForUpdate, waitStarted, cursorSince
local flying, lastLandCheck -- our moves sent and not yet landed (see Fly)
local skipTraced -- locked slots this run has already noted in the trace
local ignored    -- slots of moves the game ignored this run: left where they are until the next run (WaitingToLand)
local sending    -- { batch, keys, i }: a round being sent out over several frames
local hurry      -- a paced run going at full speed because the bags opened
local allowance = 0

-- The trace (Core/Trace.lua): what the engine does, step by step.
local Trace = ns.Trace

local function SlotText(s)
	return ("%d/%d %s"):format(s.bag, s.slot, s.item and (s.item.link or s.item.itemID) or "empty")
end

-- Watchers (a hook for outside tools): fn(event, info) when a run starts ("start") and when it stops ("finish", with
-- what it did: kind, startedAt, seconds, moves, rounds, finished, message). None for players.
local watchers = {}
function Sort.Watch(fn)
	watchers[#watchers + 1] = fn
end
local function Notify(event, info)
	for _, fn in ipairs(watchers) do
		ns.Safe(fn, event, info)
	end
end

local EMPTY = ""

-- Stopping --------------------------------------------------------------------------------------------------------

-- success = the plan finished. msg says how it ended: for the trace and the watchers, never chat (user, 2026-12-01).
local function Stop(msg, success)
	Trace("stop", success and "ok" or "not ok", msg)
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	waitingForUpdate, sending, flying, hurry = false, nil, nil, false
	sender:Hide()
	if GetCursorInfo() then
		ClearCursor()
	end
	ns.Sound.UnmuteItemSounds()
	local info = { kind = run and run.kind, startedAt = startedAt, seconds = GetTime() - (startedAt or 0),
		moves = moves or 0, rounds = rounds or 0, finished = success or false, message = msg }
	run = nil
	Notify("finish", info)
end

-- Cut short by combat or a battleground's end, without a word (user, 2026-11-29 and 12-01): the run's
-- `interrupted`, if it has one, is told (auto-sort's merge starts again once it can).
local function Interrupted(why)
	local interrupted = run.interrupted
	Trace(why .. ": the run stops")
	Stop("stopped: " .. why)
	if interrupted then
		interrupted()
	end
end

-- A paced run whose spec says to hurry (the merge: the bags opened) finishes at full speed: everything left goes out
-- at once, in the same order, so the bags settle within a round or two of opening (user, 2026-11-26).
local function HurryIfAsked()
	if run.paced and not hurry and run.hurryIf and run.hurryIf() then
		hurry = true
		Trace("hurried: the rest at full speed")
	end
end

-- Moves in flight -------------------------------------------------------------------------------------------------
-- (user, 2026-11-27) Once a move is sent, neither of its slots is touched again until the game shows it landed, and
-- no more than IN_FLIGHT wait for the game at once. Each records when it was sent and what its two slots should hold
-- once it lands (bag*1000+slot -> { sig, count }).

local function Fly(move)
	local src, dst = move.src, move.dst
	local si, di = src.item, dst.item
	local f = {}
	-- What the two slots held when it was sent, to tell a move the game ignored (see WaitingToLand).
	local before = {
		[src.bag * 1000 + src.slot] = { sig = si.sig, count = si.count },
		[dst.bag * 1000 + dst.slot] = { sig = di and di.sig or EMPTY, count = di and di.count or 0 },
	}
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
	flying[#flying + 1] = { at = GetTime(), slots = f, before = before, move = move }
end

-- Drop the moves that have landed: both slots hold what they should and neither is locked.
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

-- Wait for our moves to land: true while `need` or more are still waiting for the game. A move not answered within
-- LAND_WAIT is given up on (its slots, still locked, are planned around); each has its own clock, so one lost move
-- doesn't hold up the others. Landings are looked for whenever any move is waiting.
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
			Trace("not landed after", LAND_WAIT, "s:", #gaveUp, "moves; carrying on around them")
			-- For each, whether its slots are still locked (stuck), free and holding what they held before (ignored: the
			-- game never carried it out), or free but holding something else (unmatched: it went through after all).
			for _, f in ipairs(gaveUp) do
				local stuck, unchanged = false, true
				for key in pairs(f.slots) do
					local item = ns.Bags.ReadSlot(math.floor(key / 1000), key % 1000)
					local was = f.before[key]
					stuck = stuck or (item and item.isLocked) or false
					if (item and item.sig or EMPTY) ~= was.sig or (item and item.count or 0) ~= was.count then
						unchanged = false
					end
				end
				local verdict = stuck and "stuck" or (unchanged and "ignored" or "unmatched")
				Trace("gave up on swap:", verdict, SlotText(f.move.src), "->", SlotText(f.move.dst))
				-- Ignored (user, 2026-11-29; seen at the end of a battleground): sending it again would only be
				-- ignored again, so its two slots are left where they are, without a word, until the next run.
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

-- Is this slot locked right now (a move of ours landing, an item in use, anything the game holds)?
local function IsLocked(s)
	local item = ns.Bags.ReadSlot(s.bag, s.slot)
	return item and item.isLocked or false
end

-- One move: a merge picks up the amount it moves (all of the stack, or part), a swap the whole stack; then the drop.
local function Execute(move)
	Trace("move", move.kind, SlotText(move.src), "->", SlotText(move.dst))
	local src, dst = move.src, move.dst
	if move.kind == "merge" and move.amount < src.item.count then
		C_Container.SplitContainerItem(src.bag, src.slot, move.amount)
	else
		C_Container.PickupContainerItem(src.bag, src.slot)
	end
	C_Container.PickupContainerItem(dst.bag, dst.slot)
end

-- Rounds ----------------------------------------------------------------------------------------------------------

local function Step()
	if sending then
		return -- a round is still going out
	end
	HurryIfAsked()
	if InCombatLockdown() then
		Interrupted("combat") -- the game blocks moving items in combat
		return
	end
	-- Its spec's own reason to stop (the merge: a battleground's end, where the game ignores moves on the scoreboard).
	local why = run.stopIf and run.stopIf()
	if why then
		Interrupted(why)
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
	-- Locked slots, whatever the reason, are left out of the plan: their items stay where they are for now and
	-- everything else is planned around them, without waiting or a word (user, 2026-11-27); once a slot unlocks it's
	-- planned again. The slots of a move the game ignored are left out the same way, for the rest of this run.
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

	local batch = run.plan(slots, all)
	if #batch == 0 then
		Stop(run.finished(moves, rounds, GetTime() - startedAt), true)
		return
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
	if moves > MAX_MOVES then
		Stop("stopped: too many moves.")
		return
	end

	sending = { batch = batch, keys = keys, i = 1 }
	sender:Show()
end

-- Sending ---------------------------------------------------------------------------------------------------------
-- One move a frame. Each makes the game fire events right away, and Blizzard's UI and other addons run their handlers
-- inside that same frame: measured in game at about 5 ms a move, nearly all of it not ours. A paced run spaces its
-- moves out: the budget is an average, every frame adds BUDGET_MS of allowance and every move spends what it actually
-- cost (handlers included), and a move only goes out while the allowance isn't overdrawn. With ~8 ms moves that's one
-- every ~27 frames. The allowance is set once when a run starts, not per round: resetting it every round let each
-- round's first move go straight out, two hitches a quarter-second apart, which read as one stutter.
sender = CreateFrame("Frame")
sender:Hide()
sender:SetScript("OnUpdate", function(self)
	if not sending then
		self:Hide()
		return
	end
	HurryIfAsked() -- bags opened mid-round: the rest goes out unpaced
	local paced = run.paced and not hurry
	if paced then
		allowance = math.min(allowance + BUDGET_MS, MAX_SAVED_MS)
		if allowance < BUDGET_MS then
			return -- still paying off the last move
		end
	end
	if InCombatLockdown() then
		Interrupted("combat")
		return
	end
	if WaitingToLand(IN_FLIGHT) then
		return
	end
	local move = sending.batch[sending.i]
	-- A slot that got locked since the plan (an item put to use, say): drop the rest of this round and plan again.
	if IsLocked(move.src) or IsLocked(move.dst) then
		Trace("locked since planning; planning again", SlotText(IsLocked(move.src) and move.src or move.dst))
		sending = nil
		self:Hide()
		return
	end
	local before = debugprofilestop()
	Execute(move)
	allowance = allowance - (debugprofilestop() - before)
	-- The item still on the cursor: the game refused the move. The run stops (Stop clears the cursor).
	if GetCursorInfo() then
		Stop("stopped: a move didn't go through: " .. sending.keys[sending.i])
		return
	end
	Fly(move)
	sending.i = sending.i + 1
	if sending.i > #sending.batch then
		sending = nil
		self:Hide()
		waitingForUpdate = true
		waitStarted = GetTime()
	end
end)

-- Running ---------------------------------------------------------------------------------------------------------

function Sort.OnBagUpdateDelayed()
	if ticker then
		Trace("bag update")
	end
	waitingForUpdate = false
end

function Sort.IsRunning()
	return run ~= nil
end

function Sort.OnCombatStart()
	if run then
		Interrupted("combat")
	end
end

-- Run a plan. spec:
--   kind         its name, for the trace and the watchers ("merge")
--   plan         fn(slots, all): this round's moves, { kind = "merge", src, dst, amount } or { kind = "swap", src, dst }
--                (slots from ns.Bags.Read; src holds an item; no slot twice); {} when done. `slots` leaves out locked
--                slots and those of moves the game ignored, `all` is every slot in order.
--   finished     fn(moves, rounds, seconds): the message it finished with
--   paced        spaced out (auto-sort's merge); else full speed from the start
--   hurryIf      optional fn(): true to send the rest at full speed (the merge: the bags opened)
--   stopIf       optional fn(): a reason to stop now, or nil (the merge: a battleground has ended)
--   interrupted  optional fn(): called after combat, or stopIf, stopped it
-- Returns true if it started: not while another runs, nor in combat.
function Sort.Run(spec)
	if run then
		return false
	end
	if InCombatLockdown() then
		Trace("not started: in combat")
		return false
	end
	run = spec
	allowance = BUDGET_MS -- the run's first move can go straight away
	ns.Sound.MuteItemSounds()
	moves, rounds, startedAt, lastKey, repeats = 0, 0, GetTime(), nil, 0
	waitingForUpdate, cursorSince, hurry, flying, skipTraced, ignored = false, nil, false, nil, {}, {}
	Trace("start", spec.kind, spec.paced and "paced" or "full speed")
	ticker = C_Timer.NewTicker(TICK, Step)
	Notify("start")
	return true
end
