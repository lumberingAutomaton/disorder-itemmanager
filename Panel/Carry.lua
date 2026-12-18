-- Carry: an item from the bag, carried onto the Sorting list (the bag customizer's step 4, 2026-12-15). Picked up with
-- the game's own drag (the step 1 probe: our frames see it on the cursor, get it when it's let go, and ClearCursor
-- puts it back in its slot). Held over the list, it shows where it would land, in its group's colour, its group lit in
-- the bag; let go there, it goes back to its slot and the menu asks what to add (Menu.OfferItem): a new entry
-- between entries, or into the entry under it. Let go anywhere else on the panel, it just goes back. Nothing shows for
-- an item no choice would move (Adding.Movers: none).
--
-- The list it's carried onto (the bag panel's Sorting view) is handed in with Carry.Attach: what it needs of the list,
-- nothing more.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Carry.lua"] = true -- see ns.FILES (Core.lua)
local Carry = {}
ns.Carry = Carry

local side    -- the list (Carry.Attach)
local carried -- the bag's item on the cursor: { itemID, item, g, opts, colour }
local wasDown -- the left button was down last frame (a release seen by Update)

-- side: TargetAt() (where a drop would land, nil off the list), ShowTarget(t, force) (show it; nil: none; shown
-- again only if it changed, unless forced), SetColour(c) (the drop line's and target's), Busy() (a row or a chip
-- being dragged there), Showing() (the list is the view shown), ShowList() (show it), IsMouseOver() (the panel).
function Carry.Attach(s)
	side = s
end

-- The bag's item on the cursor: found by its slot, locked while it's held. Not from the bag (equipped, the bank):
-- no choices.
local function CursorItem()
	local kind, id = GetCursorInfo()
	if kind ~= "item" then
		return nil
	end
	if carried and carried.itemID == id then
		return carried
	end
	local items, groups = ns.BagView.LaidOut()
	for i, item in ipairs(items) do
		local info = item.itemID == id and item.bag and C_Container.GetContainerItemInfo(item.bag, item.slot)
		if info and info.isLocked then
			local g = groups[i]
			local c = type(g) == "number" and ns.BagBorders.Colours()[g]
			return { itemID = id, item = item, g = type(g) == "number" and g or nil,
				opts = ns.Adding.Movers(item), colour = c and ns.Borders.Soft(c) or ns.Look.NEUTRAL }
		end
	end
	return { itemID = id, opts = {} }
end

-- Is an item from the bag being carried over the panel?
function Carry.Carrying()
	return carried ~= nil
end

-- The panel closed: nothing carried.
function Carry.Reset()
	carried = nil
end

-- Let go: on the list, back in its slot and the menu asks; anywhere else on the panel, just back in its slot.
function Carry.Drop()
	if ns.Popup.IsOpen() then
		return
	end
	local c = CursorItem()
	if not c then
		return
	end
	ClearCursor() -- back in its slot
	carried = nil
	local t = #c.opts > 0 and side.TargetAt()
	if not t then
		side.ShowTarget(nil)
		ns.BagBorders.Unpoint()
		return
	end
	side.ShowTarget(t, true) -- stays shown while the menu asks
	local asked = ns.Menu.OfferItem(t, c.item, c.opts, function()
		side.ShowTarget(nil, true)
		ns.BagBorders.Unpoint()
	end)
	if not asked then
		side.ShowTarget(nil)
	end
end

-- Every frame the panel shows: an item picked up, held over the list, put down. A release over the panel is caught
-- here too, wherever it is: the header's buttons and the scroll bar take the mouse without catching a drop, which left
-- the item on the cursor (user, 2026-12-15: "doesn't drop on release").
function Carry.Update()
	local down = IsMouseButtonDown("LeftButton")
	local released = wasDown and not down
	wasDown = down
	if ns.Popup.IsOpen() or side.Busy() then
		return
	end
	if not side.Showing() then
		if GetCursorInfo() == "item" then
			side.ShowList() -- an item picked up from the bag: back to the list to drop it
		end
		return
	end
	if released and carried and side.IsMouseOver() then
		Carry.Drop()
		return
	end
	local was = carried
	carried = CursorItem()
	if carried ~= was then
		side.ShowTarget(nil)
		if was then
			ns.BagBorders.Unpoint()
		end
		if carried and #carried.opts > 0 then
			side.SetColour(carried.colour)
		end
	end
	local t = carried and #carried.opts > 0 and side.TargetAt() or nil
	if t and carried.g and ns.BagBorders.Lit() ~= carried.g then
		ns.BagBorders.Point(carried.g) -- its group lit in the bag while it's held over the list
	end
	side.ShowTarget(t)
end
