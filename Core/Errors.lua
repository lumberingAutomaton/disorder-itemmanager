-- Errors: what the addon's guarded calls caught. Drawing the bag runs inside Blizzard's bag code, so a failure there is
-- caught (ns.Safe, in place of pcall) rather than let break the bag; each one is kept, with where it happened, for
-- outside tools to show (ns.Errors). Players see nothing (user, 2026-12-16: no chat lines on failure). Loads first, so
-- every file can use it.
--
-- Saved (DisorderItemManagerDB.errors): the last MAX distinct errors, newest first, each { message, stack, count,
-- first, last } (times as date strings). The same message again only counts up, so an error every frame stays one.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Core/Errors.lua"] = true -- see ns.FILES (Core.lua)

local MAX = 20
local STACK_CHARS = 1000
local session = {} -- before the saved settings exist (nothing guarded runs that early, but just in case)

local function List()
	local db = DisorderItemManagerDB
	if type(db) ~= "table" then
		return session
	end
	db.errors = db.errors or {}
	return db.errors
end

-- The error handler: note it, and hand the message back unchanged, as pcall would.
local function Record(err)
	local message = tostring(err)
	local list = List()
	local now = date("%Y-%m-%d %H:%M:%S")
	for i, e in ipairs(list) do
		if e.message == message then
			e.count, e.last = e.count + 1, now
			if i > 1 then
				table.remove(list, i)
				table.insert(list, 1, e)
			end
			return err
		end
	end
	local stack = debugstack and debugstack(2) or nil
	if stack and #stack > STACK_CHARS then
		stack = stack:sub(1, STACK_CHARS)
	end
	table.insert(list, 1, { message = message, stack = stack, count = 1, first = now, last = now })
	while #list > MAX do
		table.remove(list)
	end
	return err
end

-- pcall, keeping what it catches: returns true and fn's results, or false and the error.
function ns.Safe(fn, ...)
	return xpcall(fn, Record, ...)
end

-- For outside tools: the errors kept, newest first, and forgetting them.
function ns.Errors()
	return List()
end

function ns.ClearErrors()
	local list = List()
	for i = #list, 1, -1 do
		list[i] = nil
	end
end
