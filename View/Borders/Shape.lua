-- Shape: which sides of a slot are its run's edge, and what kind of corner each end is, on the bag's grid.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Borders/Shape.lua"] = true -- see ns.FILES (Core.lua)
local Borders = ns.Borders

-- The Combined Backpack's own size (1:1 with the real bag): 37-pixel buttons, 5 apart, 10 across.
local COLS, GAP, SIZE = 10, 5, 37
Borders.COLS, Borders.GAP, Borders.SIZE = COLS, GAP, SIZE

-- Cell i's outline, whatever the style. edge[k] (top, right, bottom, left): the next cell that way is another group,
-- or past the grid. corner[k] (top left, top right, bottom right, bottom left): an outer corner, both its sides edges.
-- kind[k] = { first, second }: what side k meets at each end (left then right, or top then bottom):
-- - "outer": an outer corner;
-- - "on": the run carries straight on (the next slot along is the group's, the same side an edge): the piece crosses
--   the gap at the second end, and starts at the slot's edge at the first (the next slot's piece reaches it);
-- - "inner": an inner corner (the next slot along and the one diagonally beyond it are the group's): it runs on to
--   meet the turning piece.
-- groups and lead as for Colours (Colours.lua).
function Borders.Shape(groups, n, lead, i)
	local grp = groups[i]
	local col = (i + lead - 1) % COLS
	local function Same(q)
		return q >= 1 and q <= n and groups[q] == grp
	end
	local function SameAt(dr, dc)
		local c2 = col + dc
		return c2 >= 0 and c2 < COLS and Same(i + dr * COLS + dc)
	end
	local edge = { not SameAt(-1, 0), not SameAt(0, 1), not SameAt(1, 0), not SameAt(0, -1) }
	-- side k runs along (ar, ac) from its first end to its second; (or_, oc) is outward from it.
	local along = { { 0, 1 }, { 1, 0 }, { 0, 1 }, { 1, 0 } }
	local outward = { { -1, 0 }, { 0, 1 }, { 1, 0 }, { 0, -1 } }
	local kind = {}
	for k = 1, 4 do
		local ar, ac = along[k][1], along[k][2]
		kind[k] = {}
		for e, sign in ipairs({ -1, 1 }) do
			local nr, nc = ar * sign, ac * sign
			if not SameAt(nr, nc) then
				kind[k][e] = "outer"
			elseif SameAt(nr + outward[k][1], nc + outward[k][2]) then
				kind[k][e] = "inner"
			else
				kind[k][e] = "on"
			end
		end
	end
	local corner = { edge[1] and edge[4], edge[1] and edge[2], edge[3] and edge[2], edge[3] and edge[4] }
	return { edge = edge, kind = kind, corner = corner }
end

-- One slot, or one row of the bag panel, drawn as a box of its own: every side an edge, every corner outer.
Borders.BOX = { edge = { true, true, true, true }, corner = { true, true, true, true },
	kind = { { "outer", "outer" }, { "outer", "outer" }, { "outer", "outer" }, { "outer", "outer" } } }
