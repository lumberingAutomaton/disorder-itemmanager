-- Checks AutoSort.lua's rules against mocks (no game needed): by default it only merges stacks, with or without an
-- order; with Full sort on, nothing sorts with nothing ordered yet; nothing new
-- starts while the Disorder window is open; closing the window sorts at once if the bags are closed and nothing in
-- them changed while it was open, else after the normal wait (user, 2026-12-02).
-- Run: lua dev/autosort_check.lua (from the addon folder).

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

local entries, windowOpen, running, started, lastMergeOnly = true, false, false, 0, nil
local ns = {
	Rules = { HasEntries = function() return entries end },
	Settings = { IsOpen = function() return windowOpen end },
	Sort = { IsRunning = function() return running end, Start = function(quiet, mergeOnly)
		assert(quiet, "auto-sort started a sort that isn't quiet")
		started = started + 1
		lastMergeOnly = mergeOnly
	end },
}
DisorderItemManagerDB = {}
assert(loadfile("AutoSort.lua"))("Disorder_ItemManager", ns)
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

-- By default on the managed-slots branch (the bags are shown in order, BagView.lua) auto-sort only merges stacks:
-- after the quiet wait, merge-only, even with nothing ordered. The rest of this check is the full sort (the debug
-- addon's Full sort switch).
assert(not A.fullSort, "the full sort is on by default")
entries = false
A.OnBagUpdateDelayed()
Pass(DELAY - 0.5)
assert(started == 0, "the consolidator didn't wait for the bags to be quiet")
Pass(1)
assert(started == 1 and lastMergeOnly == true, "the consolidator didn't run merge-only with nothing ordered")
assert(not table.concat(A.Blockers(), ", "):find("nothing ordered yet", 1, true), "merging waits for an order")
entries = true
print("by default: merges stacks only, with or without an order")

-- Options > Merge partial stacks off: nothing at all, no check left running, and it says why.
DisorderItemManagerDB.mergeStacks = false
A.OnBagUpdateDelayed()
A.WindowClosed()
Pass(10)
assert(started == 1 and tick == nil, "auto-sort ran, or kept checking, with merging off")
assert(table.concat(A.Blockers(), ", "):find("merging partial stacks is off", 1, true), "no reason for merging off")
DisorderItemManagerDB.mergeStacks = nil
print("merging off: nothing runs")
started = 0
A.fullSort = true

-- An ordinary bag change sorts after the quiet wait, not before.
A.OnBagUpdateDelayed()
Pass(DELAY - 0.5)
assert(started == 0, "auto-sort didn't wait for the bags to be quiet")
Pass(1)
assert(started == 1 and not lastMergeOnly, "auto-sort didn't sort after the wait, or only merged")
print("bag change: sorts after the quiet wait")

-- Nothing ordered yet: no sorting at all, however long it waits; it says why.
entries = false
A.OnBagUpdateDelayed()
Pass(10)
assert(started == 1, "auto-sort sorted with nothing ordered")
local blocked = table.concat(A.Blockers(), ", ")
assert(blocked:find("nothing ordered yet", 1, true), "no reason given: " .. blocked)
entries = true
Pass(1)
assert(started == 2, "the pending sort didn't run once there were entries")
print("nothing ordered yet: no sorting")

-- The window open: nothing new starts, even long after a bag change.
windowOpen = true
A.WindowOpened()
A.OnBagUpdateDelayed()
Pass(10)
assert(started == 2, "a sort started while the window was open")
assert(table.concat(A.Blockers(), ", "):find("the Disorder window is open", 1, true), "no window reason")
-- Closed: the bags changed while it was open, so the normal rules apply (their wait has passed: it sorts now).
windowOpen = false
A.WindowClosed()
Pass(0.25)
assert(started == 3, "closing the window didn't sort")
print("window open: nothing starts; closing it sorts")

-- Closing the window with the bags closed and unchanged: at once, even if the last bag change was moments before
-- the window opened (the quiet wait is skipped).
A.OnBagUpdateDelayed()
now = now + 0.01
windowOpen = true
A.WindowOpened()
Pass(0.25)
windowOpen = false
A.WindowClosed()
Pass(0.25)
assert(started == 4, "closing the window with the bags closed and unchanged didn't sort at once")
print("window closed, bags closed and unchanged: sorts at once")

-- A bag change while the window is open: closing it waits the normal quiet time.
windowOpen = true
A.WindowOpened()
Pass(0.5)
A.OnBagUpdateDelayed()
windowOpen = false
A.WindowClosed()
Pass(DELAY - 0.5)
assert(started == 4, "closing the window right after a bag change skipped the quiet wait")
Pass(1)
assert(started == 5, "no sort after the quiet wait")
print("window closed after a bag change: the normal wait")

-- Closing the window with the bags open: nothing until they close (the normal rules).
windowOpen = true
A.WindowOpened()
Pass(0.5)
bagsOpen = true
windowOpen = false
A.WindowClosed()
Pass(5)
assert(started == 5, "sorted with the bags open")
bagsOpen = false
Pass(0.25)
assert(started == 6, "no sort once the bags closed")
print("window closed with the bags open: waits for them to close")

-- A sort still running when the window closes (it planned with the old rules): another follows it.
windowOpen = true
A.WindowOpened()
running = true
Pass(0.5)
windowOpen = false
A.WindowClosed()
Pass(2)
assert(started == 6, "a sort started while one was running")
running = false
Pass(0.25)
assert(started == 7, "no sort after the running one, to apply the edits")
print("window closed during a sort: another follows it")

-- Combat: the window closes (Settings.OnCombat); the sort waits for combat to end.
windowOpen = true
A.WindowOpened()
Pass(0.5)
inCombat = true
windowOpen = false
A.WindowClosed()
Pass(5)
assert(started == 7, "sorted in combat")
inCombat = false
Pass(0.25)
assert(started == 8, "no sort after combat")
print("window closed by combat: sorts after it")

print("auto-sort OK")
