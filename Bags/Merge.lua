-- Merge: the stack consolidator's plan for the engine (Sort.lua): partial stacks of one item in the normal bags
-- merged, round after round, until none are left (user, 2026-12-11). Started by auto-sort (AutoSort.lua), which
-- decides when. Paced, so a merge with the bags closed doesn't hitch; the rest at full speed if the bags open; stopped
-- at a battleground's end (the game ignores moves on the scoreboard), and after combat or that, auto-sort tries again.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Bags/Merge.lua"] = true -- see ns.FILES (Core.lua)
local Merge = {}
ns.Merge = Merge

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

local SPEC = {
	kind = "merge",
	plan = MergeMoves,
	paced = true,
	hurryIf = function()
		return ns.AutoSort.BagsOpen()
	end,
	stopIf = function()
		return ns.AutoSort.BattlegroundOver() and "battleground over" or nil
	end,
	finished = function(n, r, seconds)
		if n == 0 then
			return "no stacks to merge"
		end
		return ("merged: %d moves in %d rounds, %.1f s"):format(n, r, seconds)
	end,
	interrupted = function()
		ns.AutoSort.Resume()
	end,
}

-- Merge partial stacks and stop. True if it started (Sort.Run).
function Merge.Start()
	return ns.Sort.Run(SPEC)
end
