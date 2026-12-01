-- AutoSort: keep the bags sorted by themselves.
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
-- - Always on (user, 2026-11-26: auto-sort is the point of the addon; the on/off switch went in 0.20).
-- So whenever the bags are closed, they're in your order (the partial order: see Sort.lua's Compare).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["AutoSort.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local AutoSort = {}
ns.AutoSort = AutoSort

local CHECK_EVERY = 0.25 -- seconds between checks while a sort is pending
-- Seconds of no bag changes before sorting: long enough for a burst of looting to finish and for
-- the game to mark new quest items as quest items. Adjustable in the Timing section (DisorderItemManagerDB.autoSortDelay).
local DEFAULT_DELAY = 1.1 -- tuned in game 2026-11-24: new quest items register within it; checks run every 0.25s

function AutoSort.Delay()
	return DisorderItemManagerDB.autoSortDelay or DEFAULT_DELAY
end

local ready = false      -- false until shortly after login, while the bags are still loading in
local pending = false
local lastBagUpdate = 0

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
	if ns.Sort.IsRunning() then Add("a sort is running") end
	-- While Ordering is open, nothing moves until its Apply button (Sort.HoldEdits).
	if ns.Sort.EditsHeld() then Add("Ordering is open: waiting for Apply") end
	if InCombatLockdown() then Add("in combat") end
	if GetCursorInfo() then Add("cursor is holding something") end
	if BagsOpen() then Add("bags are open") end
	local busy = BusyWindowOpen()
	if busy then Add(busy .. " is open") end
	if BattlegroundOver() then
		Add("the battleground is over")
		blocked.battleground = true
	end
	if GetTime() - lastBagUpdate < AutoSort.Delay() then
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
	pending = false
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

local function MakePending()
	if not ready or ns.Sort.IsRunning() then
		return -- a running sort's own moves don't count
	end
	pending = true
	if not ticker then
		ticker = C_Timer.NewTicker(CHECK_EVERY, Check)
	end
end

-- A quiet sort stopped by combat: run again once combat is over (Check waits for that).
function AutoSort.Resume()
	MakePending()
end

function AutoSort.OnBagUpdateDelayed()
	lastBagUpdate = GetTime()
	MakePending()
end

-- Quest log changes can turn a bag item into a quest item (or back) without any bag update.
-- Sorting when nothing needs to move makes no moves, so this is cheap.
function AutoSort.OnQuestLogChanged()
	MakePending()
end

