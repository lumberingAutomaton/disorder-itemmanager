-- Checks AutoSort.lua's rules against mocks (no game needed): it merges stacks after the quiet wait, with or without
-- an order, and not at all with Merge partial stacks off; not while the bags are open, a sort runs, or in combat.
-- Run: lua Tests/autosort_check.lua (from the addon folder).

local now = 1000
GetTime = function() return now end
local tick, afters = nil, {}
C_Timer = {
	NewTicker = function(_, fn) tick = fn return { Cancel = function() tick = nil end } end,
	After = function(_, fn) afters[#afters + 1] = fn end,
}
local bagsOpen, inCombat, cursor = false, false, nil
IsAnyBagOpen = function() return bagsOpen end
InCombatLockdown = function() return inCombat end
GetCursorInfo = function() return cursor end
GetBattlefieldWinner = function() return nil end

local running, started = false, 0
local ns = {
	Rules = { HasEntries = function() error("auto-sort asked whether anything is ordered") end },
	Sort = { IsRunning = function() return running end },
	Merge = { Start = function()
		started = started + 1
	end },
}
DisorderItemManagerDB = {}
assert(loadfile("Core/Trace.lua"))("Disorder_ItemManager", ns)
assert(loadfile("Bags/AutoSort.lua"))("Disorder_ItemManager", ns)
local A = ns.AutoSort
local DELAY = A.Delay()

-- Let time pass in the checker's steps (0.25 s), running the pending check each step.
local function Pass(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.25
		if tick then tick() end
	end
end

-- Logged in: the 2 s grace period.
A.OnEnteringWorld()
Pass(2.5)
for _, f in ipairs(afters) do f() end
afters = {}

-- An ordinary bag change merges after the quiet wait, not before, with nothing ordered too (merging needs no order;
-- the HasEntries mock says there's none, and it isn't asked).
A.OnBagUpdateDelayed()
Pass(DELAY - 0.5)
assert(started == 0, "auto-sort didn't wait for the bags to be quiet")
Pass(1)
assert(started == 1, "auto-sort didn't merge after the wait")
print("bag change: merges after the quiet wait, nothing ordered")

-- The settings' Merge partial stacks off: nothing at all, no check left running, and it says why.
DisorderItemManagerDB.mergeStacks = false
A.OnBagUpdateDelayed()
Pass(10)
assert(started == 1 and tick == nil, "auto-sort ran, or kept checking, with merging off")
assert(table.concat(A.Blockers(), ", "):find("merging partial stacks is off", 1, true), "no reason for merging off")
DisorderItemManagerDB.mergeStacks = nil
-- Back on: the next bag change merges again.
A.OnBagUpdateDelayed()
Pass(DELAY + 0.5)
assert(started == 2, "no merge once merging was back on")
print("merging off: nothing runs; back on, it merges")

-- Switched off while a merge is pending: the pending merge is dropped and the checks stop; back on, nothing left over.
A.OnBagUpdateDelayed()
Pass(0.25)
DisorderItemManagerDB.mergeStacks = false
Pass(1)
assert(tick == nil and not A.IsPending(), "checks kept running after merging was switched off mid-wait")
DisorderItemManagerDB.mergeStacks = nil
Pass(DELAY + 1)
assert(started == 2, "a merge dropped by switching off ran anyway")
print("merging off mid-wait: the pending merge and its checks go")

-- The bags open: nothing until they close, then the normal rules (their wait has passed: it merges once closed).
bagsOpen = true
A.OnBagUpdateDelayed()
Pass(DELAY + 2)
assert(started == 2 and table.concat(A.Blockers(), ", "):find("bags are open", 1, true), "merged with the bags open")
bagsOpen = false
Pass(0.25)
assert(started == 3, "no merge once the bags closed")
print("bags open: waits for them to close")

-- A sort running: its own moves' bag changes don't count, so nothing follows it.
running = true
A.OnBagUpdateDelayed()
Pass(DELAY + 2)
assert(started == 3, "a sort started while one was running")
running = false
Pass(DELAY + 2)
assert(started == 3, "a running sort's own moves started another")
A.OnBagUpdateDelayed() -- a change of the player's: merges again
Pass(DELAY + 0.5)
assert(started == 4, "no merge for a change after the sort")
print("a sort running: its own moves don't count")

-- Combat: the merge waits for combat to end.
inCombat = true
A.OnBagUpdateDelayed()
Pass(DELAY + 2)
assert(started == 4, "merged in combat")
inCombat = false
Pass(0.25)
assert(started == 5, "no merge after combat")
print("combat: waits for it to end")

print("auto-sort OK")
