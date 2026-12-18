-- BagView: the bags shown in the Ordering's order, nothing moved (the managed-slots branch, 2026-12-11). Every time
-- Blizzard lays the Combined Backpack out (its UpdateItemLayout: when the bags open or the frame shows, and when a bag
-- changes in a bag slot), its own item buttons are laid out again so each place shows the slot whose item goes there
-- (BagView.Arrange's exact order), the empty slots in the gaps. The items stay where the game put them; a button finds
-- its item by its bag and slot, not by where it sits, so use, drag, split, sell and mail work as ever (tried in game
-- with the Slot probe, 2026-12-11: in and out of combat, nothing blocked, about 1.5 ms an open).
--
-- Nothing is laid out while the bag is open: a new item shows in an empty slot's place (the Free Space run), and an
-- item used up leaves a hole, until the bag opens again.
--
-- With each layout: the category borders (BagBorders.lua) and the game's quest borders (QuestBorders.lua).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/BagView.lua"] = true -- see ns.FILES (Core.lua)
local BagView = {}
ns.BagView = BagView

-- BagView.OnLayout(buttons, note, ms): a hook for outside tools, told of each layout. Nothing for players. What it
-- throws is kept (Errors.lua), never raised: it runs inside Blizzard's layout.
local function Told(buttons, note, ms)
	if BagView.OnLayout then
		ns.Safe(BagView.OnLayout, buttons, note, ms)
	end
end

-- The view's order: nothing moves, so every item gets an exact place (user, 2026-12-11). By its entry's place, then
-- within an entry: class, subclass, item ID (copies of one item together), then bigger stacks away from Free Space, the
-- partial stack nearest it. Below Free Space the order inside an entry reads from the bottom edge, as a combined
-- entry's rules do (Place.lua's Index), so a stack's place mirrors too. Items not ordered yet, attached to Free Space,
-- are ordered the same way.
local function FromEdge(a, b)
	if a.classID ~= b.classID then
		return a.classID < b.classID
	end
	if a.subclassID ~= b.subclassID then
		return a.subclassID < b.subclassID
	end
	if a.itemID ~= b.itemID then
		return a.itemID < b.itemID
	end
	if a.sig ~= b.sig then
		return a.sig < b.sig
	end
	if a.count ~= b.count then
		return a.count > b.count
	end
	return a.index < b.index
end

