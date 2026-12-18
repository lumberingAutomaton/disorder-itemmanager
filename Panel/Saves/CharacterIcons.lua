-- CharacterIcons: a save's three icons for whose save it is (the Saves view's rows and their drag copy): faction,
-- race and class of the character the save kept (Saves.CharacterInfo). Each a spec: { atlas } or { file, coords };
-- false for none. Race by the game's atlas (Forever has them: user's /dump, 2026-12-17).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Saves/CharacterIcons.lua"] = true -- see ns.FILES (Core.lua)
local CharacterIcons = {}
ns.CharacterIcons = CharacterIcons
local Look = ns.Look

local FACTION = { Alliance = "Interface\\Icons\\INV_BannerPVP_02", Horde = "Interface\\Icons\\INV_BannerPVP_01" }
local RACE_ATLAS = { Scourge = "undead", NightElf = "nightelf" }

local function AtlasExists(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function RaceSpec(race, sex)
	if not race then
		return false
	end
	local atlas = ("raceicon-%s-%s"):format(RACE_ATLAS[race] or race:lower(), sex == 3 and "female" or "male")
	return AtlasExists(atlas) and { atlas = atlas } or false
end

local function ClassSpec(class)
	local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	return c and { file = "Interface\\TargetingFrame\\UI-Classes-Circles", coords = c } or false
end

function CharacterIcons.Of(entry)
	local info = ns.Saves.CharacterInfo(entry)
	if not info then
		return { false, false, false }
	end
	local f = FACTION[info.faction or ""]
	return { f and { file = f } or false, RaceSpec(info.race, info.sex), ClassSpec(info.class) }
end

function CharacterIcons.Paint(pics, specs)
	for k = 1, Look.ROW.ICONS do
		local s, t = specs[k], pics[k]
		t:SetShown(s and true or false)
		if s then
			if s.atlas then
				t:SetAtlas(s.atlas)
			else
				t:SetTexture(s.file)
				local c = s.coords or { 0, 1, 0, 1 }
				t:SetTexCoord(c[1], c[2], c[3], c[4])
			end
		end
	end
end
