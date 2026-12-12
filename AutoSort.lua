-- AutoSort: the stack consolidator (user, 2026-12-11). Partial stacks of one item in the normal bags are merged by
-- themselves; nothing else moves, since the bags are shown in order instead (BagView.lua). Named for what it was:
-- the auto-sort that put the bags in order by moving items, the whole addon until the full sort was removed
-- (2026-12-11; docs/HISTORY.md).
--
-- Rules:
-- - Any bag change (loot, crafting, using something up, selling) makes a merge pending.
-- - Bags open: a pending merge waits for them to close. (One already running when they open finishes at full speed:
--   Sort.lua.)
-- - Also waits out: combat, an item on the cursor, vendor/bank/mail/trade/auction/guild bank windows, a battleground
--   that has ended, a run already going, and bag changes in the last 1.1 s (so a burst of looting gives one merge).
-- - Options > Merge partial stacks off: nothing runs at all.
-- - Merging doesn't need an order: it runs with nothing in Sort Order too.
-- - The Disorder window open: nothing new starts; a run already going carries on, out of sight (the window closes
--   the bags). Closing the window makes a merge pending: at once if the bags are closed and nothing changed in them
--   while the window was open, else the normal wait (user, 2026-12-02).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["AutoSort.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local AutoSort = {}
ns.AutoSort = AutoSort

local CHECK_EVERY = 0.25 -- seconds between checks while a sort is pending
-- Seconds of no bag changes before merging: long enough for a burst of looting to finish. Fixed since 2026-12-11
-- (user: Timing goes).
local DELAY = 1.1 -- tuned in game 2026-11-24 for the old sort; checks run every 0.25s

function AutoSort.Delay()
	return DELAY
end

-- Options > Merge partial stacks (user, 2026-12-11): on unless switched off (DisorderItemManagerDB.mergeStacks false).
function AutoSort.MergeOn()
	return DisorderItemManagerDB.mergeStacks ~= false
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
function AutoSort.Blockers()
	local blocked = {}
	local function Add(reason)
		blocked[#blocked + 1] = reason
	end
	if not ready then Add("login grace period") end
	if not AutoSort.MergeOn() then Add("merging partial stacks is off") end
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
	ns.Sort.Start(true)
end

-- At login the bags fill in over a moment, firing lots of bag updates. Ignore those.
function AutoSort.OnEnteringWorld()
	ready = false
	C_Timer.After(2, function()
		ready = true
	end)
end

local function Pend()
	if not AutoSort.MergeOn() then
		return -- merging off: no ticker waiting on a sort that never comes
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

