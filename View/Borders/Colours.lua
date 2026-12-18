-- Colours: each group's colour (Free Space sand, Quest Items gold, a single item grey, the rest from PALETTE, kept
-- apart where groups touch), and softening a colour as the looks show it.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Borders/Colours.lua"] = true -- see ns.FILES (Core.lua)
local Borders = ns.Borders

local COLS = Borders.COLS
-- Colours are mixed SOFTEN of the way toward their own grey (user: less saturated) by the looks, with Borders.Soft.
local SOFTEN = 0.4

Borders.GREY = { 0.72, 0.72, 0.72 }
Borders.GOLD = { 1, 0.82, 0 } -- the game's quest border, and lit (a hovered entry's items, the Custom preview)
-- Easy to tell apart, and away from sand, gold, grey and the lock's red. Six: four always do (the runs are flat
-- regions), corners touching can need more.
Borders.PALETTE = {
	{ 0.25, 0.85, 0.80 }, -- teal
	{ 1.00, 0.45, 0.72 }, -- pink
	{ 0.45, 0.68, 1.00 }, -- sky blue
	{ 0.62, 0.92, 0.30 }, -- lime
	{ 0.75, 0.55, 1.00 }, -- lavender
	{ 0.95, 0.95, 0.95 }, -- white
}

local function QuestEntry(entries)
	for pos, e in ipairs(entries) do
		for _, r in ipairs(e.rules or {}) do
			if ns.Rules.IsQuestRule(r) then
				return pos
			end
		end
	end
end

local function SingleItem(e)
	return e and e.rules and #e.rules == 1 and e.rules[1].kind == "item"
end

-- groups[i]: cell i's group (an entry's position, "gap", or false: no border), the cells laid out COLS across after
-- `lead` empty cells. Returns a colour per group.
function Borders.Colours(groups, n, lead, entries)
	local out, quest = {}, QuestEntry(entries)
	-- Each entry's own colour: its place among the entries that take one, round the palette.
	local own, rank = {}, 0
	for pos, e in ipairs(entries) do
		if pos ~= quest and e.rules and not SingleItem(e) then
			rank = rank + 1
			own[pos] = (rank - 1) % #Borders.PALETTE + 1
		end
	end
	local nodes, index = {}, {}
	for i = 1, n do
		local g = groups[i]
		if g and out[g] == nil and index[g] == nil then
			local e = entries[g]
			if g == "gap" then
				out[g] = ns.Look.SAND
			elseif g == quest then
				out[g] = Borders.GOLD
			elseif not e or SingleItem(e) then
				out[g] = Borders.GREY -- one item isn't a group (user, 2026-12-01)
			else
				nodes[#nodes + 1] = g
				index[g] = #nodes
			end
		end
	end
	-- Which palette groups touch: side by side, above and below, and (if `corners`) corner to corner.
	local function Touching(corners)
		local near = {}
		for k = 1, #nodes do
			near[k] = {}
		end
		local function Link(i, j)
			local a, b = index[groups[i]], index[groups[j]]
			if a and b and a ~= b then
				near[a][b], near[b][a] = true, true
			end
		end
		for i = 1, n do
			local col = (i + lead - 1) % COLS
			if col < COLS - 1 and i + 1 <= n then
				Link(i, i + 1)
			end
			if i + COLS <= n then
				Link(i, i + COLS)
				if corners and col < COLS - 1 and i + COLS + 1 <= n then
					Link(i, i + COLS + 1)
				end
				if corners and col > 0 then
					Link(i, i + COLS - 1)
				end
			end
		end
		return near
	end
	-- Each group in turn, its own colour first, then the palette's order from there; back up when one has none left.
	-- Steps are capped (a few hundred at most for a bag's 20-odd groups).
	local function Pick(near)
		local pick, steps = {}, 0
		local function Try(k)
			if k > #nodes then
				return true
			end
			steps = steps + 1
			if steps > 20000 then
				return false
			end
			local pref, order = own[nodes[k]] or 1, {}
			for d = 0, #Borders.PALETTE - 1 do
				order[#order + 1] = (pref - 1 + d) % #Borders.PALETTE + 1
			end
			for _, c in ipairs(order) do
				local free = true
				for j in pairs(near[k]) do
					if pick[j] == c then
						free = false
						break
					end
				end
				if free then
					pick[k] = c
					if Try(k + 1) then
						return true
					end
					pick[k] = nil
				end
			end
			return false
		end
		return Try(1) and pick
	end
	local pick = Pick(Touching(true)) or Pick(Touching(false)) -- corners only if they can be kept apart
	for k, g in ipairs(nodes) do
		local c = pick and pick[k] or own[g] or 1
		out[g] = Borders.PALETTE[c]
	end
	return out
end

-- Colour c, mixed `amount` (default SOFTEN) of the way toward its grey (its luminance).
function Borders.Soft(c, amount)
	amount = amount or SOFTEN
	local y = 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
	return { c[1] + (y - c[1]) * amount, c[2] + (y - c[2]) * amount, c[3] + (y - c[3]) * amount }
end
