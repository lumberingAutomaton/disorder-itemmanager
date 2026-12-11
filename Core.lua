-- Core: start-up, the load check, events, and /dim (the only command: it opens the settings; user,
-- 2026-11-26). Everything else lives in its feature's file (see ns.FILES).

local ADDON, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Core.lua"] = true -- see ns.FILES below and the Files section
local N, L = ns.Noun, ns.L -- nouns in its colour, plain words (see Text.lua)

function ns.Print(msg)
	print("|cffc8a96e" .. ns.L("AddonName") .. ":|r " .. msg)
end
local Print = ns.Print

-- Every file the addon expects, in .toc order. Each marks itself in ns.loadedFiles as it loads; the login
-- check and the Debug > Files section compare the two (dev/files_check.lua keeps this list equal to the .toc).
ns.FILES = { "Text.lua", "Custom.lua", "Rules.lua", "Bags.lua", "Sound.lua", "Sort.lua", "AutoSort.lua", "Settings.lua",
	"Ordering.lua", "VirtualBag.lua", "HoldOut.lua", "Options.lua", "History.lua", "SortButton.lua",
	"Core.lua" }
ns.ADDON = ADDON

-- The addon's insides, for the debug addon (Disorder_ItemManager_Debug), which loads after it and adds its tools from
-- outside. The one global besides the saved settings and /dim.
DisorderItemManager = ns

-- A Custom's tooltip text came late (Custom.lua): Items shows the new answer.
ns.Custom.OnArrived = function()
	ns.Order.OnBagUpdate()
end

-- Files in ns.FILES that didn't load: an incomplete install.
function ns.MissingFiles()
	local missing = {}
	for _, file in ipairs(ns.FILES) do
		if not ns.loadedFiles[file] then
			missing[#missing + 1] = file
		end
	end
	return missing
end

SLASH_DISORDERITEMMANAGER1 = "/dim"
SlashCmdList.DISORDERITEMMANAGER = function()
	ns.Settings.Toggle()
end

-- Events --------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(self, event, arg1, arg2)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		DisorderItemManagerDB = DisorderItemManagerDB or {}
		DisorderItemManagerDB.lastMove = nil -- left over from the 0.0.1 probe
		ns.Rules.Init()
		self:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		-- A missing file means an incomplete install. Without it the rest of the addon can't work, so say so
		-- instead of failing quietly. Debug > Files shows the same list.
		local missing = ns.MissingFiles()
		if #missing > 0 then
			Print("|cffff6666File Not Found: " .. table.concat(missing, ", ") .. ". Reinstall Disorder and /reload.|r")
			self:UnregisterAllEvents()
			return
		end
		ns.Rules.SetCharacter(UnitName("player"))
		ns.Rules.Snapshot() -- safety net; logout normally takes it (only if the rules aren't in History)
		ns.SortButton.Setup()
	elseif event == "PLAYER_LOGOUT" then
		-- Logout, quit and /reload all fire this before WoW writes saved data: a Snapshot of the rules if
		-- they've changed (user, 2026-11-25: logout rather than login; a crash skips it, but then the
		-- session's changes aren't written either).
		ns.Rules.Snapshot()
	elseif event == "PLAYER_ENTERING_WORLD" then
		ns.AutoSort.OnEnteringWorld()
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		ns.Settings.RefreshNames() -- item names in the ladder that weren't loaded yet (no re-sort)
		ns.Order.OnBagUpdate() -- item names in the Order list
	elseif event == "ITEM_DATA_LOAD_RESULT" then
		ns.Custom.OnItemLoaded(arg1, arg2)
	elseif event == "SPELL_DATA_LOAD_RESULT" then
		ns.Custom.OnSpellLoaded(arg1)
	elseif event == "PLAYER_REGEN_DISABLED" then
		ns.Sort.OnCombatStart()
		ns.Settings.OnCombat()
		ns.SortButton.OnCombat(true)
	elseif event == "PLAYER_REGEN_ENABLED" then
		ns.SortButton.OnCombat(false)
	elseif event == "QUEST_LOG_UPDATE" then
		ns.AutoSort.OnQuestLogChanged()
	elseif event == "BAG_UPDATE_DELAYED" then
		ns.Sort.OnBagUpdateDelayed()
		ns.AutoSort.OnBagUpdateDelayed()
		ns.Order.OnBagUpdate()
		ns.HoldOut.OnBagUpdate()
	end
end)
