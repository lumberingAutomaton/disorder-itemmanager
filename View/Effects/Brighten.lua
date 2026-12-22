-- Brighten, an effect (Borders/Looks.lua), the hover's default: the group pointed at drawn lit. Idle: now and then one
-- group of the resting bag lights up and fades back.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Effects/Brighten.lua"] = true -- see ns.FILES (Core.lua)

local RISE, FALL = 0.15, 0.85 -- the idle's: seconds to light up, and to fade back

local Brighten = { id = "brighten", name = "Brighten", order = 10, RISE = RISE, FALL = FALL }

-- The idle's swell t seconds in, 0 to 1; nil once it's over.
function Brighten.Swell(t)
	if t < RISE then
		return t / RISE
	elseif t < RISE + FALL then
		return 1 - (t - RISE) / FALL
	end
end

ns.Borders.AddHover({ id = Brighten.id, name = Brighten.name, order = Brighten.order, bright = true })
ns.Borders.AddIdle({ id = Brighten.id, name = Brighten.name, order = Brighten.order, RISE = RISE, FALL = FALL,
	Moment = function(kit)
		kit.Swell(kit.RandomGroup(), Brighten.Swell)
	end })
