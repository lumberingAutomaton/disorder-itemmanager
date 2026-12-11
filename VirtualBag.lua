-- VirtualBag: the Ordering section's Items box (docs/REDESIGN.md; "Your Bags" until 2026-12-02). Your normal
-- bags laid out the way the Ordering will sort them (Sort.Preview: the sort's own planner, nothing moves), each group a
-- tinted run of slots outlined on its outer edge: a colour per group, grey for an entry of a single item, sand for
-- Free Space and what isn't ordered yet, drawn a little inside its slots so it never touches the runs beside it.
-- Under the grid, Types: text chips for common kinds of item, each hidden once it has an entry (user, 2026-12-02).
-- Drag an item or a chip onto Sort Order: while dragging, Sort Order shows where it would land; letting go there opens
-- a menu beside the pointer of the ways to add it that would move it (a type: one, itself), most specific first, and a
-- click on one adds it (user, 2026-12-02: drop, then choose; it replaced zones that opened after a rest mid-drag).
-- The Custom chip, last in Types and always there, opens the Custom editor where it lands instead (2026-12-04).

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["VirtualBag.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local VB = {}
ns.VirtualBag = VB
local N, L = ns.Noun, ns.L

-- The Combined Backpack's own size (user, 2026-12-03: 1:1 with the real bag): 37-pixel buttons, 5 apart, 10 across.
local COLS, SLOT, GAP, PAD = 10, 37, 5, 10
local DRAG_START = 5   -- pixels the mouse moves, pressed on an item, before it drags
-- The menu after a drop: one choice per line (user, 2026-12-01: like a context menu at the pointer), as wide as its
-- longest choice needs (in game: "Trade Goods/Metal & Stone" was cut off at a fixed 250), within these.
local MENU_MIN, MENU_MAX = 200, 460
local MENU_H = 24
-- The tint reaches REACH into the gap toward a slot of its own group (the two meet, so a run reads as one) and EDGE_W
-- toward another group, where its outline sits just outside the icons: two groups' outlines in one 5-pixel gap keep a
-- pixel between them. The Empty Space's outline is the same (user, 2026-12-03: that pixel is all the space it needs;
-- it was held inside its slots).
local REACH = 3
-- An empty slot shows its bag's icon as the real bag draws it (user, 2026-12-03, read off a real empty slot with a
-- /run): greyed, this colour, at half alpha. EMPTY_SLOT when there's no icon.
local EMPTY_SLOT = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local EMPTY_COLOUR, EMPTY_ALPHA = { 0.647, 0.580, 0.498, 0.498 }, 0.498
local EDGE_W = 2         -- an outline's thickness
local GOLD = { 1, 0.82, 0 } -- lit: a hovered entry's items, the Custom editor's preview
local LOCK_RED = { 0.85, 0.3, 0.3 } -- a locked item (user, 2026-12-04: softer than at first, "GREAT, but super red")

-- An outline round one slot: four bars EDGE_W thick, their outer edge `out` pixels outside the slot (0: just inside its
-- edge). Shown and hidden as one.
local function Ring(s, sublevel, out, c)
	local ring = {}
	for k = 1, 4 do
		local t = s:CreateTexture(nil, "OVERLAY", nil, sublevel)
		t:SetColorTexture(c[1], c[2], c[3], 1)
		t:Hide()
		ring[k] = t
	end
	ring[1]:SetPoint("TOPLEFT", -out, out)
	ring[1]:SetPoint("TOPRIGHT", out, out)
	ring[1]:SetHeight(EDGE_W)
	ring[2]:SetPoint("TOPRIGHT", out, out)
	ring[2]:SetPoint("BOTTOMRIGHT", out, -out)
	ring[2]:SetWidth(EDGE_W)
	ring[3]:SetPoint("BOTTOMLEFT", -out, -out)
	ring[3]:SetPoint("BOTTOMRIGHT", out, -out)
	ring[3]:SetHeight(EDGE_W)
	ring[4]:SetPoint("TOPLEFT", -out, out)
	ring[4]:SetPoint("BOTTOMLEFT", -out, -out)
	ring[4]:SetWidth(EDGE_W)
	return ring
end

local function ShowRing(ring, on)
	for k = 1, 4 do
		ring[k]:SetShown(on)
	end
end
local SAND = { 0.78, 0.66, 0.43 }
local GREY = { 0.72, 0.72, 0.72 }
local KIND = { item = "this item", custom = "custom", flag = "flag", subclass = "group/part", class = "group" }
local TYPES_GAP = 14 -- above the Types heading
local CHIP_H, CHIP_PAD, CHIP_GAP = 22, 8, 6 -- a Types chip's height, its text's inset, the space between chips
local GRIP_W = 10 -- the grip dots at a chip's left, with their space before the text

