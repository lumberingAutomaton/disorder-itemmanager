-- Motion: the engine behind the effects (Borders/Looks.lua's hovers and idles; those ticked, Display.lua). It runs
-- them and gives them a kit:
-- - kit.Glint(g): a band of light crossing group g once, left to right and leaning, over whatever look (or none).
-- - kit.Swell(g, curve): group g swelling by curve(t), 0 to 1, t seconds in, until it gives nil (BagBorders.Swell).
-- - kit.RandomGroup(): one of the layout's groups, never the free space (nil if none); kit.Groups(): all of them;
--   kit.random: math.random (swapped in the tests).
-- - The ticked hovers' Begin(g, kit) as group g lights up, and the first one's Breath(t) while it stays lit
--   (BagBorders.Breathe: each look moves its strength by it).
-- - An idle's Moment(kit), one of those ticked at random: every IDLE_MIN to IDLE_MAX seconds, while the bag shows,
--   nothing is pointed at in it, no group is lit, nothing else moves, not in combat and the bag panel is closed.
-- One frame's OnUpdate draws them, and runs only while something moves.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/Motion.lua"] = true -- see ns.FILES (Core.lua)
local Motion = {}
ns.Motion = Motion
local Display = ns.Display

local TICK = 1 / 30        -- the most often the borders are drawn again
local SPEED = 600          -- a glint's speed across the bag, pixels a second
local BAND = 12            -- half a glint's width, pixels
local LEAN = 21            -- how far right a glint has got by each row further down: it leans
local PEAK = 0.35          -- a glint's strength at its middle
local IDLE_MIN, IDLE_MAX = 10, 20
local WHITE = "Interface\\Buttons\\WHITE8X8"

local driver      -- the frame whose OnUpdate moves things
local breathing   -- the lit group breathing: { hover, since (GetTime) }, or nil
local glint       -- the glint crossing: { cells, started, from, reach } (from, reach: its cells' left and right), or nil
local swell       -- the group swelling: { g, curve, since }, or nil
local lastTick = 0
Motion.random = math.random -- swapped in the tests (the kit's)

-- A glint's two halves on a button: textures over everything, added to what's under them, made the first time.
local function Halves(b)
	if not b.DisorderGlint then
		local h = {}
		for k = 1, 2 do
			h[k] = b:CreateTexture(nil, "OVERLAY", nil, 7)
			h[k]:SetTexture(WHITE)
			h[k]:SetBlendMode("ADD")
			h[k]:Hide()
		end
		b.DisorderGlint = h
	end
	return b.DisorderGlint
end

-- White from alpha a1 at the left to a2 at the right.
local function Fade(t, a1, a2)
	if t.SetGradientAlpha then
		t:SetGradientAlpha("HORIZONTAL", 1, 1, 1, a1, 1, 1, 1, a2)
	elseif CreateColor then
		t:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, a1), CreateColor(1, 1, 1, a2))
	end
end

-- One half of the band on a button: from x0 to x1 across it (cut to the button), the light rising from `from` to `to`
-- strength between the band's ends e0 and e1.
local function Half(t, x0, x1, e0, e1, from, to)
	local size = ns.Borders.SIZE
	local a, b = math.max(0, x0), math.min(size, x1)
	if b - a < 1 then
		t:Hide()
		return
	end
	local function At(x)
		return from + (to - from) * (x - e0) / (e1 - e0)
	end
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", a, 0)
	t:SetSize(b - a, size)
	Fade(t, At(a), At(b))
	t:Show()
end

-- The band's middle at x across button b (its left edge 0): light from x - BAND, full at x, none at x + BAND.
local function Band(b, x)
	local h = Halves(b)
	Half(h[1], x - BAND, x, x - BAND, x, 0, PEAK)
	Half(h[2], x, x + BAND, x, x + BAND, PEAK, 0)
end

local function HideGlint()
	if glint then
		for _, cell in ipairs(glint.cells) do
			local h = cell.button.DisorderGlint
			if h then
				h[1]:Hide()
				h[2]:Hide()
			end
		end
		glint = nil
	end
end

-- Each cell's left edge along the glint's way: its column's, and LEAN more for each row down.
local function Offset(cell)
	return cell.col * (ns.Borders.SIZE + ns.Borders.GAP) + cell.row * LEAN
end

local function StepGlint(now)
	local x = glint.from - BAND + (now - glint.started) * SPEED
	if x > glint.reach + BAND then
		HideGlint()
		return
	end
	for _, cell in ipairs(glint.cells) do
		Band(cell.button, x - Offset(cell))
	end
end

local function Step()
	local now = GetTime()
	if now - lastTick < TICK then
		return
	end
	lastTick = now
	if breathing then
		ns.BagBorders.Breathe(breathing.hover.Breath(now - breathing.since))
	end
	if glint then
		StepGlint(now)
	end
	if swell then
		local s = swell.curve(now - swell.since)
		if s then
			ns.BagBorders.Swell(swell.g, s)
		else
			swell = nil
			ns.BagBorders.Swell(nil)
		end
	end
	if not breathing and not glint and not swell then
		driver:SetScript("OnUpdate", nil)
	end
end

local function Run()
	if driver then
		driver:SetScript("OnUpdate", function()
			ns.Safe(Step)
		end)
	end
end

-- Start a glint across group g, the one before put out.
local function Glint(g)
	HideGlint()
	local cells = ns.BagBorders.Cells(g)
	if #cells == 0 then
		return
	end
	local from, reach = math.huge, 0
	for _, cell in ipairs(cells) do
		from = math.min(from, Offset(cell))
		reach = math.max(reach, Offset(cell) + ns.Borders.SIZE)
	end
	glint = { cells = cells, started = GetTime(), from = from, reach = reach }
	Run()
end

local function StopSwell()
	if swell then
		swell = nil
		ns.BagBorders.Swell(nil)
	end
end

-- Start group g swelling by curve, the one before settled.
local function Swell(g, curve)
	StopSwell()
	if g == nil then
		return
	end
	swell = { g = g, curve = curve, since = GetTime() }
	ns.BagBorders.Swell(g, curve(0) or 0)
	lastTick = 0
	Run()
end

local function Groups()
	return ns.BagBorders.Groups() or {}
end

local function RandomGroup()
	local groups = {}
	for _, g in ipairs(Groups()) do
		if g ~= "gap" then
			groups[#groups + 1] = g
		end
	end
	if #groups > 0 then
		return groups[Motion.random(#groups)]
	end
end

local kit = {
	Glint = function(g)
		if g ~= nil then
			Glint(g)
		end
	end,
	Swell = Swell,
	Groups = Groups,
	RandomGroup = RandomGroup,
	random = function(...)
		return Motion.random(...)
	end,
}

-- The lit group changed (BagBorders.OnLit): whatever moved stops; the ticked hovers begin on it, and it breathes if
-- one does.
local function Lit(g)
	HideGlint()
	StopSwell()
	breathing = nil
	if g == nil or not Display.ShowBorders() then
		return
	end
	for _, hover in ipairs(Display.HoverEffects()) do
		if hover.Begin then
			ns.Safe(hover.Begin, g, kit)
		end
		if hover.Breath and not breathing then
			breathing = { hover = hover, since = GetTime() }
			lastTick = 0
			Run()
		end
	end
end

-- Now and then: one ticked idle's moment, if the bag rests.
local function Idle()
	local idles = Display.IdleEffects()
	if #idles == 0 or Display.Editing() or ns.BagBorders.Lit() or glint or swell or InCombatLockdown()
		or not ns.BagBorders.Resting() then
		return
	end
	idles[Motion.random(#idles)].Moment(kit)
end

local function Later()
	C_Timer.After(IDLE_MIN + Motion.random() * (IDLE_MAX - IDLE_MIN), function()
		ns.Safe(Idle)
		Later()
	end)
end

-- Whether anything moves now: breathing, a glint crossing, and a group swelling (for the tests).
function Motion.Moving()
	return breathing ~= nil, glint ~= nil, swell ~= nil
end

-- One idle moment, if the bag rests (for the tests; Later runs it).
Motion.Idle = Idle

-- At login. Motion.frame: the frame that moves things (for the tests).
function Motion.Setup()
	driver = CreateFrame("Frame")
	Motion.frame = driver
	ns.BagBorders.OnLit(Lit)
	Later()
end

Motion.SPEED, Motion.BAND, Motion.PEAK, Motion.IDLE_MIN, Motion.IDLE_MAX = SPEED, BAND, PEAK, IDLE_MIN, IDLE_MAX
