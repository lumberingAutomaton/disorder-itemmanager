-- CharacterIcons: a profile's icons for who uses it (the profiles view's rows and their drag copy): one class icon per
-- class among its users, each once (five mages and a rogue: a mage and a rogue), as many as a row holds; the names are
-- in the tooltip. Each a spec: { file, coords }; false for none.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Profiles/CharacterIcons.lua"] = true -- see ns.FILES (Core.lua)
local CharacterIcons = {}
ns.CharacterIcons = CharacterIcons
local Look = ns.Look

local function ClassSpec(class)
	local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	return c and { file = "Interface\\TargetingFrame\\UI-Classes-Circles", coords = c } or false
end

function CharacterIcons.Of(profile)
	local specs = {}
	for k, class in ipairs(ns.Profiles.Classes(profile)) do
		if k > Look.ROW.ICONS then
			break
		end
		specs[#specs + 1] = ClassSpec(class)
	end
	for k = #specs + 1, Look.ROW.ICONS do
		specs[k] = false
	end
	return specs
end

function CharacterIcons.Paint(pics, specs)
	for k = 1, Look.ROW.ICONS do
		local s, t = specs[k], pics[k]
		t:SetShown(s and true or false)
		if s then
			t:SetTexture(s.file)
			local c = s.coords or { 0, 1, 0, 1 }
			t:SetTexCoord(c[1], c[2], c[3], c[4])
		end
	end
end
