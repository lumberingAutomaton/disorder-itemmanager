-- AutoSort: keep the bags tidy by themselves. The only sort there is (the redesign, step 2: no sort button, no
-- Ordering edit sorts). On the managed-slots branch it's the stack consolidator (user, 2026-12-11): it merges
-- partial stacks and moves nothing else, since the bags are shown in order instead (BagView.lua). The full sort
-- (AutoSort.fullSort, below) is the debug addon's, to clean up after a scramble.
--
-- Rules:
-- - Any bag change (loot, crafting, using something up, selling) makes a sort pending.
-- - Bags open: a pending sort waits for them to close. (A sort already running when they open finishes at
--   full speed: Sort.lua.)
-- - Also waits out: combat, an item on the cursor, vendor/bank/mail/trade/auction/guild bank
--   windows, a battleground that has ended, a sort already running, and bag changes in the last few seconds (the Timing section's wait;
--   so a burst of looting gives one sort, and new quest items are known as quest items by then).
-- - A quest log change also makes a sort pending: the quest flag on an item can show up later
--   than the item itself.
-- - Nothing ordered yet (no entries in the Ordering): no full sort (user, 2026-12-02: no rules, no sorting). Merging
--   doesn't need an order, so the consolidator runs anyway.
-- - The Disorder window open: nothing new starts; a sort already running carries on, out of sight (the window
--   closes the bags). Closing the window makes a sort pending: at once if the bags are closed and nothing changed
--   in them while the window was open, else the normal wait (user, 2026-12-02).
-- - Always on on main (user, 2026-11-26: auto-sort is the point of the addon; the on/off switch went in 0.20).
-- So whenever the bags are closed, they're in your order (the partial order: see Sort.lua's Compare).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["AutoSort.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local AutoSort = { fullSort = false }
ns.AutoSort = AutoSort

local CHECK_EVERY = 0.25 -- seconds between checks while a sort is pending
-- Seconds of no bag changes before sorting: long enough for a burst of looting to finish and for
-- the game to mark new quest items as quest items. Fixed since 2026-12-11 (user: Timing goes).
local DELAY = 1.1 -- tuned in game 2026-11-24: new quest items register within it; checks run every 0.25s

function AutoSort.Delay()
	return DELAY
end

-- Options > Merge partial stacks (user, 2026-12-11): on unless switched off (DisorderItemManagerDB.mergeStacks false).
function AutoSort.MergeOn()
	return DisorderItemManagerDB.mergeStacks ~= false
end

-- Anything for auto-sort to do: the full sort (debug only), or merging switched on.
local function HasWork()
	return AutoSort.fullSort or AutoSort.MergeOn()
end

local ready = false      -- false until shortly after login, while the bags are still loading in
local pending = false
local lastBagUpdate = 0
local windowOpenedAt = 0 -- when the Disorder window last opened
local noWait = false     -- the window closed with the bags closed and unchanged: skip the quiet wait

local ticker

-- Windows where items get clicked a lot (selling, mailing, trading) or come and go from the bank.
local BUSY_FRAMES = {
	"MerchantFrame", "BankFrame", "MailFrame", "SendMailFrame", "TradeFrame",
	"AuctionHouseFrame", "AuctionFrame", "GuildBankFrame",
}

local function BagsOpen()
	if IsAnyBagOpen and IsAnyBagOpen() then
		return true
	end
	return ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsVisible() or false
end
AutoSort.BagsOpen = BagsOpen

-- A battleground that has ended, until you leave it: the game ignores item moves on the scoreboard (user,
-- 2026-11-29: the Marks of Honor handed out at the end of a match wouldn't move, nor anything swapped with them).
local function BattlegroundOver()
	return GetBattlefieldWinner ~= nil and GetBattlefieldWinner() ~= nil
end
AutoSort.BattlegroundOver = BattlegroundOver

-- The debug addon's sort trace (ns.SortTrace). Nothing without it.
local function Trace(...)
	if ns.SortTrace then
		ns.SortTrace(...)
	end
end
local bgTraced = false -- the wait for the end of a battleground is in the trace once per wait

-- IsVisible, not IsShown: IsShown only checks the frame's own flag, so a tab inside a closed window
-- (SendMailFrame inside MailFrame) can count as shown while nothing is on screen.
local function BusyWindowOpen()
	for _, name in ipairs(BUSY_FRAMES) do
		local f = _G[name]
		if f and f:IsVisible() then
			return name
		end
	end
	return false
end

local function StopTicker()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
end

-- Everything auto-sort is waiting for right now, as reasons in words (empty: nothing). The debug addon's Auto-sort
-- status button shows them too. blocked.battleground is set when one of them is the end of a battleground.
-- AutoSort.fullSort: off on the managed-slots branch (2026-12-11, user: the bags are shown in order, BagView.lua), so
-- auto-sort only merges stacks. The debug addon's Full sort switch turns it on, the old sorting, for testing.
function AutoSort.Blockers()
	local blocked = {}
	local function Add(reason)
		blocked[#blocked + 1] = reason
	end
	if not ready then Add("login grace period") end
	if not HasWork() then Add("merging partial stacks is off") end
	if AutoSort.fullSort and not ns.Rules.HasEntries() then Add("nothing ordered yet") end
	if ns.Sort.IsRunning() then Add("a sort is running") end
	if ns.Settings.IsOpen() then Add("the Disorder window is open") end
	if InCombatLockdown() then Add("in combat") end
	if GetCursorInfo() then Add("cursor is holding something") end
	if BagsOpen() then
		Add("bags are open")
		noWait = false -- opened again since the window closed: the normal wait once they close
	end
	local busy = BusyWindowOpen()
	if busy then Add(busy .. " is open") end
	if BattlegroundOver() then
		Add("the battleground is over")
		blocked.battleground = true
	end
	if not noWait and GetTime() - lastBagUpdate < AutoSort.Delay() then
		Add(("bags changed under %ss ago"):format(AutoSort.Delay()))
	end
	return blocked
end

function AutoSort.IsPending()
	return pending
end

local function Check()
	if not pending then
		StopTicker()
		return
	end
	local blocked = AutoSort.Blockers()
	if blocked.battleground and not bgTraced then
		Trace("auto-sort waiting: the battleground is over, until you leave it")
	end
	bgTraced = blocked.battleground or false
	if #blocked > 0 then
		return
	end
	pending, noWait = false, false
	StopTicker()
	ns.Sort.Start(true, not AutoSort.fullSort)
end

-- At login the bags fill in over a moment, firing lots of bag updates. Ignore those.
function AutoSort.OnEnteringWorld()
	ready = false
	C_Timer.After(2, function()
		ready = true
	end)
end

local function Pend()
	if not HasWork() then
		return -- nothing to do: no ticker waiting on a sort that never comes
	end
	pending = true
	if not ticker then
		ticker = C_Timer.NewTicker(CHECK_EVERY, Check)
	end
end

local function MakePending()
	if not ready or ns.Sort.IsRunning() then
		return -- a running sort's own moves don't count
	end
	Pend()
end

-- The Disorder window (Settings.lua). While it's open nothing new starts (Blockers).
function AutoSort.WindowOpened()
	windowOpenedAt = GetTime()
end

-- The window closed: sort to the rules as they are now, even if a sort is still running (it planned with the old
-- ones; this one waits for it). At once if the bags are closed and nothing in them changed while the window was open.
function AutoSort.WindowClosed()
	if not ready then
		return
	end
	noWait = not BagsOpen() and lastBagUpdate < windowOpenedAt
	Pend()
end

-- A quiet sort stopped by combat: run again once combat is over (Check waits for that).
function AutoSort.Resume()
	MakePending()
end

function AutoSort.OnBagUpdateDelayed()
	lastBagUpdate = GetTime()
	noWait = false -- the bags changed: the normal wait
	MakePending()
end

-- Quest log changes can turn a bag item into a quest item (or back) without any bag update.
-- Sorting when nothing needs to move makes no moves, so this is cheap.
function AutoSort.OnQuestLogChanged()
	MakePending()
end

