-- Undo: undo and redo for the order (Rules.lua). Each change puts the order from before it on the undo stack; undo
-- and redo step back and forth; a new change clears redo. A step is the whole order, compared by its key
-- (Rules.OrderKey), so an edit that changes nothing isn't one. The stacks are the profile's own (Profiles.lua: Bind),
-- kept across sessions and shared by the characters using it, with no limit for now. Putting a profile in place isn't
-- a step (Profiles.Loading). Before a character has a profile its steps are kept here, and the profile made on its
-- first change takes them (Stacks).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Undo.lua"] = true -- see ns.FILES (Core.lua)
local Undo = {}
ns.Undo = Undo

local stacks = { back = {}, ahead = {} } -- orders: the undo stack and the redo stack (a profile's, once bound)
local now -- the order as it is, with its key (nil: not looked at yet)

local function State(order)
	order = order or ns.Rules.CopyOrder()
	return { order = order, key = ns.Rules.OrderKey(order) }
end

-- Every change to the order, from anywhere: a step, if it changed anything.
ns.Rules.Watch(function()
	local s = State()
	if not now or (ns.Profiles and ns.Profiles.Loading()) then
		now = s
		return
	end
	if s.key == now.key then
		return
	end
	stacks.back[#stacks.back + 1] = now.order
	stacks.ahead, now = {}, s
end)

-- From now on undo and redo work on these stacks from now on ({ back, ahead }, kept in a profile; nil: fresh ones).
function Undo.Bind(s)
	s = s or {}
	s.back, s.ahead = s.back or {}, s.ahead or {}
	stacks, now = s, State()
end

-- The stacks in use, for a profile to take as its own.
function Undo.Stacks()
	return stacks
end

-- The bag panel opens: the order as it is now is where undo starts from, if nothing has looked at it yet.
function Undo.Start()
	if not now then
		now = State()
	end
end

function Undo.CanUndo()
	return #stacks.back > 0
end

function Undo.CanRedo()
	return #stacks.ahead > 0
end

local function Restore(order)
	now = State(order) -- first, so the write below isn't a step of its own
	ns.Rules.SetOrder(order)
end

function Undo.Undo()
	if Undo.CanUndo() then
		stacks.ahead[#stacks.ahead + 1] = now.order
		Restore(table.remove(stacks.back))
		return true
	end
end

function Undo.Redo()
	if Undo.CanRedo() then
		stacks.back[#stacks.back + 1] = now.order
		Restore(table.remove(stacks.ahead))
		return true
	end
end
