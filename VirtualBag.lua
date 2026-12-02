-- VirtualBag: the Ordering section's Items box (docs/REDESIGN.md; "Your Bags" until 2026-12-02). Your normal
-- bags laid out the way the Ordering will sort them (Sort.Preview: the sort's own planner, nothing moves), each group a
-- tinted run of slots outlined on its outer edge: a colour per group, grey for an entry of a single item, sand for the
-- Empty Space and what isn't ordered yet, drawn a little inside its slots so it never touches the runs beside it. Drag an item onto the list: where the mouse rests a moment (a gap between
-- entries, or an entry), a small menu of zones opens right beside the pointer, one per way to add the item that would
-- move it, most specific first; release on one.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["VirtualBag.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local VB = {}
ns.VirtualBag = VB
local N, L = ns.Noun, ns.L

local COLS, SLOT, GAP, PAD = 10, 36, 3, 10 -- 36: near WoW's own bag buttons (user, 2026-12-01: 30 was small)
local ZONE_DELAY = 0.4 -- seconds the mouse rests on a spot before the zones open (user, 2026-12-01: 0.5 long, 0.3 short)
local DRAG_START = 5   -- pixels the mouse moves, pressed on an item, before it drags
-- The zones menu: one zone per line (user, 2026-12-01: like a context menu at the pointer), as wide as its longest
-- choice needs (in game: "Trade Goods/Metal & Stone" was cut off at a fixed 250), within these.
local ZONES_MIN, ZONES_MAX = 200, 460
local ZONE_H = 24
local REACH, INSET = 2, 1 -- the tint's reach into the gap past a slot; the Empty Space's inset (Refresh)
local EDGE_W = 2         -- an outline's thickness
local SAND = { 0.78, 0.66, 0.43 }
local GREY = { 0.72, 0.72, 0.72 }
local KIND = { item = "this item", flag = "flag", subclass = "group/part", class = "group" }

local panel, grid, ghost, zones
local slots = {}
local hot   -- the list entry under the mouse (its position): its run brightens
local drag  -- an item being dragged: { item, opts, x, y, started, target, since, armed, hot }

local function Trace(...)
	if ns.SortTrace then
		ns.SortTrace("bag:", ...)
	end
end

-- Colours ------------------------------------------------------------------------------------------------
-- A distinct colour per group, kept when it moves: each new group steps around the colour wheel by the golden
-- angle, skipping the sand and orange hues (the Empty Space's).

local function HSL(h, s, l)
	local c = (1 - math.abs(2 * l - 1)) * s
	local x = c * (1 - math.abs((h / 60) % 2 - 1))
	local m = l - c / 2
	local r, g, b
	if h < 60 then r, g, b = c, x, 0
	elseif h < 120 then r, g, b = x, c, 0
	elseif h < 180 then r, g, b = 0, c, x
	elseif h < 240 then r, g, b = 0, x, c
	elseif h < 300 then r, g, b = x, 0, c
	else r, g, b = c, 0, x end
	return { r + m, g + m, b + m }
end

local colours, colourCount = {}, 0
local function ColourFor(id)
	if not colours[id] then
		local h = (200 + colourCount * 137.508) % 360
		colourCount = colourCount + 1
		if h > 18 and h < 58 then
			h = (h + 45) % 360
		end
		colours[id] = HSL(h, 0.78, (h > 190 and h < 260) and 0.66 or 0.58)
	end
	return colours[id]
end

local function RuleKey(kind, key)
	return kind .. ":" .. tostring(key)
end

-- Groups -------------------------------------------------------------------------------------------------

-- The order's entries, and the entry (its position) holding each rule.
local function Groups()
	local entries, byRule = ns.Rules.CopyOrder(), {}
	for pos, e in ipairs(entries) do
		for _, r in ipairs(e.rules or {}) do
			byRule[RuleKey(r.kind, r.key)] = pos
		end
	end
	return entries, byRule
end

-- An item's group: the position of the entry that decides it, or "gap" (not ordered yet: it lives in the Empty
-- Space).
local function GroupOf(item, byRule)
	local levels, winner = ns.Rules.Explain(item)
	local w = levels[winner]
	return w.kind ~= "default" and byRule[RuleKey(w.kind, w.key)] or "gap"
end

local function Colour(g, entries)
	if g == "gap" then
		return SAND
	end
	local e = entries[g]
	if #e.rules == 1 and e.rules[1].kind == "item" then
		return GREY -- one item isn't a group (user, 2026-12-01)
	end
	return ColourFor(RuleKey(e.rules[1].kind, e.rules[1].key))
end

-- The ways to add an item that would move it: more specific than what decides it now, and not in the order yet
-- (user, 2026-12-01: a broader level can't move it, so offering one only confuses).
local function Movers(item)
	local levels, winner = ns.Rules.Explain(item)
	local out = {}
	for i = 1, winner - 1 do
		local l = levels[i]
		local echo = l.kind == "subclass" and ns.Settings.PartSameAsGroup(l.key) -- "Quest/Quest": the group again
		if l.applies and l.place == nil and l.kind ~= "default" and not echo then
			out[#out + 1] = { kind = l.kind, key = l.key }
		end
	end
	return out
end

-- Adding a rule where it was dropped: a new entry between entries (after `at` entries), or into an entry.
local function Add(target, rule, item)
	local list = ns.Rules.CopyOrder()
	if target.type == "gap" then
		table.insert(list, target.at + 1, { rules = { { kind = rule.kind, key = rule.key } } })
	elseif list[target.pos] and list[target.pos].rules then
		table.insert(list[target.pos].rules, { kind = rule.kind, key = rule.key })
	else
		return
	end
	if rule.kind == "item" then
		ns.Rules.RememberName(rule.key, item.name)
	end
	ns.Rules.SetOrder(list)
	ns.Order.Changed()
end

-- Slots --------------------------------------------------------------------------------------------------

local SlotEnter, SlotLeave, SlotDown

local function Slot(i)
	local s = slots[i]
	if s then
		return s
	end
	s = CreateFrame("Button", nil, grid)
	s:SetSize(SLOT, SLOT)
	local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
	s:SetPoint("TOPLEFT", col * (SLOT + GAP), -row * (SLOT + GAP))
	s.base = s:CreateTexture(nil, "BACKGROUND", nil, -1)
	s.base:SetAllPoints()
	s.base:SetColorTexture(0.11, 0.11, 0.13, 1)
	s.tint = s:CreateTexture(nil, "BACKGROUND") -- the group's tint, reaching into the gaps so a run reads as one (Refresh)
	s.icon = s:CreateTexture(nil, "ARTWORK")
	s.icon:SetPoint("TOPLEFT", 2, -2)
	s.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	s.count = s:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	s.count:SetPoint("BOTTOMRIGHT", -1, 2)
	-- The outline: top, right, bottom, left, at the tint's edge; shown where the next slot is another group (Refresh).
	s.edges = {}
	for k = 1, 4 do
		s.edges[k] = s:CreateTexture(nil, "OVERLAY")
	end
	s.edges[1]:SetHeight(EDGE_W)
	s.edges[2]:SetWidth(EDGE_W)
	s.edges[3]:SetHeight(EDGE_W)
	s.edges[4]:SetWidth(EDGE_W)
	s:SetScript("OnEnter", SlotEnter)
	s:SetScript("OnLeave", SlotLeave)
	s:SetScript("OnMouseDown", SlotDown)
	slots[i] = s
	return s
end

function VB.Refresh()
	if not panel or not panel:IsVisible() then
		return
	end
	local layout, n = ns.Sort.Preview()
	local entries, byRule = Groups()
	local g = {}
	for p = 1, n do
		g[p] = layout[p] and GroupOf(layout[p], byRule) or "gap"
	end
	local hotGroup = hot and (entries[hot] and entries[hot].divider and "gap" or hot)
	for p = 1, n do
		local s, item, grp = Slot(p), layout[p], g[p]
		s.item = item
		s:Show()
		s.icon:SetShown(item ~= nil)
		s.count:SetText("")
		if item then
			s.icon:SetTexture(C_Item.GetItemIconByID(item.itemID))
			if item.count and item.count > 1 then
				s.count:SetText(item.count)
			end
		end
		local c, bright = Colour(grp, entries), hotGroup ~= nil and grp == hotGroup
		local a = grp == "gap" and 0.10 or c == GREY and 0.08 or 0.24
		s.tint:SetColorTexture(c[1], c[2], c[3], bright and a * 2.2 or a)
		local col = (p - 1) % COLS
		local function Same(q)
			return q >= 1 and q <= n and g[q] == grp
		end
		local edge = { not Same(p - COLS), col == COLS - 1 or not Same(p + 1), not Same(p + COLS), col == 0 or not Same(p - 1) }
		-- How far the tint reaches past the slot on each side: into the gap (REACH), or for the Empty Space where the next
		-- slot is another group, held inside the slot (INSET) so a sand run never touches the runs beside it (user,
		-- 2026-12-02: hard to see).
		local out = {}
		for k = 1, 4 do
			out[k] = (grp == "gap" and edge[k]) and -INSET or REACH
		end
		local top, right, bottom, left = out[1], out[2], out[3], out[4]
		s.tint:ClearAllPoints()
		s.tint:SetPoint("TOPLEFT", -left, top)
		s.tint:SetPoint("BOTTOMRIGHT", right, -bottom)
		-- Where each outline piece ends. The tint's reach on that side, except at an inner corner of the Empty Space:
		-- there the run carries on along the edge and turns (the slot beside is sand, and so is the one diagonally
		-- beyond it), so the piece runs on across the gap to meet the turned piece, which is held INSET inside its own
		-- slot (in game, 2026-12-02: the corners were broken). Coloured runs reach far enough to meet already.
		local function SameAt(dr, dc)
			local c2 = col + dc
			return c2 >= 0 and c2 < COLS and Same(p + dr * COLS + dc)
		end
		local function End(reach, dr, dc)
			if grp == "gap" and SameAt(0, dc) and SameAt(dr, 0) == false and SameAt(dr, dc) then
				return GAP + INSET + EDGE_W -- an inner corner, sideways (dc) or up and down (dr)
			end
			return reach
		end
		local function EndV(reach, dr, dc)
			if grp == "gap" and SameAt(dr, 0) and SameAt(0, dc) == false and SameAt(dr, dc) then
				return GAP + INSET + EDGE_W
			end
			return reach
		end
		local e = s.edges
		e[1]:ClearAllPoints() -- top: its ends are left and right
		e[1]:SetPoint("TOPLEFT", -End(left, -1, -1), top)
		e[1]:SetPoint("TOPRIGHT", End(right, -1, 1), top)
		e[2]:ClearAllPoints() -- right: its ends are top and bottom
		e[2]:SetPoint("TOPRIGHT", right, EndV(top, -1, 1))
		e[2]:SetPoint("BOTTOMRIGHT", right, -EndV(bottom, 1, 1))
		e[3]:ClearAllPoints() -- bottom
		e[3]:SetPoint("BOTTOMLEFT", -End(left, 1, -1), -bottom)
		e[3]:SetPoint("BOTTOMRIGHT", End(right, 1, 1), -bottom)
		e[4]:ClearAllPoints() -- left
		e[4]:SetPoint("TOPLEFT", -left, EndV(top, -1, -1))
		e[4]:SetPoint("BOTTOMLEFT", -left, -EndV(bottom, 1, -1))
		for k = 1, 4 do
			e[k]:SetColorTexture(c[1], c[2], c[3], bright and 1 or 0.8)
			e[k]:SetShown(edge[k])
		end
	end
	for p = n + 1, #slots do
		slots[p]:Hide()
		slots[p].item = nil
	end
	grid:SetHeight(math.max(1, math.ceil(n / COLS)) * (SLOT + GAP))
end

-- The list's entry under the mouse (its position, or nil): its run brightens.
function VB.SetHot(position)
	if hot ~= position then
		hot = position
		VB.Refresh()
	end
end

function SlotEnter(self)
	if drag then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local item = self.item
	if not item then
		GameTooltip_SetTitle(GameTooltip, L("LootGap"))
		GameTooltip_AddNormalLine(GameTooltip, "Your empty slots, with whatever isn't ordered yet.")
		GameTooltip:Show()
		return
	end
	if item.link then
		GameTooltip:SetHyperlink(item.link)
	else
		GameTooltip_SetTitle(GameTooltip, item.name or ("item " .. item.itemID))
	end
	local levels, winner = ns.Rules.Explain(item)
	local w = levels[winner]
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	if w.kind == "default" then
		GameTooltip_AddNormalLine(GameTooltip, "Not ordered yet: it sits in the " .. L("LootGap") .. ".")
	else
		GameTooltip_AddNormalLine(GameTooltip, "Sorted by " .. ns.Order.RowLabel(w.kind, w.key) .. ".")
	end
	if #Movers(item) > 0 then
		GameTooltip_AddInstructionLine(GameTooltip, "Drag it onto the list to give it a place.")
	elseif w.kind == "item" then
		GameTooltip_AddInstructionLine(GameTooltip, "It has its own entry: move that in the list.")
	end
	GameTooltip:Show()
	ns.Order.HoverBagSlot(item.bag, item.slot) -- light up its entry
end

function SlotLeave()
	if drag then
		return
	end
	GameTooltip_Hide()
	ns.Order.HoverBagSlot(nil)
end

-- Dragging -----------------------------------------------------------------------------------------------

local function Ghost()
	if not ghost then
		ghost = CreateFrame("Frame", nil, UIParent)
		ghost:SetSize(30, 30)
		ghost:SetFrameStrata("TOOLTIP")
		ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
		ghost.icon:SetAllPoints()
		ghost:Hide()
	end
	return ghost
end

local function ZoneButton(i)
	local b = zones.buttons[i]
	if b then
		return b
	end
	b = CreateFrame("Button", nil, zones)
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
	zones.buttons[i] = b
	return b
end

local function ShowZones(t)
	if not zones then
		zones = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
		zones:SetFrameStrata("DIALOG")
		zones:SetClampedToScreen(true)
		zones:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		zones:SetBackdropColor(0.09, 0.08, 0.05, 1)
		zones:SetBackdropBorderColor(1, 0.82, 0, 1)
		zones.head = zones:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		zones.head:SetPoint("TOPLEFT", 10, -8)
		zones.buttons = {}
	end
	local opts = drag.opts
	zones.head:SetText(t.type == "onto" and "Add to this entry as:" or "New entry here, as:")
	local y, need = -24, ZONES_MIN
	for k, rule in ipairs(opts) do
		local b = ZoneButton(k)
		b.rule = rule
		b.label:SetText(ns.Settings.RuleLabel(rule.kind, rule.key))
		b.kind:SetText(KIND[rule.kind] or "")
		need = math.max(need, b.label:GetStringWidth() + b.kind:GetStringWidth() + 40)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 6, y)
		b:UnlockHighlight()
		b:Show()
		y = y - ZONE_H - 2
	end
	local w = math.min(ZONES_MAX, math.ceil(need))
	for k = 1, #opts do
		zones.buttons[k]:SetSize(w - 12, ZONE_H)
	end
	for m = #opts + 1, #zones.buttons do
		zones.buttons[m]:Hide()
	end
	zones:SetSize(w, -y + 4)
	-- Right beside the pointer, the first zone level with it: the most specific choice is one small move away.
	local x, cy = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	zones:ClearAllPoints()
	zones:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, cy / scale + 32)
	zones:Show()
	local names = {}
	for _, o in ipairs(opts) do
		names[#names + 1] = RuleKey(o.kind, o.key)
	end
	Trace("zones open", t.type, t.at or t.pos, table.concat(names, " "))
end

local function SameTarget(a, b)
	return a ~= nil and b ~= nil and a.type == b.type and a.at == b.at and a.pos == b.pos
end

local Drop

local function DragUpdate()
	if not IsMouseButtonDown("LeftButton") then
		Drop()
		return
	end
	local x, y = GetCursorPosition()
	if not drag.started then
		if math.abs(x - drag.x) + math.abs(y - drag.y) < DRAG_START then
			return
		end
		drag.started = true
		GameTooltip_Hide()
		local g = Ghost()
		g.icon:SetTexture(C_Item.GetItemIconByID(drag.item.itemID))
		g:Show()
		Trace("drag", drag.item.link or drag.item.itemID)
	end
	local scale = UIParent:GetEffectiveScale()
	ghost:ClearAllPoints()
	ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale + 18, y / scale - 18)
	-- Open zones stay while the mouse is on them, on the entry they belong to, or in the gap between: on the way down
	-- to them the mouse crosses the entry's lower part, which would otherwise count as between entries (in game,
	-- 2026-12-01). The zone under the mouse lights up.
	local open = zones and zones:IsShown()
	-- Only the menu itself: the pointer starts just left of it, so moving down the list moves on to the next spot.
	local onZones = open and zones:IsMouseOver(2, -2, 0, 2)
	local onEntry = open and drag.target and drag.target.type == "onto" and drag.target.row:IsMouseOver()
	if onZones or onEntry then
		drag.hot = nil
		for _, b in ipairs(zones.buttons) do
			if b:IsShown() and b:IsMouseOver() then
				drag.hot = b.rule
				b:LockHighlight()
			else
				b:UnlockHighlight()
			end
		end
		return
	end
	drag.hot = nil
	local t = ns.Order.TargetAt()
	if not SameTarget(t, drag.target) then
		drag.target, drag.since, drag.armed = t, GetTime(), false
		if zones then
			zones:Hide()
		end
	end
	local filled = t and math.min(1, (GetTime() - drag.since) / ZONE_DELAY) or 0
	ns.Order.ShowTarget(t, filled)
	if t and not drag.armed and filled >= 1 then
		drag.armed = true
		ShowZones(t)
	end
