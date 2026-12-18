-- AutoSort: the stack consolidator (user, 2026-12-11). Partial stacks of one item in the normal bags are merged by
-- themselves; nothing else moves, since the bags are shown in order instead (BagView.lua). Named for what it was:
-- the auto-sort that put the bags in order by moving items, the whole addon until the full sort was removed
-- (2026-12-11).
--
-- Rules:
-- - Any bag change (loot, crafting, using something up, selling) makes a merge pending.
-- - Bags open: a pending merge waits for them to close. (One already running when they open finishes at full speed:
--   Sort.lua.)
-- - Also waits out: combat, an item on the cursor, vendor/bank/mail/trade/auction/guild bank windows, a battleground
--   that has ended, a run already going, and bag changes in the last 1.1 s (so a burst of looting gives one merge).
-- - Options > Merge partial stacks off: nothing runs at all.
-- - Merging doesn't need an order: it runs with nothing in Sort Order too.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Bags/AutoSort.lua"] = true -- see ns.FILES (Core.lua)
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

local Trace = ns.Trace -- Core/Trace.lua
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

-- Everything auto-sort is waiting for right now, as reasons in words (empty: nothing), for outside tools
-- too. blocked.battleground is set when one of them is the end of a battleground.
function AutoSort.Blockers()
	local blocked = {}
	local function Add(reason)
		blocked[#blocked + 1] = reason
	end
	if not ready then Add("login grace period") end
	if not AutoSort.MergeOn() then Add("merging partial stacks is off") end
	if ns.Sort.IsRunning() then Add("a sort is running") end
	if InCombatLockdown() then Add("in combat") end
	if GetCursorInfo() then Add("cursor is holding something") end
	if BagsOpen() then
		Add("bags are open")
	end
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
	-- Switched off while waiting: the merge is dropped, not kept for when it's back on.
	if not pending or not AutoSort.MergeOn() then
		pending = false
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
	ns.Merge.Start()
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

-- A merge stopped by combat or a battleground's end: run again once it can (Check waits for that).
function AutoSort.Resume()
	MakePending()
end

function AutoSort.OnBagUpdateDelayed()
	lastBagUpdate = GetTime()
	MakePending()
end

