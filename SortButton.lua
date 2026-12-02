-- SortButton: the gear over the bag's sort button, which opens the Disorder window, and the progress sweep while a
-- sort runs. Auto-sort is the only sort (the redesign, step 2), so the sort button no longer sorts: the gear covers
-- it, in its place, and its own click opens the window too, so Blizzard's sort never runs from it. (The bag menu's
-- Clean Up Bags is left alone, user 2026-12-02: Blizzard's sort runs, and auto-sort puts the order back.)

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["SortButton.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local SortButton = {}
ns.SortButton = SortButton
local N, L = ns.Noun, ns.L -- nouns in their colour, plain words (see Text.lua)

local gear -- made at login (SortButton.Setup)

local function OpenWindow()
	if not InCombatLockdown() then -- it shows red: the window doesn't open in combat
		ns.Settings.OpenDefault() -- the window at Ordering
	end
end

local function ShowTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip_SetTitle(GameTooltip, L("AddonName") .. " settings")
	GameTooltip_AddNormalLine(GameTooltip, N("OrderSection") .. " and the other settings.")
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

-- Progress sweep -----------------------------------------------------------------------------
-- While a sort moves things, a cooldown sweep (the GCD clock) runs over the gear and the backpack button in the bag
-- bar, so you can see it working with the bags open or closed.
-- It shows real progress (swaps done out of swaps known) but moves smoothly: after each swap it
-- glides toward the next swap's mark at the pace swaps have been arriving in this sort, and waits
-- at that mark if the next swap is late. If it falls behind the work done, it catches up quickly.
-- So it's never more than one swap ahead of the sort, never goes backwards, holds short of full
-- until the sort really ends, then finishes with the cooldown "bling".
-- (Time estimates made it finish early then start again, or crawl; plain steps looked broken.)
-- Sorts that move nothing never show it.

local MAX_SHOWN = 0.95  -- held here until the sort actually finishes
local FROZEN = 100000   -- a cooldown this long stands still; the glide below moves it each frame
local CATCH_UP = 0.15   -- seconds to close the gap when the sweep is behind the work done

local sweeps
local shown              -- fraction shown now; nil when no sort is showing
local floorF, capF = 0, 0 -- done/total, and the next swap's mark (never glide past it)
local pace = 0            -- fraction per second, from the time between swaps
local catchUp = 0         -- fraction per second to close a gap behind the work done in CATCH_UP
local swapInterval = 0.3  -- seconds between swaps, learned as sorts run
local lastDone, lastReport = 0, 0

local function Sweeps()
	if not sweeps then
		sweeps = {}
		for _, parent in ipairs({ gear or false, MainMenuBarBackpackButton or false }) do
			if parent then
				local cd = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
				cd:SetAllPoints(parent)
				cd:SetHideCountdownNumbers(true)
				cd:SetDrawEdge(true)
				cd:SetDrawBling(true)
				sweeps[#sweeps + 1] = cd
			end
		end
	end
	return sweeps
end

local function Draw(fraction)
	local now = GetTime()
	for _, cd in ipairs(Sweeps()) do
		cd:SetCooldown(now - fraction * FROZEN, FROZEN)
	end
end

local glider = CreateFrame("Frame")
glider:Hide()
glider:SetScript("OnUpdate", function(self, elapsed)
	if not shown then
		self:Hide()
		return
	end
	if shown < floorF then
		shown = math.min(floorF, shown + math.max(catchUp, pace) * elapsed)
	elseif shown < capF then
		shown = math.min(capF, shown + pace * elapsed)
	end
	Draw(shown)
end)

function ns.OnSortProgress(done, total)
	local now = GetTime()
	if not shown then
		shown, lastDone, lastReport = 0, 0, now
	end
	if done > lastDone then
		local per = (now - lastReport) / (done - lastDone)
		if per > 0 then
			swapInterval = swapInterval * 0.6 + per * 0.4
		end
		lastDone, lastReport = done, now
	end
	floorF = math.min(total > 0 and done / total or 0, MAX_SHOWN)
	capF = done < total and math.min((done + 1) / total, MAX_SHOWN) or MAX_SHOWN
	pace = total > 0 and (1 / total) / math.max(swapInterval, 0.02) or 0
	catchUp = math.max(0, floorF - shown) / CATCH_UP -- a straight line, closing the gap in CATCH_UP
	glider:Show()
end

function ns.OnSortFinished(success)
	glider:Hide()
	if shown then
		local now = GetTime()
		for _, cd in ipairs(Sweeps()) do
			if success then
				-- Run the rest out in 0.15s, so the cooldown's finishing bling plays.
				local duration = 0.15 / (1 - shown)
				cd:SetCooldown(now - shown * duration, duration)
			else
				cd:Clear()
			end
		end
	end
	shown = nil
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
