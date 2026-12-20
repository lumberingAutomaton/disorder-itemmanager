-- NewItems: what arrived in the bags glows until pointed at (the settings' new item highlight: Display.NewItemGlow).
--
-- What's new is a slot newly taken by an item whose count in the bags went up: loot, a purchase, the bank, mail, a
-- trade, a craft. A stack that only grew isn't new, and nothing split, moved or merged within the bags is (its count doesn't go
-- up). What the bags hold at login, and what a bag put in brings, isn't new either. What arrives while the glow is
-- switched off isn't kept.
--
-- The glow is the game's own, on the item's button (its new-item texture and animations), so it goes wherever the bag
-- lays the button out. While the game's glow is hidden (Display.HideGameNew) each button shows the addon's or nothing;
-- otherwise the game's is left alone. The game redraws its glow when it updates the bag, so every redraw of its is
-- followed by ours (the hooks in Setup).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["View/NewItems.lua"] = true -- see ns.FILES (Core.lua)
local NewItems = {}
ns.NewItems = NewItems

local LAST_BAG = 4 -- the backpack and the four bag slots

local held -- bag*1000+slot -> itemID, as last read (nil: no baseline yet)
local sizes -- bag -> its slot count, as last read
local counts -- itemID -> how many the bags held
local marked = {} -- bag*1000+slot -> itemID: new, not pointed at yet

local function Key(bag, slot)
	return bag * 1000 + slot
end

local function Read()
	local now, size, total = {}, {}, {}
	for bag = 0, LAST_BAG do
		local n = C_Container.GetContainerNumSlots(bag) or 0
		size[bag] = n
		for slot = 1, n do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local id = info and info.itemID
			if id then
				now[Key(bag, slot)] = id
				total[id] = (total[id] or 0) + (info.stackCount or 1)
			end
		end
	end
	return now, size, total
end

-- The bags settled after a change (Core.lua), or tracking starts (PLAYER_ENTERING_WORLD): marks what's new.
function NewItems.Scan()
	local now, size, total = Read()
	local resized = false -- a bag put in or taken out: its items aren't new
	for bag, n in pairs(size) do
		resized = resized or (sizes and sizes[bag] ~= n)
	end
	if held and not resized and ns.Display.NewItemGlow() then
		for key, id in pairs(now) do
			if held[key] ~= id and (total[id] or 0) > (counts[id] or 0) then
				marked[key] = id
			end
		end
	end
	for key, id in pairs(marked) do
		if now[key] ~= id then
			marked[key] = nil -- used up, sold, moved away
		end
	end
	held, sizes, counts = now, size, total
	NewItems.Refresh()
end

-- Is the item in this slot new (for tests and outside tools)?
function NewItems.IsNew(bag, slot)
	return marked[Key(bag, slot)] ~= nil
end

local function GlowOff(b)
	b.DisorderGlow = nil
	b.NewItemTexture:Hide()
	if b.flashAnim then
		b.flashAnim:Stop()
	end
	if b.newitemglowAnim then
		b.newitemglowAnim:Stop()
	end
end

-- One button as the settings say: the addon's glow, none, or (the game's not hidden) the game's own.
local function Apply(b)
	local glow = b.NewItemTexture
	if not glow then
		return
	end
	if not ns.Display.HideGameNew() then
		if b.DisorderGlow then
			GlowOff(b) -- ours put out: the game shows its own again when it next updates
		end
		return
	end
	local bag, slot = b:GetBagID(), b:GetID()
	if not (ns.Display.NewItemGlow() and marked[Key(bag, slot)]) then
		GlowOff(b)
		return
	end
	b.DisorderGlow = true
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local byQuality = NEW_ITEM_ATLAS_BY_QUALITY
	glow:SetAtlas(byQuality and info and byQuality[info.quality] or "bags-glow-white")
	glow:Show()
	if b.flashAnim and not b.flashAnim:IsPlaying() then
		b.flashAnim:Play()
	end
	if b.newitemglowAnim and not b.newitemglowAnim:IsPlaying() then
		b.newitemglowAnim:Play()
	end
end

-- Pointed at: no longer new.
local function Seen(b)
	local key = Key(b:GetBagID(), b:GetID())
	if marked[key] then
		marked[key] = nil
		Apply(b)
	end
end

local hooked = {} -- pooled buttons, a few hundred at most
local function Hook(b)
	if hooked[b] then
		return
	end
	hooked[b] = true
	if b.HookScript then
		b:HookScript("OnEnter", function(self)
			ns.Safe(Seen, self)
		end)
	end
	-- A button made before Setup hooked the mixin has the game's method without our hook.
	if b.UpdateNewItem and ContainerFrameItemButtonMixin
		and b.UpdateNewItem ~= ContainerFrameItemButtonMixin.UpdateNewItem then
		hooksecurefunc(b, "UpdateNewItem", function(self)
			ns.Safe(Apply, self)
		end)
	end
end

-- Every button of the open Combined Backpack again: after a layout, a scan, and when a setting changes.
function NewItems.Refresh()
	local frame = ContainerFrameCombinedBags
	local items = frame and frame.Items
	for _, b in ipairs(type(items) == "table" and items or {}) do
		Hook(b)
		ns.Safe(Apply, b)
	end
end

-- At login (BagView.Setup): after the game redraws its glow, ours. Buttons copy the mixin's methods when they're made,
-- so hooking it reaches every one made after; the bag's whole update is hooked too, whatever does the redrawing.
function NewItems.Setup()
	if ContainerFrameItemButtonMixin and ContainerFrameItemButtonMixin.UpdateNewItem then
		hooksecurefunc(ContainerFrameItemButtonMixin, "UpdateNewItem", function(self)
			ns.Safe(Apply, self)
		end)
	end
	local frame = ContainerFrameCombinedBags
	if frame and frame.UpdateItems then
		hooksecurefunc(frame, "UpdateItems", function()
			ns.Safe(NewItems.Refresh)
		end)
	end
end
