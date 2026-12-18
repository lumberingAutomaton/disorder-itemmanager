-- Menu: the menu beside the pointer (a popup: Popup.lua), one choice per line, as wide as its longest choice needs (in
-- game: "Trade Goods/Metal & Stone" was cut off at a fixed 250), within MENU_MIN and MENU_MAX. Two uses: an item from
-- the bag let go on the list, its ways to be added (Carry.lua, Adding.Movers); and choices made elsewhere, each an
-- action (Combine or Cancel, an entry's right-click Split and Remove).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Adding/Menu.lua"] = true -- see ns.FILES (Core.lua)
local Menu = {}
ns.Menu = Menu

local MENU_MIN, MENU_MAX = 200, 460
local MENU_H = 24
local KIND = { item = "this item", custom = "custom", flag = "flag", subclass = "group/part", class = "group" }

local menu -- the frame, made the first time; menu.pending: { target, item } while it asks

local Trace = ns.Trace -- Core/Trace.lua

-- Closing (Popup.Close): hidden, and whoever opened it told, a choice made or not.
local function Closed()
	local onClose = menu.pending and menu.pending.target.onClose
	menu:Hide()
	menu.pending = nil
	if onClose then
		onClose()
	end
end

local function MenuButton(i)
	local b = menu.buttons[i]
	if b then
		return b
	end
	b = CreateFrame("Button", nil, menu)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(0.24, 0.2, 0.08, 1)
	b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
	b:GetHighlightTexture():SetVertexColor(1, 0.82, 0, 0.45)
	b.kind = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	b.kind:SetPoint("RIGHT", -8, 0)
	b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.label:SetPoint("LEFT", 8, 0)
	b.label:SetPoint("RIGHT", b.kind, "LEFT", -6, 0)
	b.label:SetJustifyH("LEFT")
	b.label:SetWordWrap(false)
	b:SetScript("OnClick", function(self, button)
		local pending = menu.pending
		if button ~= "LeftButton" or not pending then
			ns.Popup.Cancel()
			return
		end
		ns.Popup.Close()
		if self.rule.run then -- an action on an entry (its right-click menu), not something to add
			Trace("bag:", "chose", self.rule.label)
			self.rule.run()
			return
		end
		Trace("bag:", "added", ns.Rules.RuleKey(self.rule.kind, self.rule.key), pending.target.type,
			pending.target.at or pending.target.pos)
		ns.Adding.Add(pending.target, self.rule, pending.item)
	end)
	menu.buttons[i] = b
	return b
end

local function Build()
	menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	ns.Popup.Prepare(menu)
	menu.head = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	menu.head:SetJustifyH("LEFT")
	menu.head:SetWordWrap(false)
	menu.buttons = {}
	menu:Hide()
	Menu.frame = menu -- for Tests/setup_check.lua
end

-- The menu for a drop on target `t`: its choices, beside the pointer.
local function Show(t, opts, item)
	if not menu then
		Build()
	end
	-- As wide as its heading too (user, 2026-12-16: a combined entry's name ran past the menu's edge): measured
	-- free, then held inside the menu, cut short past its widest.
	menu.head:ClearAllPoints()
	menu.head:SetPoint("TOPLEFT", 10, -8)
	menu.head:SetText(t.head or (t.type == "onto" and "Add to this entry as:" or "New entry here, as:"))
	local y, need = -24, math.max(MENU_MIN, menu.head:GetStringWidth() + 20)
	menu.head:SetPoint("RIGHT", -10, 0)
	for k, rule in ipairs(opts) do
		local b = MenuButton(k)
		b.rule = rule
		b.label:SetText(rule.label or ns.Names.Rule(rule.kind, rule.key))
		b.kind:SetText(KIND[rule.kind] or "")
		need = math.max(need, b.label:GetStringWidth() + b.kind:GetStringWidth() + 40)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 6, y)
		b:Show()
		y = y - MENU_H - 2
	end
	local w = math.min(MENU_MAX, math.ceil(need))
	for k = 1, #opts do
		menu.buttons[k]:SetSize(w - 12, MENU_H)
	end
	for m = #opts + 1, #menu.buttons do
		menu.buttons[m]:Hide()
	end
	menu:SetSize(w, -y + 4)
	menu.pending = { target = t, item = item }
	ns.Popup.Open(menu, Closed)
	local names = {}
	for _, o in ipairs(opts) do
		names[#names + 1] = ns.Rules.RuleKey(o.kind, o.key)
	end
	Trace("bag:", "menu open", t.type, t.at or t.pos, table.concat(names, " "))
end

-- Choices made elsewhere (the Sorting view's combine and right-click, the palette's combine): each an action, headed
-- by `head`; onClose runs however it closes, a choice made or cancelled.
function Menu.ShowChoices(head, actions, onClose)
	if ns.Popup.IsOpen() then
		return
	end
	for _, a in ipairs(actions) do
		a.kind = "action"
	end
	Show({ type = "onto", head = head, onClose = onClose }, actions)
end

-- An item from the bag let go on the list (Carry.lua): the menu, its choices `opts` (Adding.Movers); onClose runs
-- however it closes. False if a popup is already open.
function Menu.OfferItem(t, item, opts, onClose)
	if ns.Popup.IsOpen() then
		return false
	end
	t.onClose = onClose
	Show(t, opts, item)
	return true
end