-- Types: common kinds of item, in the order a list usually starts with (REDESIGN.md's starter list, user 2026-12-02).
-- Each is the rules one entry for it holds (Quest Items: the quest flag and the Quest group, as an entry made any
-- other way would hold them); it shows as a chip named like that entry.
local TYPES = {
	{ rules = { { kind = "item", key = 6948 } } },                                -- Hearthstone
	{ rules = { { kind = "flag", key = "quest" }, { kind = "class", key = 12 } } }, -- Quest Items
	{ rules = { { kind = "subclass", key = "0:1" } } },                            -- Consumable/Potions
	{ rules = { { kind = "subclass", key = "0:5" } } },                            -- Consumable/Food & Drink
	{ rules = { { kind = "subclass", key = "0:7" } } },                            -- Consumable/Bandages
	{ rules = { { kind = "class", key = 0 } } },                                   -- Consumable
	{ rules = { { kind = "flag", key = "unboundGear" } } },                        -- BoE Gear
	{ rules = { { kind = "flag", key = "equipmentSet" } } },                       -- Equipment Set
	{ rules = { { kind = "class", key = 2 } } },                                   -- Weapon
	{ rules = { { kind = "class", key = 4 } } },                                   -- Armor
	{ rules = { { kind = "class", key = 7 } } },                                   -- Trade Goods
	{ rules = { { kind = "class", key = 9 } } },                                   -- Recipe
	{ rules = { { kind = "class", key = 15 } } },                                  -- Miscellaneous
	{ rules = { { kind = "flag", key = "gray" } } },                               -- Gray Quality
}

local panel, grid, ghost, menu, catcher, editor
local previewKey -- the Custom being typed in the editor: Items marks what it matches
local slots = {}
local typesHead, typesBox -- the Types heading and the frame its chips flow in
local chips = {}
local hot   -- the list entry under the mouse (its position): its run is lit
local drag  -- an item or a type being dragged: { item or type, opts, icon or label, what, x, y, started }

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

-- How strong a run's tint is: faint for sand and grey, stronger for a group's colour.
local function TintAlpha(c)
	return c == SAND and 0.10 or c == GREY and 0.08 or 0.24
end
VB.ColourFor, VB.TintAlpha, VB.SAND, VB.GREY = ColourFor, TintAlpha, SAND, GREY -- for Profession Bags (HoldOut.lua)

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

-- Adding a choice where it was dropped: a new entry between entries (after `at` entries), or into an entry. A choice is
-- one rule, or for a type the rules its entry holds (`rules`). A choice that `moves` is an entry dragged onto another
-- (combining, user 2026-12-03): its rules leave their own entry, in the same change.
-- The order with the choice added (nil if the target can't take it); Add writes it, the Custom editor's preview tries it.
local function WithAdded(target, choice)
	local list = ns.Rules.CopyOrder()
	local rules = {}
	for _, r in ipairs(choice.rules or { choice }) do
		rules[#rules + 1] = { kind = r.kind, key = r.key }
	end
	local into = target.type == "onto" and list[target.pos]
	if target.type ~= "gap" and not (into and into.rules) then
		return nil
	end
	if choice.moves then
		local moving = {}
		for _, r in ipairs(rules) do
			moving[RuleKey(r.kind, r.key)] = true
		end
		for n = #list, 1, -1 do
			local e = list[n]
			if e ~= into and e.rules then
				for k = #e.rules, 1, -1 do
					if moving[RuleKey(e.rules[k].kind, e.rules[k].key)] then
						table.remove(e.rules, k)
					end
				end
				if #e.rules == 0 then
					table.remove(list, n)
				end
			end
		end
	end
	if into then
		for _, r in ipairs(rules) do
			table.insert(into.rules, r)
		end
	else
		table.insert(list, target.at + 1, { rules = rules })
	end
	return list
end

local function Add(target, choice, item)
	local list = WithAdded(target, choice)
	if not list then
		return
	end
	if choice.kind == "item" and item then
		ns.Rules.RememberName(choice.key, item.name)
	end
	ns.Rules.SetOrder(list)
	ns.Order.Changed()
end

-- Slots --------------------------------------------------------------------------------------------------

local SlotEnter, SlotLeave, SlotDown

-- Slot i of a grid of slots (Items', or Profession Bags' in HoldOut.lua with its own handlers), made the first time
-- it's asked for.
local function GridSlot(pool, parent, i, enter, leave, down)
	local s = pool[i]
	if s then
		return s
	end
	s = CreateFrame("Button", nil, parent)
	s:SetSize(SLOT, SLOT) -- placed by Refresh
	s.base = s:CreateTexture(nil, "BACKGROUND", nil, -1)
	s.base:SetAllPoints()
	s.base:SetTexture(EMPTY_SLOT) -- until Refresh shows the bag's icon
	s.tint = s:CreateTexture(nil, "BACKGROUND") -- the group's tint, reaching into the gaps so a run reads as one (Refresh)
	-- As the real bag's buttons (user, 2026-12-03): the icon fills the slot, the count in its number font and place.
	s.icon = s:CreateTexture(nil, "ARTWORK")
	s.icon:SetAllPoints()
	s.count = s:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	s.count:SetPoint("BOTTOMRIGHT", -5, 2)
	-- An item the game has locked (in use, being moved, held by a trade or the mail): red over the slot (user, 2026-12-03,
	-- for everyone; it was the debug addon's, on the real bags), and a red outline just inside its edge (user, 2026-12-04).
	s.lock = s:CreateTexture(nil, "OVERLAY", nil, 2)
	s.lock:SetAllPoints()
	s.lock:SetColorTexture(LOCK_RED[1], LOCK_RED[2], LOCK_RED[3], 0.3)
	s.lock:Hide()
	s.lockRing = Ring(s, 4, 0, LOCK_RED)
	-- Lit (user, 2026-12-04, for a hovered entry's items and the Custom editor's preview): a see-through gold over the
	-- slot; a brighter tint was too hard to see.
	s.mark = s:CreateTexture(nil, "OVERLAY", nil, 3)
	s.mark:SetAllPoints()
	s.mark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
	s.mark:Hide()
	-- A lit item on its own (the preview's matches are scattered) gets a gold outline where a run's would be; a hovered
	-- entry's run gets its run outline in gold instead (Paint).
	s.markRing = Ring(s, 5, EDGE_W, GOLD)
	-- The outline: top, right, bottom, left, at the tint's edge; shown where the next slot is another group (Refresh).
	s.edges = {}
	for k = 1, 4 do
		s.edges[k] = s:CreateTexture(nil, "OVERLAY")
	end
	s.edges[1]:SetHeight(EDGE_W)
	s.edges[2]:SetWidth(EDGE_W)
	s.edges[3]:SetHeight(EDGE_W)
	s.edges[4]:SetWidth(EDGE_W)
	s:SetScript("OnEnter", enter or SlotEnter)
	s:SetScript("OnLeave", leave or SlotLeave)
	s:SetScript("OnMouseDown", down or SlotDown)
	pool[i] = s
	return s
end

local function Slot(i)
	return GridSlot(slots, grid, i)
end
VB.NewSlot = GridSlot
VB.SLOT, VB.GAP, VB.COLS = SLOT, GAP, COLS

-- Lay out and draw slots 1..n of a grid, COLS across, after `lead` empty cells. cells[p]: { item, group (a run is
-- neighbours with the same group), colour, alpha (its tint's), bright (its run lit: gold over it), bagIcon (an empty
-- slot's art) }.
-- slotOf(p) gives slot p. Shared with Profession Bags (HoldOut.lua).
local function Paint(slotOf, n, cells, lead)
	for p = 1, n do
		local s, d = slotOf(p), cells[p]
		local item, grp, c, bright = d.item, d.group, d.colour, d.bright
		local cell = p + lead - 1
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", (cell % COLS) * (SLOT + GAP), -math.floor(cell / COLS) * (SLOT + GAP))
		s.item = item
		local bagIcon = d.bagIcon
		s.base:SetTexture(bagIcon or EMPTY_SLOT)
		s.base:SetDesaturated(bagIcon ~= nil)
		if bagIcon then
			s.base:SetVertexColor(unpack(EMPTY_COLOUR))
		else
			s.base:SetVertexColor(1, 1, 1, 1)
		end
		s.base:SetAlpha(bagIcon and EMPTY_ALPHA or 1)
		s:Show()
		s.icon:SetShown(item ~= nil)
		local locked = item ~= nil and item.isLocked == true
		s.lock:SetShown(locked)
		ShowRing(s.lockRing, locked)
		ShowRing(s.markRing, false)
		s.count:SetText("")
		if item then
			s.icon:SetTexture(C_Item.GetItemIconByID(item.itemID))
			if item.count and item.count > 1 then
				s.count:SetText(item.count)
			end
		end
		s.mark:SetShown(bright == true)
		s.tint:SetColorTexture(c[1], c[2], c[3], d.alpha)
		local col = cell % COLS
		local function Same(q)
			return q >= 1 and q <= n and cells[q].group == grp
		end
		local edge = { not Same(p - COLS), col == COLS - 1 or not Same(p + 1), not Same(p + COLS), col == 0 or not Same(p - 1) }
		-- How far the tint reaches past the slot on each side: into the gap toward its own group (REACH), or toward
		-- another group just the outline's width (EDGE_W).
		local out = {}
		for k = 1, 4 do
			out[k] = edge[k] and EDGE_W or REACH
		end
		local top, right, bottom, left = out[1], out[2], out[3], out[4]
		s.tint:ClearAllPoints()
		s.tint:SetPoint("TOPLEFT", -left, top)
		s.tint:SetPoint("BOTTOMRIGHT", right, -bottom)
		-- Where each outline piece ends. The tint's reach on that side, except at an inner corner: there the run carries
		-- on along the edge and turns (the slot beside is the same group, and so is the one diagonally beyond it), so the
		-- piece runs on across the gap to meet the turned piece (in game, 2026-12-02 and 12-03: broken corners).
		local function SameAt(dr, dc)
			local c2 = col + dc
			return c2 >= 0 and c2 < COLS and Same(p + dr * COLS + dc)
		end
		local function End(reach, dr, dc)
			if SameAt(0, dc) and SameAt(dr, 0) == false and SameAt(dr, dc) then
				return GAP -- an inner corner, sideways (dc) or up and down (dr)
			end
			return reach
		end
		local function EndV(reach, dr, dc)
			if SameAt(dr, 0) and SameAt(0, dc) == false and SameAt(dr, dc) then
				return GAP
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
			if bright then
				e[k]:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1) -- lit: the run's outline in gold (user, 2026-12-04)
			else
				e[k]:SetColorTexture(c[1], c[2], c[3], 0.8)
			end
			e[k]:SetShown(edge[k])
		end
	end
end
VB.Paint = Paint

-- Types ----------------------------------------------------------------------------------------------------
-- Text chips under the grid (user, 2026-12-02: as icons they couldn't say what they were), one per type not in the
-- order yet, flowing left to right and wrapping; drawn like a Sort Order entry, hovered and dragged like an item.

-- A type's name, as its entry would be named in Sort Order (Quest Items for the quest flag and the Quest group).
local function TypeLabel(t)
	return (ns.Settings.RuleLabel(t.rules[1].kind, t.rules[1].key))
end

-- The rules a type would add: those not in the order already (Quest Items' Quest group may have an entry of its own).
local function TypeChoice(t, byRule)
	local rules = {}
	for _, r in ipairs(t.rules) do
		if not byRule[RuleKey(r.kind, r.key)] then
			rules[#rules + 1] = { kind = r.kind, key = r.key }
		end
	end
	return { kind = t.rules[1].kind, key = t.rules[1].key, rules = rules, label = TypeLabel(t) }
end

local CHIP_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

-- A chip looks like an item slot, not a button (user, 2026-12-02): black, with a light rounded border; hovering
-- only brightens the border.
local TILE_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local CHIP_EDGE, CHIP_HOVER = { 0.7, 0.7, 0.7, 1 }, { 1, 1, 1, 1 }

local function Chip(i)
	local c = chips[i]
	if c then
		return c
	end
	c = CreateFrame("Button", nil, typesBox, "BackdropTemplate")
	c:SetHeight(CHIP_H)
	c:SetBackdrop(TILE_BACKDROP)
	c:SetBackdropColor(0, 0, 0, 1)
	c:SetBackdropBorderColor(unpack(CHIP_EDGE))
	for col = 0, 1 do -- the grip: two columns of three dots, the usual sign that something can be dragged
		for row = -1, 1 do
			local dot = c:CreateTexture(nil, "ARTWORK")
			dot:SetColorTexture(0.6, 0.6, 0.6, 1)
			dot:SetSize(2, 2)
			dot:SetPoint("CENTER", c, "LEFT", CHIP_PAD - 1 + col * 4, row * 4)
		end
	end
	c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	c.label:SetPoint("LEFT", CHIP_PAD + GRIP_W, 0)
	c:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(unpack(CHIP_HOVER))
		SlotEnter(self)
	end)
	c:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(unpack(CHIP_EDGE))
		SlotLeave(self)
	end)
	c:SetScript("OnMouseDown", SlotDown)
	chips[i] = c
	return c
end

-- The chips for the types not in the order yet, then Custom, which is always there: a player makes as many as they like.
local function RefreshTypes(byRule)
	local x, y, n, maxW = 0, 0, 0, typesBox:GetWidth()
	local function Place(text, t)
		n = n + 1
		local c = Chip(n)
		c.type, c.custom = t, t == nil
		c.label:SetText(text)
		local w = math.ceil(c.label:GetStringWidth()) + CHIP_PAD * 2 + GRIP_W
		if x > 0 and x + w > maxW then
			x, y = 0, y + CHIP_H + CHIP_GAP
		end
		c:SetWidth(w)
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", x, -y)
		c:Show()
		x = x + w + CHIP_GAP
	end
	for _, t in ipairs(TYPES) do
		if not byRule[RuleKey(t.rules[1].kind, t.rules[1].key)] then
			Place(TypeLabel(t), t)
		end
	end
	Place(L("CustomRule"))
	for i = n + 1, #chips do
		chips[i]:Hide()
		chips[i].type, chips[i].custom = nil, nil
	end
	typesBox:SetHeight(y + CHIP_H)
end

-- While the Custom editor is open: lights the items the Custom being typed would sort if it were added where it was
-- dropped, and returns how many (user, 2026-12-04: an item a higher entry sorts isn't its, so it isn't lit or counted).
local function MarkMatches()
	if not previewKey then
		if editor and editor:IsShown() then -- the boxes emptied: nothing lit
			for _, s in ipairs(slots) do
				s.mark:Hide()
				ShowRing(s.markRing, false)
			end
		end
		return 0
	end
	local list = WithAdded(editor.target, { kind = "custom", key = previewKey })
	local count = 0
	ns.Rules.TryOrder(list or ns.Rules.CopyOrder(), function()
		for _, s in ipairs(slots) do
			local on = false
			if list and s:IsShown() and s.item then
				local levels, winner = ns.Rules.Explain(s.item)
				on = levels[winner].kind == "custom" and levels[winner].key == previewKey
			end
			s.mark:SetShown(on)
			ShowRing(s.markRing, on)
			if on then
				count = count + 1
			end
		end
	end)
	return count
end

function VB.Refresh()
	if not panel or not panel:IsVisible() then
		return
	end
	local layout, n, places = ns.Sort.Preview()
	local bagIcons = {}
	local function BagIcon(p)
		local bag = places and places[p] and places[p].bag
		if bag and bagIcons[bag] == nil then
			bagIcons[bag] = ns.Bags.Icon and ns.Bags.Icon(bag) or false
		end
		return bag and bagIcons[bag] or nil
	end
	local entries, byRule = Groups()
	local g = {}
	for p = 1, n do
		g[p] = layout[p] and GroupOf(layout[p], byRule) or "gap"
	end
	local hotGroup = hot and (entries[hot] and entries[hot].divider and "gap" or hot)
	local cells = {}
	for p = 1, n do
		local c = Colour(g[p], entries)
		cells[p] = { item = layout[p], group = g[p], colour = c, bagIcon = BagIcon(p), alpha = TintAlpha(c),
			bright = hotGroup ~= nil and g[p] == hotGroup }
	end
	-- Laid out as the Combined Backpack is (user, 2026-12-03): filled from the bottom right, so the last row is full
	-- and the short one is at the top, against the right.
	Paint(Slot, n, cells, (COLS - n % COLS) % COLS)
	for p = n + 1, #slots do
		slots[p]:Hide()
		slots[p].item = nil
	end
	grid:SetHeight(math.max(1, math.ceil(n / COLS)) * (SLOT + GAP) - GAP)
	RefreshTypes(byRule)
	MarkMatches()
end

-- The list's entry under the mouse (its position, or nil): its run is lit.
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
	if self.custom then
		GameTooltip_SetTitle(GameTooltip, L("CustomRule"))
		GameTooltip_AddNormalLine(GameTooltip, "Items whose name or tooltip has the words you type.")
		GameTooltip_AddInstructionLine(GameTooltip, "Drag onto " .. L("OrderList") .. ", then type what to look for.")
		GameTooltip:Show()
		return
	end
	if self.type then
		GameTooltip_SetTitle(GameTooltip, TypeLabel(self.type))
		GameTooltip_AddInstructionLine(GameTooltip, "Drag onto " .. L("OrderList") .. " to give it a place.")
		GameTooltip:Show()
		return
	end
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
	if item.isLocked then
		GameTooltip_AddErrorLine(GameTooltip, "Locked right now: it moves once the game lets go of it.")
	end
	if w.kind == "default" then
		GameTooltip_AddNormalLine(GameTooltip, "Not ordered yet: it sits in the " .. L("LootGap") .. ".")
	else
		GameTooltip_AddNormalLine(GameTooltip, "Sorted by " .. ns.Order.RowLabel(w.kind, w.key) .. ".")
	end
	if #Movers(item) > 0 then
		GameTooltip_AddInstructionLine(GameTooltip, "Drag onto " .. L("OrderList") .. " to give it a place.")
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

-- Dragging and the menu -----------------------------------------------------------------------------------
-- While dragging, Sort Order shows where it would land (Order.ShowTarget: a line between entries, or the entry lit).
-- Letting go there keeps that shown and opens the menu at the pointer, even with one choice: the last chance to back
-- out (user, 2026-12-02). A click on a choice adds it; a click anywhere else (a screen-wide catcher under the menu),
-- right-click, or Escape cancels. Letting go off the list does nothing.

local function Ghost()
	if not ghost then
		ghost = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
		ghost:SetFrameStrata("TOOLTIP")
		ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
		ghost.icon:SetAllPoints()
		ghost.label = ghost:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		ghost.label:SetPoint("CENTER")
		ghost:Hide()
	end
	return ghost
end

-- What follows the pointer while dragging: an item's icon, or a chip with a name (a type, or a Held out entry).
local function GhostShow(icon, label)
	local g = Ghost()
	if label then
		g.icon:Hide()
		g.label:SetText(label)
		g:SetSize(math.ceil(g.label:GetStringWidth()) + CHIP_PAD * 2, CHIP_H)
		g:SetBackdrop(CHIP_BACKDROP)
		g:SetBackdropColor(0.11, 0.11, 0.13, 0.9)
		g:SetBackdropBorderColor(1, 0.82, 0, 1)
	else
		g:SetBackdrop(nil)
		g.label:SetText("")
		g.icon:Show()
		g.icon:SetTexture(icon)
		g:SetSize(30, 30)
	end
	g:Show()
end

local function GhostMove()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	ghost:ClearAllPoints()
	ghost:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 18)
end

local function GhostHide()
	if ghost then
		ghost:Hide()
	end
end
VB.GhostShow, VB.GhostMove, VB.GhostHide = GhostShow, GhostMove, GhostHide -- for Profession Bags (HoldOut.lua)

local function CloseMenu()
	if editor and editor:IsShown() then
		previewKey = nil
		for _, box in pairs(editor.boxes) do
			box:ClearFocus() -- typing never stays caught in a hidden box
		end
		editor:Hide()
		VB.Refresh() -- the preview's gold goes
	end
	if menu then
		local onClose = menu.pending and menu.pending.target.onClose
		menu:Hide()
		menu.pending = nil
		if onClose then
			onClose()
		end
	end
	if catcher then
		catcher:Hide()
	end
	ns.Order.ShowTarget(nil)
end
VB.CloseMenu = CloseMenu -- the section or the window closing (Ordering.lua)

local function Cancel()
	Trace("menu cancelled")
	CloseMenu()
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
			Cancel()
			return
		end
		CloseMenu()
		if self.rule.run then -- an action on an entry (its right-click menu), not something to add
			Trace("chose", self.rule.label)
			self.rule.run()
			return
		end
		Trace("added", RuleKey(self.rule.kind, self.rule.key), pending.target.type, pending.target.at or pending.target.pos)
		Add(pending.target, self.rule, pending.item)
	end)
	menu.buttons[i] = b
	return b
end

local function BuildMenu()
	-- Under the menu, over everything else: a click anywhere but the menu cancels.
	catcher = CreateFrame("Button", nil, UIParent)
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("DIALOG")
	catcher:RegisterForClicks("AnyUp")
	catcher:SetScript("OnClick", Cancel)
	catcher:Hide()
	menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	menu:SetFrameStrata("DIALOG")
	menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
	menu:SetClampedToScreen(true)
	menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	menu:SetBackdropColor(0.09, 0.08, 0.05, 1)
	menu:SetBackdropBorderColor(1, 0.82, 0, 1)
	menu.head = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	menu.head:SetPoint("TOPLEFT", 10, -8)
	menu.buttons = {}
	-- Escape closes the menu only: the key stops here, so WoW's own Escape doesn't close the Disorder window too.
	menu:EnableKeyboard(true)
	menu:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false)
			Cancel()
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
	menu:Hide()
	VB.menu, VB.catcher = menu, catcher -- for dev/setup_check.lua
end

-- The menu for a drop on target `t`: its choices, beside the pointer, the first level with it.
local function ShowMenu(t, opts, item)
	if not menu then
		BuildMenu()
	end
	menu.head:SetText(t.head or (t.type == "onto" and "Add to this entry as:" or "New entry here, as:"))
	local y, need = -24, MENU_MIN
	for k, rule in ipairs(opts) do
		local b = MenuButton(k)
		b.rule = rule
		b.label:SetText(rule.label or ns.Settings.RuleLabel(rule.kind, rule.key))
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
	local x, cy = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, cy / scale + 32)
	menu.pending = { target = t, item = item }
	catcher:Show()
	menu:Show()
	local names = {}
	for _, o in ipairs(opts) do
		names[#names + 1] = RuleKey(o.kind, o.key)
	end
	Trace("menu open", t.type, t.at or t.pos, table.concat(names, " "))
end

local Drop, ShowEditor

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
		GhostShow(drag.icon, drag.label) -- a type: a chip with its name
		Trace("drag", drag.what)
	end
	GhostMove()
	ns.Order.ShowTarget(ns.Order.TargetAt())
end

function Drop()
	panel:SetScript("OnUpdate", nil)
	local d = drag
	drag = nil
	GhostHide()
	if not d.started then
		ns.Order.ShowTarget(nil)
		return
	end
	local t = ns.Order.TargetAt()
	if not t then
		ns.Order.ShowTarget(nil)
		Trace("dropped off the list")
		return
	end
	if d.isCustom then
		ns.Order.ShowTarget(t) -- stays shown while the editor is open
		ShowEditor(t)
		return
	end
	if d.isType and t.type == "gap" then
		-- A type between entries goes straight in: its one choice needs no asking (user, 2026-12-02). Onto an entry,
		-- combining, it still asks.
		ns.Order.ShowTarget(nil)
		Trace("type added", t.at)
		Add(t, d.opts[1])
		return
	end
	ns.Order.ShowTarget(t) -- stays shown while the menu is open
	ShowMenu(t, d.opts, d.item)
end

function SlotDown(self, button)
	if button ~= "LeftButton" or not (self.item or self.type or self.custom) or drag or InCombatLockdown() then
		return
	end
	if (menu and menu:IsShown()) or (editor and editor:IsShown()) then
		return
	end
	local x, y = GetCursorPosition()
	if self.custom then
		drag = { isCustom = true, label = L("CustomRule"), what = "custom", x = x, y = y }
	elseif self.type then
		-- A type: one choice, itself (user, 2026-12-02: the same gesture as an item, for consistency).
		local _, byRule = Groups()
		drag = { isType = true, opts = { TypeChoice(self.type, byRule) }, label = TypeLabel(self.type),
			what = "type " .. TypeLabel(self.type), x = x, y = y }
	else
		local opts = Movers(self.item)
		if #opts == 0 then
			return -- nothing to add would move it
		end
		drag = { item = self.item, opts = opts, icon = C_Item.GetItemIconByID(self.item.itemID),
			what = self.item.link or self.item.itemID, x = x, y = y }
	end
	panel:SetScript("OnUpdate", DragUpdate)
end

-- Taking entries out (user, 2026-12-03): an entry dragged from Sort Order and let go over Items is removed. While
-- it's held over Items, the box lights up: a gold border and a faint gold wash.
function VB.OverItems()
	return panel ~= nil and panel:IsVisible() and panel:IsMouseOver() == true
end

function VB.ShowRemoveTarget(on)
	if panel then
		ns.Settings.UI.LightBox(panel, on)
	end
end

-- An entry from Sort Order let go onto another (Ordering.lua): the menu, its one choice the entry itself, so
-- combining can still be backed out of (user, 2026-12-03).
function VB.OfferCombine(t, rules, label)
	ShowMenu(t, { { kind = "entry", rules = rules, label = label, moves = true } })
end

-- An entry's right-click menu (Ordering.lua): the same menu, its choices actions ({ label, run }), headed by the
-- entry's name; the entry stays lit while it's open.
function VB.ShowActions(row, head, actions)
	if menu and menu.pending then
		return
	end
	local t = { type = "onto", row = row, pos = row.position, head = head }
	for _, a in ipairs(actions) do
		a.kind = "action" -- for the menu's trace; no kind label shows
	end
	ns.Order.ShowTarget(t)
	ShowMenu(t, actions)
end

-- Choices for something dropped elsewhere (Profession Bags' Held out, HoldOut.lua): the same menu at the pointer,
-- headed `head`, its choices { kind, key, label, run }; onClose runs when it closes, chosen or cancelled.
function VB.ShowChoices(head, choices, onClose)
	if menu and menu.pending then
		return
	end
	ShowMenu({ type = "choices", head = head, onClose = onClose }, choices)
end

-- The Custom editor ------------------------------------------------------------------------------------------------
-- The Custom chip let go on Sort Order (user, 2026-12-03): a small editor beside the pointer, in place of the menu.
-- Look in Name and/or Tooltip; starts with, contains, ends with; how many items match, lit in Items while typing; Add.
-- Cancelled as the menu is: a click outside (the same catcher), right-click on it, or Escape.
local EDITOR_W, EDITOR_LABEL_W, EDITOR_BOX_W, EDITOR_ROW = 300, 84, 186, 26
local EDITOR_BOXES = { { "starts", "Starts with" }, { "contains", "Contains" }, { "ends", "Ends with" } }

-- The Custom the editor describes now: its key, or nil when no box or no tick is filled in.
local function EditorKey()
	local spec = { name = editor.name:GetChecked(), tooltip = editor.tooltip:GetChecked() }
	for _, b in ipairs(EDITOR_BOXES) do
		spec[b[1]] = editor.boxes[b[1]]:GetText()
	end
	local key = ns.Custom.Key(spec)
	return ns.Custom.Parse(key) and key or nil
end

-- Is a Custom that matches the same items already in the order? Case doesn't count: matching ignores it.
local function CustomTaken(key)
	for _, e in ipairs(ns.Rules.CopyOrder()) do
		for _, r in ipairs(e.rules or {}) do
			if r.kind == "custom" and r.key:lower() == key:lower() then
				return true
			end
		end
	end
	return false
end

-- After every keystroke and tick: what matches, lit in Items and counted; Add only for a new Custom.
local function EditorUpdate()
	local key = EditorKey()
	local taken = key ~= nil and CustomTaken(key)
	previewKey = key
	local count = MarkMatches()
	if not key then
		editor.count:SetText("Type in a box to find items.")
	elseif taken then
		editor.count:SetText("This one is already in " .. N("OrderList") .. ".")
	else
		editor.count:SetText(count == 1 and "1 item matches." or (count .. " items match."))
	end
	editor.add:SetEnabled(key ~= nil and not taken)
end

local function EditorAdd()
	local key = editor.add:IsEnabled() and EditorKey()
	local t = editor.target
	if not key or not t then
		return
	end
	CloseMenu()
	Trace("custom added", key, t.type, t.at or t.pos)
	Add(t, { kind = "custom", key = key })
end

local function BuildEditor()
	if not menu then
		BuildMenu() -- for its catcher
	end
	editor = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	editor:SetFrameStrata("DIALOG")
	editor:SetFrameLevel(catcher:GetFrameLevel() + 10)
	editor:SetClampedToScreen(true)
	editor:EnableMouse(true) -- a click on it isn't a click outside
	editor:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	editor:SetBackdropColor(0.09, 0.08, 0.05, 1)
	editor:SetBackdropBorderColor(1, 0.82, 0, 1)
	editor.head = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	editor.head:SetPoint("TOPLEFT", 10, -8)
	local function Label(text, y)
		local fs = editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("TOPLEFT", 10, y)
		fs:SetSize(EDITOR_LABEL_W, 20)
		fs:SetJustifyH("LEFT")
		fs:SetText(text)
		return fs
	end
	-- Look in: Name, Tooltip.
	local y = -26
	Label("Look in", y - 2)
	local function Tick(text, x)
		local check = CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
		check:SetSize(24, 24)
		check:SetPoint("TOPLEFT", 10 + EDITOR_LABEL_W + x, y)
		check:SetScript("OnClick", EditorUpdate)
		check.label = editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		check.label:SetPoint("LEFT", check, "RIGHT", 2, 0)
		check.label:SetText(text)
		return check
	end
	editor.name = Tick("Name", -4)
	editor.tooltip = Tick("Tooltip", 82)
	-- The three boxes; Tab goes to the next, Enter adds, Escape cancels.
	editor.boxes = {}
	local order = {}
	for i, b in ipairs(EDITOR_BOXES) do
		y = y - EDITOR_ROW - (i == 1 and 4 or 0)
		Label(b[2], y)
		local box = CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
		box:SetSize(EDITOR_BOX_W, 20)
		box:SetPoint("TOPLEFT", 10 + EDITOR_LABEL_W + 6, y) -- the template's left edge sits a few pixels out
		box:SetAutoFocus(false)
		box:SetMaxLetters(50)
		box:SetScript("OnTextChanged", EditorUpdate)
		box:SetScript("OnEnterPressed", EditorAdd)
		box:SetScript("OnEscapePressed", Cancel)
		box:SetScript("OnTabPressed", function()
			order[i % #order + 1]:SetFocus()
		end)
		editor.boxes[b[1]] = box
		order[i] = box
	end
	editor.first = order[1]
	y = y - EDITOR_ROW - 4
	editor.count = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	editor.count:SetPoint("TOPLEFT", 10, y - 4)
	editor.count:SetWidth(EDITOR_W - 20 - 90)
	editor.count:SetJustifyH("LEFT")
	editor.add = CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
	editor.add:SetSize(80, 22)
	editor.add:SetPoint("TOPRIGHT", -10, y)
	editor.add:SetText(L("AddCustom"))
	editor.add:SetScript("OnClick", EditorAdd)
	editor:SetSize(EDITOR_W, -y + 22 + 10)
	-- Right-click on the editor, or Escape with no box being typed in, cancels; Escape stops here, so WoW's own Escape
	-- doesn't close the Disorder window too.
	editor:SetScript("OnMouseDown", function(_, button)
		if button == "RightButton" then
			Cancel()
		end
	end)
	editor:EnableKeyboard(true)
	editor:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false)
			Cancel()
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
	editor:Hide()
	VB.editor = editor -- for dev/setup_check.lua
end

-- The editor for a Custom let go on `t`: empty, Name ticked, beside the pointer, the first box ready to type in.
function ShowEditor(t)
	if not editor then
		BuildEditor()
	end
	editor.target = t
	editor.head:SetText(t.type == "onto" and "Add a " .. L("CustomRule") .. " to this entry:"
		or "New " .. L("CustomRule") .. " entry here:")
	editor.name:SetChecked(true)
	editor.tooltip:SetChecked(false)
	for _, box in pairs(editor.boxes) do
		box:SetText("")
	end
	local x, cy = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	editor:ClearAllPoints()
	editor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, cy / scale + 32)
	catcher:Show()
	editor:Show()
	editor.first:SetFocus()
	EditorUpdate()
	Trace("custom editor open", t.type, t.at or t.pos)
end

-- The game reports every lock and unlock: redraw Items on the next frame (once, however many arrive), while it shows.
local lockWatch = CreateFrame("Frame")
lockWatch:RegisterEvent("ITEM_LOCK_CHANGED")
local lockRedraw = false
lockWatch:SetScript("OnEvent", function()
	if lockRedraw then
		return
	end
	lockRedraw = true
	C_Timer.After(0, function()
		lockRedraw = false
		VB.Refresh()
		if ns.HoldOut then
			ns.HoldOut.RefreshGrid() -- Profession Bags' grid shows locks too
		end
	end)
end)
VB.lockWatch = lockWatch -- for dev/setup_check.lua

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
	-- Types, under the grid: its heading, and the frame its chips flow in (RefreshTypes).
	typesHead = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	typesHead:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -TYPES_GAP)
	typesHead:SetText(L("TypesStrip"))
	typesBox = CreateFrame("Frame", nil, panel)
	typesBox:SetPoint("TOPLEFT", typesHead, "BOTTOMLEFT", 0, -6)
	typesBox:SetWidth(width - PAD * 2 - 4)
	VB.panel, VB.chips = panel, chips -- for dev/setup_check.lua
	panel:SetScript("OnShow", VB.Refresh)
end
