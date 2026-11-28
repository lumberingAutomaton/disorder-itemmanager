-- Summarises the sort trace (the debug addon's, in the saved settings) per swap-lane setting: how many sorts and
-- swaps, swaps per second, how long the game took to answer, and drops (swaps the game never answered, which
-- leave items locked). For finding how many swap lanes the game takes (user, 2026-11-27).
-- Usage: lua dev/trace_report.lua <WTF/Account/<account>/SavedVariables/Disorder_ItemManager.lua>
local path = assert(arg[1], "usage: lua dev/trace_report.lua <SavedVariables/Disorder_ItemManager.lua>")
dofile(path)
local trace = (DisorderItemManagerDB or {}).sortTrace or {}
print(("%d trace lines"):format(#trace))

local byLanes, order = {}, {}
local function Group(lanes)
	local g = byLanes[lanes]
	if not g then
		g = { lanes = lanes, sorts = 0, finished = 0, swaps = 0, seconds = 0, drops = 0, skipped = 0, answers = {} }
		byLanes[lanes] = g
		order[#order + 1] = lanes
	end
	return g
end

local cur, lastSend
for _, line in ipairs(trace) do
	local t, what, rest = line:match("^([%d.]+) (%S+) ?(.*)$")
	t = tonumber(t)
	if what == "start" then
		local lanes = tonumber(rest:match("lanes (%d+)")) or 1
		cur = { g = Group(lanes), t0 = t, swaps = 0 }
		cur.g.sorts = cur.g.sorts + 1
	elseif cur and what == "move" then
		cur.swaps = cur.swaps + 1
		lastSend = t
	elseif cur and what == "landed" and lastSend then
		cur.g.answers[#cur.g.answers + 1] = t - lastSend
	elseif cur and what == "not" and rest:match("^landed") then
		cur.g.drops = cur.g.drops + (tonumber(rest:match("s: (%d+) swaps")) or 1)
	elseif cur and what == "skipping" then
		cur.g.skipped = cur.g.skipped + 1
	elseif cur and what == "stop" then
		cur.g.swaps = cur.g.swaps + cur.swaps
		cur.g.seconds = cur.g.seconds + (t - cur.t0)
		if rest:match("^ok") then
			cur.g.finished = cur.g.finished + 1
		end
		cur = nil
	end
end

table.sort(order)
print(("%-6s %6s %9s %7s %8s %10s %6s %8s"):format("lanes", "sorts", "finished", "swaps", "swaps/s", "answer ms", "drops", "skipped"))
for _, lanes in ipairs(order) do
	local g = byLanes[lanes]
	table.sort(g.answers)
	local median = #g.answers > 0 and g.answers[math.ceil(#g.answers / 2)] * 1000 or 0
	print(("%-6d %6d %9d %7d %8.1f %10.0f %6d %8d"):format(lanes, g.sorts, g.finished, g.swaps,
		g.seconds > 0 and g.swaps / g.seconds or 0, median, g.drops, g.skipped))
end
print("drops: swaps the game never answered (their items stay locked until a restart).")
print("skipped: locked slots sorts went around (stuck items, items in use, or a vendor holding them).")
