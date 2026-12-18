-- Undo: Undo and Redo for the order (Rules.lua) while the bag panel is open (user, 2026-12-03). Each change puts the
-- order from before it on the Undo stack; Undo and Redo step back and forth; a new change clears Redo. Both stacks go
-- when the panel closes. A step is the whole order, compared by its key (Rules.OrderKey), so an edit that changes
-- nothing isn't one. Load and Reset aren't steps: they start Undo and Redo over (Undo.Forget; user, 2026-12-16: "we
-- have snapshots to recover").

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Undo.lua"] = true -- see ns.FILES (Core.lua)
local Undo = {}
ns.Undo = Undo

local KEEP = 200
local back, ahead, now -- the Undo stack, the Redo stack, the order as it is (nil: not started)

local function State()
	local order = ns.Rules.CopyOrder()
	return { order = order, key = ns.Rules.OrderKey(order) }
end

-- Every change to the order, from anywhere: a step, if it changed anything.
ns.Rules.Watch(function()
	if not now then
		return
	end
	local s = State()
	if s.key == now.key then
		return
	end
	back[#back + 1] = now
	if #back > KEEP then
		table.remove(back, 1)
	end
	ahead, now = {}, s
end)

local function Restore(s)
	now = s -- first, so the write below isn't a step of its own
	ns.Rules.SetOrder(s.order)
end

-- The panel opens: a fresh start, nothing to undo. It closes: both stacks go.
function Undo.Start()
	back, ahead, now = {}, {}, State()
end

function Undo.Stop()
	back, ahead, now = nil, nil, nil
end

-- After Load or Reset: nothing before it to undo, nothing to redo (if started at all).
function Undo.Forget()
	if now then
		Undo.Start()
	end
end

function Undo.CanUndo()
	return back ~= nil and #back > 0
end

function Undo.CanRedo()
	return ahead ~= nil and #ahead > 0
end

function Undo.Undo()
	if Undo.CanUndo() then
		ahead[#ahead + 1] = now
		Restore(table.remove(back))
		return true
	end
end

function Undo.Redo()
	if Undo.CanRedo() then
		back[#back + 1] = now
		Restore(table.remove(ahead))
		return true
	end
end
