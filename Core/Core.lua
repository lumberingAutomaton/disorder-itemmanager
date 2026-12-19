-- Core: start-up, the load check, events, and /dim (the only command: it opens the bag panel beside the bag).
-- Everything else lives in its feature's file (see ns.FILES).

local ADDON, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Core/Core.lua"] = true -- see ns.FILES below
local N, L = ns.Noun, ns.L -- nouns in its colour, plain words (see Text.lua)

function ns.Print(msg)
	print("|cffc8a96e" .. ns.L("AddonName") .. ":|r " .. msg)
end
local Print = ns.Print

-- Every file the addon expects, in .toc order. Each marks itself in ns.loadedFiles as it loads; the login
-- check compares the two (Tests/files_check.lua keeps this list equal to the .toc).
ns.FILES = { "Core/Errors.lua", "Core/Trace.lua", "Core/Text.lua", "Order/Custom.lua", "Order/Rules.lua",
	"Order/Names.lua", "Order/Place.lua", "Order/Undo.lua", "Order/Saves.lua", "Bags/Bags.lua", "Bags/Sound.lua",
	"Bags/Sort.lua", "Bags/Merge.lua", "Bags/AutoSort.lua", "UI/Look.lua", "UI/PressDrag.lua", "UI/Tooltip.lua",
	"UI/Pages.lua", "Panel/Entries.lua", "Panel/List.lua", "View/Borders/Groups.lua", "View/Borders/Shape.lua",
	"View/Borders/Colours.lua", "View/Borders/Kit.lua", "View/Borders/Looks.lua", "View/Looks/Glow.lua",
	"View/Looks/Glass.lua", "Panel/Adding/Popup.lua", "Panel/Adding/Choices.lua", "Panel/Adding/Menu.lua",
	"Panel/Adding/CustomEditor.lua", "Panel/Options.lua", "Panel/SortButton.lua", "View/Display.lua",
	"View/QuestBorders.lua", "View/NewItems.lua", "View/BagBorders.lua", "View/BagView.lua", "View/BagLive.lua",
	"Panel/DragCopy.lua", "Panel/Carry.lua", "Panel/SortingView.lua", "Panel/BagPanel.lua", "Panel/Palette.lua",
	"Panel/Saves/CharacterIcons.lua", "Panel/Saves/Preview.lua", "Panel/Saves/SavesView.lua", "Core/Core.lua" }
ns.ADDON = ADDON

-- The addon's insides, a hook for outside tools: an addon that loads after this one works on it from outside. The one
-- global besides the saved settings and /dim.
DisorderItemManager = ns

-- A custom rule's tooltip text came late, or read differently (Custom.lua): the open bag and its panel show the new answer
-- (not in combat: the bag is laid out again).
ns.Custom.OnArrived = function()
	if not InCombatLockdown() then
		ns.BagView.LayOutNow()
		ns.BagPanel.Refresh()
	end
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
SlashCmdList.DISORDERITEMMANAGER = function(msg)
	ns.BagPanel.Toggle() -- the order beside the bag
end

-- Events --------------------------------------------------------------------------------------

local namesSoon = false -- a refresh for item names asked for, not done yet
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
frame:RegisterEvent("SPELL_DATA_LOAD_RESULT")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(self, event, arg1, arg2)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		DisorderItemManagerDB = DisorderItemManagerDB or {}
		ns.Rules.Init()
		ns.Saves.Init()
		self:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		-- A missing file means an incomplete install. Without it the rest of the addon can't work, so say so
		-- instead of failing quietly.
		local missing = ns.MissingFiles()
		if #missing > 0 then
			Print("|cffff6666File Not Found: " .. table.concat(missing, ", ") .. ". Reinstall " .. ns.L("AddonName") .. " and /reload.|r")
			self:UnregisterAllEvents()
			return
		end
		ns.Saves.SetCharacter(ns.Saves.FullName("player"), ns.Saves.WhoIs("player"))
		ns.Saves.Snapshot() -- safety net; logout normally takes it (only if the rules aren't in History)
		ns.SortButton.Setup()
		ns.BagView.Setup()
	elseif event == "PLAYER_LOGOUT" then
		-- Logout, quit and /reload all fire this before WoW writes saved data: a snapshot of the rules if
		-- they've changed (at logout rather than login; a crash skips it, but then the
		-- session's changes aren't written either).
		ns.Saves.Snapshot()
	elseif event == "PLAYER_ENTERING_WORLD" then
		ns.AutoSort.OnEnteringWorld()
		ns.NewItems.Scan() -- the baseline: nothing glows at login
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		-- An item's name loaded: the panel's rows and chips show it, once a frame however many arrive.
		if not namesSoon then
			namesSoon = true
			C_Timer.After(0, function()
				namesSoon = false
				ns.BagPanel.Refresh()
			end)
		end
	elseif event == "ITEM_DATA_LOAD_RESULT" then
		ns.Custom.OnItemLoaded(arg1, arg2)
	elseif event == "SPELL_DATA_LOAD_RESULT" then
		ns.Custom.OnSpellLoaded(arg1)
	elseif event == "PLAYER_REGEN_DISABLED" then
		ns.Sort.OnCombatStart()
		ns.SortButton.OnCombat(true)
	elseif event == "PLAYER_REGEN_ENABLED" then
		ns.SortButton.OnCombat(false)
	elseif event == "BAG_UPDATE_DELAYED" then
		ns.Sort.OnBagUpdateDelayed()
		ns.AutoSort.OnBagUpdateDelayed()
		ns.NewItems.Scan()
		ns.BagLive.OnBagUpdateDelayed()
	end
end)
