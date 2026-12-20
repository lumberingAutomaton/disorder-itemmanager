-- SortButton: the gear beside the bag's sort button, which opens the bag panel. The sort button is the game's own,
-- untouched: Blizzard's sort moves the items (filling the reagent and profession bags, which the addon never does),
-- and the bag still shows them in order. Its moves come back as one set, so the bag is laid out once after
-- (BagLive.lua).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/SortButton.lua"] = true -- see ns.FILES (Core.lua)
local SortButton = {}
ns.SortButton = SortButton
local N, L = ns.Noun, ns.L -- nouns in their colour, plain words (see Text.lua)

local gear -- made at login (SortButton.Setup)

-- The bag panel beside the bag, open or closed.
local function TogglePanel()
	if not InCombatLockdown() then -- it shows red: nothing opens in combat
		ns.BagPanel.Toggle()
	end
end

local function ShowTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip_SetTitle(GameTooltip, L("AddonName"))
	GameTooltip_AddNormalLine(GameTooltip, L("OrderPanel") .. " beside your bag: your order, options and profiles.")
	GameTooltip:Show()
end

-- In combat ----------------------------------------------------------------------------------
-- Nothing can move in combat and the panel doesn't open, so the gear shows red until it ends (a click that can't work
-- is answered where it was made, not in chat).

function SortButton.OnCombat(on)
	if not gear then
		return
	end
	if not gear.combatTint then
		local tint = gear:CreateTexture(nil, "OVERLAY", nil, 7)
		tint:SetAllPoints()
		tint:SetColorTexture(1, 0.1, 0.1, 0.45)
		gear.combatTint = tint
	end
	gear.combatTint:SetShown(on)
end

-- The gear -----------------------------------------------------------------------------------
-- A child of the sort button (so it shows and moves with it), its size, just left of it at the search box's right
-- end. Blizzard's button-style gear: people read a gear as "settings" (picked in game). The icon is 15 units (16 sat
-- half a pixel low), centred on the search bar's height (the sort button sits a little lower), re-measured when shown
-- and whenever Blizzard repositions the sort button.
local ICON = "Interface\\Buttons\\UI-OptionsButton"
local ICON_SIZE = 15
local GAP = 2 -- between the gear and the sort button

local function CreateGear()
	local sortButton = BagItemAutoSortButton
	if not sortButton or gear then
		return
	end
	local b = CreateFrame("Button", nil, sortButton)
	b:SetSize(sortButton:GetSize())
	b:SetPoint("RIGHT", sortButton, "LEFT", -GAP, 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(ICON_SIZE, ICON_SIZE)
	b.icon:SetTexture(ICON)
	local function Align()
		local search = BagItemSearchBox
		local searchY, sortY
		if search and search:IsVisible() then
			searchY = select(2, search:GetCenter()) -- GetCenter returns x, y; "a and f()" would keep only x
		end
		sortY = select(2, sortButton:GetCenter())
		b.icon:ClearAllPoints()
		b.icon:SetPoint("CENTER", b, "CENTER", 0, (searchY and sortY) and (searchY - sortY) or 0)
	end
	Align()
	b:SetScript("OnShow", function()
		Align()
		C_Timer.After(0, Align) -- again once the bag has finished laying itself out
	end)
	hooksecurefunc(sortButton, "SetPoint", function() C_Timer.After(0, Align) end)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnClick", TogglePanel)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", GameTooltip_Hide)
	gear = b
	SortButton.OnCombat(InCombatLockdown()) -- logged in during combat
	-- Its own click still sorts; after it, the bag is laid out as soon as the moves come (BagLive.lua).
	sortButton:HookScript("OnClick", function()
		ns.BagLive.Sorted()
	end)
end

-- At login: the gear beside the sort button (without one, /dim still opens the panel).
function SortButton.Setup()
	CreateGear()
end

-- The gear (for tests and outside tools); nil before login or without a sort button.
function SortButton.Gear()
	return gear
end
