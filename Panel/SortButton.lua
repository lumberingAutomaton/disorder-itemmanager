-- SortButton: the gear over the bag's sort button, which opens the Disorder window. Auto-sort is the only sort (the
-- redesign, step 2), so the sort button no longer sorts: the gear covers it, in its place, and its own click opens the
-- window too, so Blizzard's sort never runs from it. (The bag menu's Clean Up Bags is left alone, user 2026-12-02:
-- Blizzard's sort runs, and auto-sort puts the order back.) The progress sweep that ran over the gear and the backpack
-- button while a sort moved things went 2026-12-13 (user: vestigial; merges are a few moves).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/SortButton.lua"] = true -- see ns.FILES (Core.lua)
local SortButton = {}
ns.SortButton = SortButton
local N, L = ns.Noun, ns.L -- nouns in their colour, plain words (see Text.lua)

local gear -- made at login (SortButton.Setup)

-- Sort Order beside the bag, open or closed (the bag customizer, 2026-12-15; the window opens from its tabs).
local function OpenWindow()
	if not InCombatLockdown() then -- it shows red: nothing opens in combat
		ns.BagPanel.Toggle()
	end
end

local function ShowTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip_SetTitle(GameTooltip, L("AddonName"))
	GameTooltip_AddNormalLine(GameTooltip, L("OrderPanel") .. " beside your bag: your order, options and saves.")
	GameTooltip:Show()
end

-- In combat ----------------------------------------------------------------------------------
-- Nothing can move in combat and the window doesn't open, so the gear shows red until it ends (user, 2026-12-01:
-- answer a click that can't work where it was made, not in chat).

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
-- A child of the sort button (so it shows and moves with it), covering it, with the sort button's own art hidden.
-- Blizzard's button-style gear: people read a gear as "settings" (picked in game, 2026-11-24). The icon is 15 units,
-- centred on the search bar's height (the sort button sits a little lower), re-measured when shown and whenever
-- Blizzard repositions the sort button: when it sat left of the sort button, 15 looked right and 16 half a pixel low.
-- The size and place over the sort button are to be tuned in game.
local ICON = "Interface\\Buttons\\UI-OptionsButton"
local ICON_SIZE = 15

local function HideArt(button)
	for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = button[get] and button[get](button)
		if t then
			t:SetAlpha(0)
		end
	end
end

local function CreateGear()
	local sortButton = BagItemAutoSortButton
	if not sortButton or gear then
		return
	end
	HideArt(sortButton)
	local b = CreateFrame("Button", nil, sortButton)
	b:SetAllPoints(sortButton)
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
	b:SetScript("OnClick", OpenWindow)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", GameTooltip_Hide)
	gear = b
	SortButton.OnCombat(InCombatLockdown()) -- logged in during combat
end

-- The sort button's own click and tooltip, in case anything reaches it under the gear: the same as the gear's. We
-- replace its scripts, never C_Container.SortBags itself: replacing a Blizzard API function taints everything that
-- calls it.
local function TakeOverSortButton()
	local button = BagItemAutoSortButton
	if not button then
		return -- auto-sort and /dim still work
	end
	button:RegisterForClicks("LeftButtonUp")
	button:SetScript("OnClick", OpenWindow)
	button:SetScript("OnEnter", ShowTooltip)
end

-- At login: take over the sort button and put the gear over it.
function SortButton.Setup()
	TakeOverSortButton()
	CreateGear()
end
