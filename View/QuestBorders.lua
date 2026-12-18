-- QuestBorders: hiding the game's quest borders (Options, user 2026-12-12; off unless turned on, Display.HideGameQuest).
-- The game puts a gold border on items it calls quest items (IconQuestTexture, set by each button's UpdateQuestItem
-- when the bag updates) and a "!" on items that start a quest. This hides the gold border; the "!" stays. Quest items
-- get Disorder's gold from the category borders instead (View/Borders/), not from a border of their own.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/QuestBorders.lua"] = true -- see ns.FILES (Core.lua)
local QuestBorders = {}
ns.QuestBorders = QuestBorders

-- One button, after the game has set its own quest texture (or at any time: it reads the slot again).
local function Decorate(b, isQuestItem, questID, isActive)
	if isQuestItem == nil then
		local q = C_Container.GetContainerItemQuestInfo(b:GetBagID(), b:GetID())
		isQuestItem, questID, isActive = q and q.isQuestItem, q and q.questID, q and q.isActive
	end
	local theirs = b.IconQuestTexture
	if not theirs or (questID and not isActive) then
		return -- the "!" stays
	end
	if ns.Display.HideGameQuest() then
		theirs:Hide()
	elseif questID or isQuestItem then
		theirs:Show() -- switched back on: the texture the game last set is still there
	end
end

local function SafeDecorate(b, ...)
	ns.Safe(Decorate, b, ...)
end

-- Every shown button of the Combined Backpack again: after a layout, and when the switch changes.
local hookedButtons = {} -- pooled buttons, a few hundred at most
function QuestBorders.Refresh()
	local frame = ContainerFrameCombinedBags
	local items = frame and frame.Items
	for _, b in ipairs(type(items) == "table" and items or {}) do
		-- A button made before Setup hooked the mixin has the game's method without our hook.
		if b.UpdateQuestItem and not hookedButtons[b] and ContainerFrameItemButtonMixin
			and b.UpdateQuestItem ~= ContainerFrameItemButtonMixin.UpdateQuestItem then
			hooksecurefunc(b, "UpdateQuestItem", SafeDecorate)
		end
		hookedButtons[b] = true
		if b:IsShown() then
			SafeDecorate(b)
		end
	end
end

-- At login (BagView.Setup): buttons copy the mixin's methods when they're made (the first open), so this reaches every
-- one made after.
function QuestBorders.Setup()
	if ContainerFrameItemButtonMixin and ContainerFrameItemButtonMixin.UpdateQuestItem then
		hooksecurefunc(ContainerFrameItemButtonMixin, "UpdateQuestItem", SafeDecorate)
	end
end
