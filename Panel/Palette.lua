-- Palette: what's added from (the bag customizer, step 4b, 2026-12-16). Above the bag, as wide as
-- it, open with the bag panel (BagPanel.lua). A chip for each of Types not in the order yet (hidden once its first
-- rule has an entry: it shows in the list then), then Custom, always there. Three across.
-- A chip is a small row, as the list's (user, 2026-12-16): one icon, an item in the bag it would take, and its name;
-- dimmed when it would take nothing in the bag, as a row is when the bag holds none of its items. Neutral grey: it has
-- no colour until it has a place.
-- - Hover: what it would take marked in the bag (BagBorders.Mark), the rest faded; a tooltip as an entry's
--   (Tooltip.Entry), for what it would take.
-- - Drag onto the list (SortingView.HoldStart: shown as a row's drag is): between entries it goes in straight away;
--   onto an entry, Combine or Cancel. Custom opens the editor where it lands, its preview marked in the bag.
-- What a chip would take: adding it, the items whose deciding rule would be one of its (Takes).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Palette.lua"] = true -- see ns.FILES (Core.lua)
local Palette = {}
ns.Palette = Palette
local L, N = ns.L, ns.Noun
local Look = ns.Look

local COLS = 3
local CHIP_H, ICON = 24, 20
local GAP, PAD, HEAD = 4, 8, 26 -- between chips, round them, the title's band
local ABOVE = 6                   -- between the palette and the bag

local frame
local chips = {}
local pd -- the press on a chip that may become a drag (PressDrag.New, made with the frame)

local function Pressed()
	return pd ~= nil and pd.Pressed() ~= nil
end


local RuleKey = ns.Rules.RuleKey

-- What each chip would take, for chips' choices (Adding.TypeChoice): for each item in the bag, a level more
-- specific than the one deciding it now, not in the order, that is one of the chip's rules (Place.Explain): added,
-- that rule would decide it. Each chip on its own, as if only it were added. One Explain per item.
-- Per chip: items (item: the rule that would take it), n (different items), icon (the first one's item ID).
local function Takes(choices)
	local chipsOf = {}
	for c, choice in ipairs(choices) do
		for _, r in ipairs(choice.rules) do
			local k = RuleKey(r.kind, r.key)
			chipsOf[k] = chipsOf[k] or {}
			table.insert(chipsOf[k], c)
		end
	end
	local taken = {}
	for c = 1, #choices do
		taken[c] = { items = {}, ids = {}, n = 0 }
	end
	for _, item in ipairs((ns.BagView.LaidOut())) do
		local ok, levels, winner = ns.Safe(ns.Place.Explain, item)
		if ok and levels then
			for i = 1, winner - 1 do
				local l = levels[i]
				local k = l.applies and l.place == nil and RuleKey(l.kind, l.key)
				for _, c in ipairs(k and chipsOf[k] or {}) do
					local t = taken[c]
					if not t.items[item] then
						t.items[item] = k
						if not t.ids[item.itemID] then
							t.ids[item.itemID] = true
							t.n = t.n + 1
							t.icon = t.icon or item.itemID
						end
					end
				end
			end
		end
	end
	return taken
end

-- Chips -------------------------------------------------------------------------------------------------------

local HideTip = ns.Tooltip.Hide

-- The chip's tooltip: as an entry's, for what it would take; Custom says what it is.
local function ShowTip(c)
	if c.custom then
		GameTooltip:SetOwner(c, "ANCHOR_TOP")
		GameTooltip:SetText(L("CustomRule"), 1, 0.82, 0, 1, true)
		GameTooltip:AddLine("Items whose name or tooltip has the words you type.", 1, 1, 1, true)
		GameTooltip:AddLine("Drag onto " .. N("OrderPanel") .. ", then type what to look for.", 0.5, 0.5, 0.5, true)
		GameTooltip:Show()
		return
	end
	local parts = ns.Entries.EntryParts({ rules = c.choice.rules })
	local counts, seen = {}, {}
	for item, k in pairs(c.taken.items) do
		for p, part in ipairs(parts) do
			for _, r in ipairs(part.rules) do
				local id = p .. ":" .. tostring(item.itemID)
				if RuleKey(r.kind, r.key) == k and not seen[id] then
					seen[id] = true
					counts[p] = (counts[p] or 0) + 1
				end
			end
		end
	end
	ns.Tooltip.Entry(c, "ANCHOR_TOP", c.label:GetText(), parts, counts, c.taken.n,
		"Drag onto " .. N("OrderPanel") .. " to give it a place.")
end

local function Mark(c)
	local items = c and c.taken and c.taken.n > 0 and c.taken.items
	ns.BagBorders.Mark(items and function(item) return items[item] ~= nil end or nil)
end

local function Enter(c)
	if Pressed() then
		return
	end
	c.hovered = true
	ShowTip(c)
	Mark(c)
end

local function Leave(c)
	c.hovered = nil
	HideTip(c)
	if not Pressed() then
		Mark(nil)
	end
end

-- Pressing and dragging -------------------------------------------------------------------------------------------

-- Let go: after a drag, dropped where it is; a click does nothing.
local function Release(c, dragged)
	if not dragged then
		return
	end
	local t = ns.SortingView.HoldMove()
	Mark(nil)
	local Adding = ns.Adding
	if not t then
		ns.SortingView.HoldDone()
	elseif c.custom then
		ns.SortingView.HoldEnd(true)
		t.onClose = ns.SortingView.HoldDone
		ns.CustomEditor.Show(t)
	elseif t.type == "gap" then
		-- Between entries it goes straight in: its one choice needs no asking (as Types, user 2026-12-02).
		ns.SortingView.HoldDone()
		Adding.Add(t, c.choice)
	else
		ns.SortingView.HoldEnd(true)
		local head = "Combine " .. c.choice.label .. " into " .. ns.Entries.EntryLabel(t.row.entry) .. "?"
		ns.Menu.ShowChoices(head, {
			{ label = "Combine", run = function() Adding.Add(t, c.choice) end },
			{ label = "Cancel", run = function() end },
		}, ns.SortingView.HoldDone)
	end
end

-- The drag begins: the chip's copy follows the pointer (the bag panel's), its target shown as it moves.
local function Lift(c)
	HideTip(c)
	local id = c.taken and c.taken.icon
	ns.SortingView.HoldStart(id and C_Item.GetItemIconByID(id), c.label:GetText())
end

local function Down(c, button)
	if button ~= "LeftButton" or Pressed() or InCombatLockdown() or GetCursorInfo() or ns.Popup.IsOpen() then
		return
	end
	if ns.BagPanel.View() ~= "Order" then
		ns.BagPanel.ShowView("Order") -- picked up on Options or Load: back to the list to drop it
	end
	pd.Press(c)
end

local function Chip(i)
	local c = chips[i]
	if c then
		return c
	end
	c = CreateFrame("Button", nil, frame)
	c.paletteChip = true -- for Tests/setup_check.lua
	c:SetHeight(CHIP_H)
	Look.MakePlate(c)
	c.pic = c:CreateTexture(nil, "ARTWORK")
	c.pic:SetSize(ICON, ICON)
	c.pic:SetPoint("LEFT", 2, 0)
	c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	c.label:SetPoint("LEFT", 2 + ICON + 5, 0)
	c.label:SetPoint("RIGHT", -4, 0)
	c.label:SetJustifyH("LEFT")
	c.label:SetWordWrap(false)
	c:SetScript("OnEnter", Enter)
	c:SetScript("OnLeave", Leave)
	c:SetScript("OnMouseDown", Down)
	chips[i] = c
	return c
end

-- A chip as a dimmed row or a plain one: its icon, if it would take anything, and its name.
local function Draw(c)
	local dim = not c.custom and c.taken.n == 0
	c.dim = dim
	Look.PlateStyle(c, dim and "dim" or "normal", c.label)
	local id = c.taken and c.taken.icon
	c.pic:SetShown(id ~= nil)
	if id then
		c.pic:SetTexture(C_Item.GetItemIconByID(id))
	end
end

-- Showing ---------------------------------------------------------------------------------------------------------

local function Build()
	if frame then
		return
	end
	frame = CreateFrame("Frame", "DisorderItemManagerPalette", UIParent, "BackdropTemplate")
	Palette.frame = frame
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	Look.StylePanel(frame)
	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.title:SetPoint("TOPLEFT", PAD + 2, -PAD)
	frame.title:SetText(L("TypesStrip"))
	frame:Hide()
	pd = ns.PressDrag.New(frame, {
		start = Lift,
		move = function()
			ns.SortingView.HoldMove()
		end,
		release = Release,
	})
end

-- Its bottom on the bag's top, as wide as the bag, at the bag's scale; as tall as its chips need.
local function Place(rows)
	local bag = Look.Bag()
	if not (frame and bag) then
		return
	end
	frame:SetScale(bag:GetEffectiveScale() / UIParent:GetEffectiveScale())
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", bag, "TOPLEFT", 0, ABOVE)
	frame:SetPoint("BOTTOMRIGHT", bag, "TOPRIGHT", 0, ABOVE)
	frame:SetHeight(HEAD + rows * (CHIP_H + GAP) - GAP + PAD)
end

-- The chips again: Types not in the order yet, then Custom; what each would take; three across.
function Palette.Refresh()
	if not (frame and frame:IsShown()) then
		return
	end
	local Adding = ns.Adding
	local _, byRule = ns.Borders.Groups()
	local shown, choices = {}, {}
	for _, t in ipairs(Adding.TYPES) do
		if not byRule[RuleKey(t.rules[1].kind, t.rules[1].key)] then
			shown[#shown + 1] = t
			choices[#choices + 1] = Adding.TypeChoice(t, byRule)
		end
	end
	local taken = Takes(choices)
	local bag = Look.Bag()
	local width = bag and bag:GetWidth() or 400
	local cw = (width - PAD * 2 - GAP * (COLS - 1)) / COLS
	local n = #shown + 1
	for i = 1, n do
		local c = Chip(i)
		c.custom = i > #shown
		c.choice, c.taken = choices[i], taken[i]
		c.label:SetText(c.custom and L("CustomRule") or Adding.TypeLabel(shown[i]))
		Draw(c)
		local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
		c:SetWidth(cw)
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", PAD + col * (cw + GAP), -(HEAD + row * (CHIP_H + GAP)))
		c:Show()
	end
	for i = n + 1, #chips do
		chips[i]:Hide()
		chips[i].choice, chips[i].taken, chips[i].custom = nil, nil, nil
	end
	Place(math.ceil(n / COLS))
	for i = 1, n do
		if chips[i].hovered and not Pressed() then
			Mark(chips[i]) -- what it would take now
		end
	end
end

-- With the bag panel (BagPanel.lua): opened and closed with it. The panel's refresh fills it in.
function Palette.Open()
	Build()
	frame:Show()
end

function Palette.Close()
	if not frame then
		return
	end
	pd.Cancel()
	for _, c in ipairs(chips) do
		c.hovered = nil
	end
	ns.BagBorders.Mark(nil)
	frame:Hide()
end

-- Dimmed while the panel shows Options or Load: nothing drops there (step 5a, 2026-12-16).
function Palette.SetDimmed(on)
	if frame then
		frame:SetAlpha(on and 0.4 or 1)
	end
	Palette.dimmed = on and true or false
end

function Palette.IsOpen()
	return frame ~= nil and frame:IsShown()
end
