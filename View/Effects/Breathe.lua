-- Breathe, an effect (Borders/Looks.lua): the group pointed at swells and settles, one breath every PERIOD seconds.
-- Idle: now and then one group of the resting bag takes a single breath.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Effects/Breathe.lua"] = true -- see ns.FILES (Core.lua)

local PERIOD = 2

local Breathe = { id = "breathe", name = "Breathe", order = 20, PERIOD = PERIOD }

function Breathe.Breath(t)
	return (1 - math.cos(t % PERIOD / PERIOD * 2 * math.pi)) / 2
end

-- One breath, then over (nil).
local function Once(t)
	if t < PERIOD then
		return Breathe.Breath(t)
	end
end

ns.Borders.AddHover(Breathe)
ns.Borders.AddIdle({ id = Breathe.id, name = Breathe.name, order = Breathe.order, Moment = function(kit)
	kit.Swell(kit.RandomGroup(), Once)
end })