-- Returns: per normal-bag slot in on-screen order the item shown there or nil, the slot count, and the slots.
function BagView.Arrange()
	local main = {}
	for _, s in ipairs(ns.Bags.Read()) do
		if s.zone == "main" then
			main[#main + 1] = s
		end
	end
	local out = {}
	if not ns.Rules.HasEntries() then
		for p, s in ipairs(main) do
			out[p] = s.item
		end
		return out, #main, main
	end
	local emptySpace = ns.Place.EmptySpace()
	local floaters, sinkers = {}, {}
	for index, s in ipairs(main) do
		local item = s.item
		if item then
			item.place, item.index = ns.Place.Resolve(item), index
			local list = item.place < emptySpace and floaters or sinkers
			list[#list + 1] = item
		end
	end
	table.sort(floaters, function(a, b)
		if a.place ~= b.place then
			return a.place < b.place
		end
		return FromEdge(a, b)
	end)
	table.sort(sinkers, function(a, b)
		if a.place ~= b.place then
			return a.place < b.place
		end
		return FromEdge(b, a) -- on screen top to bottom, so the bottom edge's first item comes last
	end)
	for i, item in ipairs(floaters) do
		out[i] = item
	end
	local first = #main - #sinkers
	for i, item in ipairs(sinkers) do
		out[first + i] = item
	end
	return out, #main, main
end

-- Buttons by bag, then slot: the Combined Backpack's own on-screen order, the backpack's slot 1 at the top left.
local function ByAddress(a, b)
	local ba, bb = a:GetBagID(), b:GetBagID()
	if ba ~= bb then
		return ba < bb
	end
	return a:GetID() < b:GetID()
end

-- The buttons top left first: BagView.Arrange gives, for each place in the normal bags in on-screen order, the item
-- that goes there, read from its slot, so that place gets the slot's button. The empty places get the empty slots'
-- buttons, in their own order; buttons of slots Disorder doesn't sort as normal bags (a profession bag in a bag slot)
-- come last. Also returns a note for BagView.OnLayout.
local function InOrder(buttons)
	local layout, n, places = BagView.Arrange()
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
	-- held[i]: out[i]'s item, "empty", or false (not a normal bag), for the borders.
	local out, held = {}, {}
	for p = 1, n do
		if onScreen[p] then
			out[#out + 1] = onScreen[p]
			held[#out] = layout[p] or "empty"
		end
	end
	for i = #gaps + 1, #empties do
		out[#out + 1] = empties[i] -- more empty buttons than gaps: shouldn't happen
		held[#out] = "empty"
	end
	for _, b in ipairs(others) do
		out[#out + 1] = b
		held[#out] = false
	end
	return out, ("%d places, %d not normal bags"):format(n, #others), held
end

local shown -- the last layout: list, its buttons top left first; held, what each holds (InOrder)

-- The items in the last layout, top left first (for the bag panel's row icons), and each one's group as the borders
-- worked it out (BagBorders.GroupAt: an entry's position in Rules.CopyOrder, or "gap"; nil when none were drawn).
function BagView.LaidOut()
	local items, groups = {}, {}
	for i, h in ipairs(shown and shown.held or {}) do
		if type(h) == "table" then
			items[#items + 1] = h
			groups[#items] = ns.BagBorders.GroupAt(i)
		end
	end
	return items, groups
end

-- Blizzard lays the bag out twice for each open, in the same frame (from showing it and from building it;
-- 2026-12-13): the second time, the same buttons get the order already worked out, and nothing else is
-- redone (the borders are on the buttons, so they go with them). Halves an open's cost (about 1.5 ms a layout with
-- borders off, 1.9 with On hover, 3.9 with Always, 76 buttons). A layout in another frame, or of other buttons, is
-- worked out afresh.
local last -- the last layout: at (its frame's GetTime), count and has (its buttons), order (as given to GridLayout)

local function SameLayout(buttons)
	if not (last and last.at == GetTime() and last.count == #buttons) then
		return false
	end
	for _, b in ipairs(buttons) do
		if not last.has[b] then
			return false
		end
	end
	return true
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
	if SameLayout(buttons) then
		AnchorUtil.GridLayout(last.order, frame:GetInitialItemAnchor(), frame:GetAnchorLayout())
		Told(last.order, "the same as the one just before, reused", debugprofilestop() - start)
		return
	end
	last = nil
	local ok, list, note, held = ns.Safe(InOrder, buttons)
	if not ok then
		shown = nil
		ns.BagBorders.Show(nil)
		Told(0, "failed: " .. tostring(list), 0)
		return
	end
	local order = {}
	for i = #list, 1, -1 do
		order[#order + 1] = list[i]
	end
	AnchorUtil.GridLayout(order, frame:GetInitialItemAnchor(), frame:GetAnchorLayout())
	ns.QuestBorders.Refresh()
	shown = { list = list, held = held }
	ns.BagBorders.Show(shown)
	local has = {}
	for _, b in ipairs(buttons) do
		has[b] = true
	end
	last = { at = GetTime(), count = #buttons, has = has, order = order }
	Told(order, note, debugprofilestop() - start)
end

-- Lay the open bag out again now, worked out afresh (the bag customizer, on each change). Only our own re-anchoring
-- runs, not Blizzard's layout. Nothing if the bag isn't open.
function BagView.LayOutNow()
	local frame = ContainerFrameCombinedBags
	if frame and frame:IsShown() then
		last = nil
		Relayout(frame)
	end
end

-- At login (Core.lua): follow the Combined Backpack's layout. Without one (another client, or the bags not combined)
-- nothing changes; the first open of Ordering turns the Combined Backpack on.
-- Disorder's top-to-bottom order is the Combined Backpack's, so Reset all settings and the panel's first open turn
-- Blizzard's Combined Backpack on if it's off (user, 2026-11-25: when they start, never at login): the call Blizzard's
-- own bag menu makes.
function BagView.EnsureCombined()
	if GetCVar("combinedBags") ~= nil and not GetCVarBool("combinedBags") then
		SetCVar("combinedBags", 1)
	end
end

-- The panel's first open ever (`laidOut`, named for when it laid out a default order) turns the Combined Backpack on.
function BagView.FirstOpen()
	if not InCombatLockdown() and not DisorderItemManagerDB.laidOut then
		BagView.EnsureCombined()
		DisorderItemManagerDB.laidOut = true
	end
end

function BagView.Setup()
	local frame = ContainerFrameCombinedBags
	if BagView.hooked or not (frame and frame.UpdateItemLayout and AnchorUtil and AnchorUtil.GridLayout) then
		return
	end
	hooksecurefunc(frame, "UpdateItemLayout", Relayout)
	ns.QuestBorders.Setup()
	ns.BagBorders.Setup(frame)
	BagView.hooked = true
end
