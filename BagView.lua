-- BagView: the bags shown in the Ordering's order, nothing moved (docs/REDESIGN.md, "Next: show the order instead of
-- making it"; the managed-slots branch, 2026-12-11). Every time Blizzard lays the Combined Backpack out (its
-- UpdateItemLayout: when the bags open or the frame shows, and when a bag changes in a bag slot), its own item buttons
-- are laid out again so each place shows the slot whose item goes there (Sort.Arrange's exact order), the empty slots
-- in the gaps. The items stay where the game put them; a button finds its item by its bag and slot, not by where it
-- sits, so use, drag, split, sell and mail work as ever (tried in game with the Slot probe, 2026-12-11: in and out of
-- combat, nothing blocked, about 1.5 ms an open).
--
-- Nothing is laid out while the bag is open: a new item shows in an empty slot's place (the Free Space run), and an
-- item used up leaves a hole, until the bag opens again.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["BagView.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local BagView = {}
ns.BagView = BagView

-- BagView.OnLayout(buttons, note, ms): set by the debug addon to log each layout. Nothing for players.

-- Buttons by bag, then slot: the Combined Backpack's own on-screen order, the backpack's slot 1 at the top left.
local function ByAddress(a, b)
	local ba, bb = a:GetBagID(), b:GetBagID()
	if ba ~= bb then
		return ba < bb
	end
	return a:GetID() < b:GetID()
end

-- The buttons top left first: Sort.Arrange gives, for each place in the normal bags in on-screen order, the item that
-- goes there, read from its slot, so that place gets the slot's button. The empty places get the empty slots'
-- buttons, in their own order; buttons of slots Disorder doesn't sort as normal bags (a profession bag in a bag slot)
-- come last. Also returns a note for the debug addon's log.
local function InOrder(buttons)
	local layout, n, places = ns.Sort.Arrange()
	local byAddress, main = {}, {}
	for _, b in ipairs(buttons) do
		byAddress[b:GetBagID() .. ":" .. b:GetID()] = b
	end
	for _, s in ipairs(places or {}) do
		main[s.bag .. ":" .. s.slot] = true
	end
	local onScreen, used, gaps = {}, {}, {}
	for p = 1, n do
		local item = layout[p]
		local b = item and byAddress[item.bag .. ":" .. item.slot]
		if b and not used[b] then
			onScreen[p], used[b] = b, true
		else
			gaps[#gaps + 1] = p
		end
	end
	local empties, others = {}, {}
	table.sort(buttons, ByAddress)
	for _, b in ipairs(buttons) do
		if not used[b] then
			local list = main[b:GetBagID() .. ":" .. b:GetID()] and empties or others
			list[#list + 1] = b
		end
	end
	for i, p in ipairs(gaps) do
		onScreen[p] = empties[i]
	end
	local out = {}
	for p = 1, n do
		if onScreen[p] then
			out[#out + 1] = onScreen[p]
		end
	end
	for i = #gaps + 1, #empties do
		out[#out + 1] = empties[i] -- more empty buttons than gaps: shouldn't happen
	end
	for _, b in ipairs(others) do
		out[#out + 1] = b
	end
	return out, ("%d places, %d not normal bags"):format(n, #others)
end

-- After Blizzard's layout: the same grid and anchor, the buttons in Disorder's order. GridLayout fills from the
-- bottom right (Direction BottomRightToTopLeft), so the list goes in from the last place back. If working out the
-- order fails, Blizzard's own layout stays.
local function Relayout(frame)
	local buttons = {}
	for _, b in ipairs(frame.Items or {}) do
		if b:IsShown() then
			buttons[#buttons + 1] = b
		end
	end
	if #buttons == 0 then
		return
	end
	local start = debugprofilestop()
	local ok, list, note = pcall(InOrder, buttons)
	if not ok then
		if BagView.OnLayout then
			BagView.OnLayout(0, "failed: " .. tostring(list), 0)
		end
		return
	end
	local order = {}
	for i = #list, 1, -1 do
		order[#order + 1] = list[i]
	end
	AnchorUtil.GridLayout(order, frame:GetInitialItemAnchor(), frame:GetAnchorLayout())
	if BagView.OnLayout then
		BagView.OnLayout(order, note, debugprofilestop() - start)
	end
end

-- At login (Core.lua): follow the Combined Backpack's layout. Without one (another client, or the bags not combined)
-- nothing changes; the first open of Ordering turns the Combined Backpack on.
function BagView.Setup()
	local frame = ContainerFrameCombinedBags
	if BagView.hooked or not (frame and frame.UpdateItemLayout and AnchorUtil and AnchorUtil.GridLayout) then
		return
	end
	hooksecurefunc(frame, "UpdateItemLayout", Relayout)
	BagView.hooked = true
end
