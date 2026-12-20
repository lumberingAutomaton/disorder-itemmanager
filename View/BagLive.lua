-- BagLive: the open bag kept in order as its contents change. Loot, a purchase, mail, a merge: once the bags settle
-- (BAG_UPDATE_DELAYED), the open bag is laid out again (BagView.LayOutNow) and the bag panel follows. Not while the
-- player may be using the bag: the pointer over it (what's under the pointer would move), an item on the cursor (one
-- dropped back would land somewhere else), or combat. Then it waits, looking again every CHECK seconds, and lays out
-- once when they're done, however many changes came meanwhile. A closed bag is laid out when it opens, so nothing
-- waits for it.
--
-- Except right after the game's sort button (SortButton.lua): the player asked for the bag to change, so its moves,
-- which come back as one set, are laid out at once with the pointer still on the bag. Once, or SORT_WINDOW seconds
-- if the sort changed nothing.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/BagLive.lua"] = true -- see ns.FILES (Core.lua)
local BagLive = {}
ns.BagLive = BagLive

local CHECK = 0.1 -- seconds between looks while waiting
local SORT_WINDOW = 5 -- seconds a sort's moves are waited for
local sortedAt -- when the sort button was clicked (GetTime), until its moves are laid out
local pending = false -- a change not laid out yet
local checking = false -- a look is already due

local function OpenBag()
	local frame = ContainerFrameCombinedBags
	return frame and frame:IsShown() and frame or nil
end

local function JustSorted()
	return sortedAt ~= nil and GetTime() - sortedAt < SORT_WINDOW
end

-- Might the player be using the bag right now? Pointing at it doesn't count just after a sort.
function BagLive.Busy(frame)
	return (frame:IsMouseOver() and not JustSorted()) or GetCursorInfo() ~= nil or InCombatLockdown()
end

-- The game's sort button was clicked (SortButton.lua): its moves are laid out as soon as they come.
function BagLive.Sorted()
	sortedAt = GetTime()
end

local function Check()
	checking = false
	if not pending then
		return
	end
	local frame = OpenBag()
	if not frame then
		pending = false -- laid out when it opens
		return
	end
	if BagLive.Busy(frame) then
		checking = true
		C_Timer.After(CHECK, function()
			ns.Safe(Check)
		end)
		return
	end
	pending, sortedAt = false, nil
	ns.BagView.LayOutNow()
	ns.BagPanel.Refresh()
end

-- The bags settled after a change (Core.lua).
function BagLive.OnBagUpdateDelayed()
	if not ns.BagView.hooked then
		return -- the bags aren't combined: nothing of ours is shown
	end
	pending = true
	if not checking then
		ns.Safe(Check)
	end
end

-- Waiting for the player (for tests and outside tools).
function BagLive.Waiting()
	return pending
end