end

function Drop()
	panel:SetScript("OnUpdate", nil)
	local d = drag
	drag = nil
	if ghost then
		ghost:Hide()
	end
	if zones then
		zones:Hide()
	end
	ns.Order.ShowTarget(nil)
	if not d.started then
		return
	end
	if d.hot and d.target then
		Trace("added", RuleKey(d.hot.kind, d.hot.key), d.target.type, d.target.at or d.target.pos)
		Add(d.target, d.hot, d.item)
	else
		Trace(d.armed and "dropped: no zone chosen" or "dropped before the zones opened")
	end
end

function SlotDown(self, button)
	if button ~= "LeftButton" or not self.item or drag or InCombatLockdown() then
		return
	end
	local opts = Movers(self.item)
	if #opts == 0 then
		return -- nothing to add would move it
	end
	local x, y = GetCursorPosition()
	drag = { item = self.item, opts = opts, x = x, y = y }
	panel:SetScript("OnUpdate", DragUpdate)
end

-- Building -----------------------------------------------------------------------------------------------

-- Into the Ordering page: a box `width` wide, `x` from the page's left edge, the page's full height. The same
-- kind of box as Sort Order (Settings.UI.Box).
function VB.Build(page, x, width)
	panel = ns.Settings.UI.Box(page, L("VirtualBag"))
	panel:SetPoint("TOPLEFT", page, "TOPLEFT", x, 0)
	panel:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, 0) -- same x as the top: anchors that agree
	panel:SetWidth(width)
	-- One anchor and a width (a second anchor at another height would stretch it).
	local help = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	help:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -8)
	help:SetWidth(width - PAD * 2)
	help:SetJustifyH("LEFT")
	help:SetText("Hover an item to see what sorts it.\n"
		.. "Drag an item onto " .. N("OrderList") .. " to give it a place.\n"
		.. "Drop it between entries to add it, or onto one to combine.")
	grid = CreateFrame("Frame", nil, panel)
	grid:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 2, -12)
	grid:SetSize(COLS * (SLOT + GAP), SLOT)
	panel:SetScript("OnShow", VB.Refresh)
end
