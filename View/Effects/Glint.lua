-- Glint, an effect (Borders/Looks.lua): a band of light crosses the group pointed at once as it lights up. Idle: now
-- and then a band crosses one group of the resting bag (Motion.lua draws the band).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Effects/Glint.lua"] = true -- see ns.FILES (Core.lua)

ns.Borders.AddHover({ id = "glint", name = "Glint", order = 30, Begin = function(g, kit)
	kit.Glint(g)
end })
ns.Borders.AddIdle({ id = "glint", name = "Glint", order = 30, Moment = function(kit)
	kit.Glint(kit.RandomGroup())
end })
