-- Trace: a line for the sort trace (ns.SortTrace), when something has set one; nothing otherwise. Loads before
-- everything that traces.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Core/Trace.lua"] = true -- see ns.FILES (Core.lua)

function ns.Trace(...)
	if ns.SortTrace then
		ns.SortTrace(...)
	end
end
