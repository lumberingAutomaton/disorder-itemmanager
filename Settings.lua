-- Settings: the window. A section list on the left (like WoW's Options window), the selected section on the
-- right. Opened with the gear on the bag's sort button or /dim, always at Ordering unless you pick another section.
-- Opening it closes the bags, and nothing new sorts while it's open; closing it lets auto-sort sort to the rules
-- (AutoSort.lua). It closes in combat; where you drag it is remembered (DisorderItemManagerDB.settingsPos), else it
-- opens in the middle of the screen.
--
-- The sections live in their own files and register here (Settings.AddPage): Ordering.lua, HoldOut.lua (Profession
-- Bags), Options.lua (Timing, Class Bags), History.lua. Another addon can add a group of its own (Settings.AddGroup): the debug addon
-- adds Debug (Testing, Tools, Files). Shared layout helpers and labels are in Settings.UI.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Settings.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Settings = {}
ns.Settings = Settings
local N, B, L = ns.Noun, ns.Btn, ns.L -- nouns, button names in sentences, plain words (see Text.lua)
local Print = function(msg) ns.Print(msg) end

-- Layout like WoW's own Options window: a section list on the left (grouped), the selected section's settings on
-- the right under its name. A list scales to any
-- number of sections, where a row of tabs ran out of width at five.
local WIDTH, HEIGHT = 1190, 760 -- for Ordering's Your Bags panel and roomier entries (redesign, 2026-12-01); was 760x680
local NAV_W = 140                         -- the section list
local CONTENT_X = NAV_W + 24              -- where the settings pane starts
local CONTENT_W = WIDTH - CONTENT_X - 14  -- the settings pane's width
local NAV_GROUPS = {
	{ header = "Disorder", items = { "Order", "HoldOut", "Options", "History" } }, -- user's order, 2026-11-25 / 27;
	-- Profession Bags (Hold out) after Ordering, the one it's worked like (2026-12-04)
}
-- The section ids above are internal; what the list and the page title show comes from Text.lua for the
-- sections named after one of Sediment's nouns, so renaming the noun renames the section.
local SECTION_TEXT = { Order = "OrderSection", HoldOut = "HoldOutSection", History = "SavedRules" }
local function SectionLabel(id)
	return SECTION_TEXT[id] and L(SECTION_TEXT[id]) or id
end

local ROW_HEIGHT = 22
local frame, tabs, pages = nil, {}, {}

local function FormatNumber(w)
	if w == nil then
		return ""
	end
	return tostring(w)
end

-- Something changed: refresh what's open and let auto-sort apply it once the window and the bags are closed.
local function Changed()
	ns.AutoSort.Resume()
	Settings.Refresh()
end

local CLICK_GUARD = 0.3 -- clicks right after a list redrew are ignored (rows may have moved)

-- An item's name: the game's if it has loaded the item this session (kept for next time: Rules.RememberName),
-- else the one kept from before, else "item 6218" while the game loads it.
local function ItemLabel(itemID)
	local name = C_Item.GetItemNameByID(itemID)
	if name then
		ns.Rules.RememberName(itemID, name)
		return name
	end
	C_Item.RequestLoadItemDataByID(itemID) -- GET_ITEM_INFO_RECEIVED refreshes the panel
	return ns.Rules.ItemName(itemID) or ("item " .. itemID)
end

local function ClassLabel(classID)
	return C_Item.GetItemClassInfo(classID) or ("class " .. classID)
end

local function SubclassLabel(key)
	local classID, subclassID = key:match("^(%-?%d+):(%-?%d+)$")
	classID, subclassID = tonumber(classID), tonumber(subclassID)
	local sub = classID and subclassID and C_Item.GetItemSubClassInfo(classID, subclassID)
	-- Group/Part, like a folder path (user, 2026-11-25): "Armor/Cloth" and "Trade Goods/Cloth" can't be confused.
	return ("%s/%s"):format(classID and ClassLabel(classID) or "?", sub or key)
end

-- A rule's name (and icon, for items), for the setup questions' review list.
-- A group with a part of the same name ("Quest/Quest"): the part line says nothing the group line doesn't.
function Settings.PartSameAsGroup(subKey)
	local c, sc = tostring(subKey):match("^(%d+):(%d+)$")
	if not c then
		return false
	end
	local group = C_Item.GetItemClassInfo(tonumber(c))
	return group ~= nil and C_Item.GetItemSubClassInfo(tonumber(c), tonumber(sc)) == group
end

function Settings.RuleLabel(kind, key)
	if kind == "item" then
		return ItemLabel(key), C_Item.GetItemIconByID(key)
	elseif kind == "flag" then
		return ns.Rules.FlagLabel(key)
	elseif kind == "subclass" then
		return SubclassLabel(key)
	elseif kind == "class" then
		return ClassLabel(key)
	elseif kind == "custom" then
		return ns.Custom.Label(key)
	end
	return "Everything else"
end

-- Labels and boxes ----------------------------------------------------------------------------

local function NewBox(parent, width)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(width or 54, 20)
	box:SetAutoFocus(false)
	box:SetMaxLetters(10)
	box:SetScript("OnEditFocusGained", function(self)
		self.startText = self:GetText()
	end)
	box:SetScript("OnEscapePressed", function(self)
		self:SetText(self.startText or self:GetText()) -- cancel: put back what it showed
		self:ClearFocus()
	end)
	return box
end

-- Combat: close the window, so nothing of ours can catch a click.
function Settings.OnCombat()
	if frame then
		frame:Hide()
	end
end

function Settings.IsOpen()
	return frame ~= nil and frame:IsShown()
end

function Settings.Close()
	if frame then
		frame:Hide()
	end
end

-- Pages ---------------------------------------------------------------------------------------
-- Spacing, the same on every page (user, 2026-11-25: the window felt cramped, and the Sorting boxes sat on
-- their help text): help text sits GAP_HELP under its label, groups are GAP_GROUP apart, and controls (boxes,
-- choice buttons) start at CONTROL_X, centred on their label's line so they never reach the help below.
local GAP_HELP, GAP_GROUP, CONTROL_X = 6, 18, 300

-- Lays a page out top to bottom: each region goes under the one before (gap), from the page's left edge
-- (x); wrap = text stretches to the page's right edge and wraps there.
local function Flow(page)
	local last, lastX
	return function(region, gap, x, wrap)
		x = x or 4
		region:ClearAllPoints()
		if last then
			region:SetPoint("TOPLEFT", last, "BOTTOMLEFT", x - lastX, -(gap or 0))
		else
			region:SetPoint("TOPLEFT", page, "TOPLEFT", x, 0)
		end
		if wrap then
			region:SetPoint("RIGHT", page, "RIGHT", -8, 0)
		end
		last, lastX = region, x
		return region
	end
end

local function Text(page, template, text)
	local fs = page:CreateFontString(nil, "OVERLAY", template)
	fs:SetJustifyH("LEFT")
	if text then
		fs:SetText(text)
	end
	return fs
end

local function HelpText(page, text)
	return Text(page, "GameFontDisableSmall", text)
end

local function LabeledBox(page, place, gap, label, help, get, set)
	local text = place(Text(page, "GameFontNormal", label), gap, 4)
	local box = NewBox(page, 60)
	box:SetPoint("LEFT", text, "LEFT", CONTROL_X, 0)
	place(HelpText(page, help), GAP_HELP + 4, 4, true) -- a box is taller than its label: clear it
	local function Commit(self)
		local n = tonumber(self:GetText())
		if n then
			set(n)
			Changed()
		end
		self:SetText(FormatNumber(get()))
	end
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	box:SetScript("OnEditFocusLost", Commit)
	page.refreshers[#page.refreshers + 1] = function()
		if not box:HasFocus() then
			box:SetText(FormatNumber(get()))
		end
	end
end

-- A checkbox with its label, and help text under it if given.
local function CheckRow(page, place, gap, label, get, set, help)
	local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	check:SetSize(24, 24)
	place(check, gap, 0)
	check:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
	end)
	local text = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text:SetText(label)
	check.label = text
	if help then
		place(HelpText(page, help), 0, 28, true)
	end
	page.refreshers[#page.refreshers + 1] = function()
		check:SetChecked(get())
	end
	return check, text
end

-- A hold-out rule's name, as its entry is named ("Trade Goods/Cloth", or the item's; no "all", 2026-12-04), and
-- whether it covers a group/part rather than one item.
local function KeepOutLabel(rule)
	return (Settings.RuleLabel(rule.kind, rule.key)), rule.kind == "subclass"
end


-- A titled box (Ordering's two panes, Sort Order and Items: the same look, user 2026-12-02). The caller places and
-- sizes it; box.title is its title, top left, for the content to anchor under.
local BOX_PAD = 10
local function Box(parent, title)
	local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	box:SetBackdropColor(0.04, 0.04, 0.05, 1)
	box:SetBackdropBorderColor(0.4, 0.36, 0.3, 1)
	box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	box.title:SetPoint("TOPLEFT", BOX_PAD, -BOX_PAD)
	box.title:SetText(title)
	return box
end

-- A box lit as a drop target while something is held over it: a gold border and a faint gold wash.
local function LightBox(box, on)
	if not box.wash then
		box.wash = box:CreateTexture(nil, "BACKGROUND", nil, 1)
		box.wash:SetPoint("TOPLEFT", 3, -3)
		box.wash:SetPoint("BOTTOMRIGHT", -3, 3)
		box.wash:SetColorTexture(1, 0.82, 0, 0.08)
	end
	box.wash:SetShown(on and true or false)
	if on then
		box:SetBackdropBorderColor(1, 0.82, 0, 1)
	else
		box:SetBackdropBorderColor(0.4, 0.36, 0.3, 1) -- Box's own
	end
	box.lit = on and true or false
end

-- Shared by the section files: layout helpers and labels.
Settings.UI = {
	CONTENT_W = CONTENT_W, GAP_HELP = GAP_HELP, GAP_GROUP = GAP_GROUP, CONTROL_X = CONTROL_X,
	ROW_HEIGHT = ROW_HEIGHT, CLICK_GUARD = CLICK_GUARD,
	Flow = Flow, Text = Text, HelpText = HelpText, NewBox = NewBox, LabeledBox = LabeledBox, CheckRow = CheckRow,
	Box = Box, LightBox = LightBox,
	Changed = Changed, FormatNumber = FormatNumber,
	ItemLabel = ItemLabel, ClassLabel = ClassLabel, SubclassLabel = SubclassLabel, KeepOutLabel = KeepOutLabel,
}

-- The sections, registered by their files: name -> { build(page), onShow(), onHide() (leaving the section),
-- onWindowHide() (the window closing), refresh(page) (instead of the page's refreshers), enabled() (false: its
-- entry in the section list is greyed out and can't be picked; Profession Bags without one) }.
local pageDefs = {}
function Settings.AddPage(name, def)
	pageDefs[name] = def
end

local ShowTab -- defined below
local BuildGroup -- defined below

-- Another addon's group of sections, under its own header after ours (the debug addon's Debug group; user,
-- 2026-11-26: no switch, the right files or nothing). Each section registers with Settings.AddPage as ours do.
-- Works before or after the window is first built.
function Settings.AddGroup(header, items)
	local group = { header = header, items = items }
	NAV_GROUPS[#NAV_GROUPS + 1] = group
	if frame then
		BuildGroup(group)
		Settings.LayoutNav()
	end
end

-- Lay out the section list: group headers and their entries.
function Settings.LayoutNav()
	if not frame or not frame.nav then
		return
	end
	local y = -8
	for _, group in ipairs(NAV_GROUPS) do
		local header = frame.navHeaders[group.header]
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", frame.nav, "TOPLEFT", 10, y - 3)
		header.bar:ClearAllPoints()
		header.bar:SetPoint("TOPLEFT", frame.nav, "TOPLEFT", 4, y)
		header.bar:SetPoint("RIGHT", frame.nav, "RIGHT", -4, 0)
		header.bar:SetHeight(18)
		y = y - 24
		for _, name in ipairs(group.items) do
			local entry = tabs[name]
			entry:ClearAllPoints()
			entry:SetPoint("TOPLEFT", frame.nav, "TOPLEFT", 6, y)
			y = y - 21
		end
		y = y - 10
	end
end

local function Enabled(name)
	local def = pageDefs[name]
	return not (def and def.enabled) or def.enabled() and true or false
end

-- Each entry in the section list, greyed out when its section can't be picked.
local function RefreshNav()
	for key, entry in pairs(tabs) do
		local on, current = Enabled(key), key == Settings.currentTab
		entry:SetEnabled(on)
		if not on then
			entry.text:SetTextColor(0.5, 0.5, 0.5)
		elseif current then
			entry.text:SetTextColor(1, 0.82, 0)
		else
			entry.text:SetTextColor(0.9, 0.9, 0.9)
		end
	end
end

function ShowTab(name)
	if not pages[name] or (name ~= Settings.currentTab and not Enabled(name)) then
		name = "Order" -- a section nobody added (a Debug section without the debug addon), or one greyed out
	end
	local prev = Settings.currentTab
	local prevShown = prev and pages[prev] and pages[prev]:IsShown()
	for key, page in pairs(pages) do
		page:SetShown(key == name)
	end
	for key, entry in pairs(tabs) do
		entry.selected:SetShown(key == name)
	end
	if frame.pageTitle then
		frame.pageTitle:SetText(SectionLabel(name))
	end
	Settings.currentTab = name
	RefreshNav()
	if prevShown and prev ~= name and pageDefs[prev] and pageDefs[prev].onHide then
		pageDefs[prev].onHide()
	end
	if pageDefs[name] and pageDefs[name].onShow then
		pageDefs[name].onShow()
	end
	Settings.Refresh()
end

-- One group's header, its entries in the section list, and its sections' pages, built.
function BuildGroup(group)
	local nav = frame.nav
	local header = nav:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	header:SetText(group.header)
	header.bar = nav:CreateTexture(nil, "BACKGROUND")
	header.bar:SetColorTexture(1, 0.82, 0, 0.12)
	frame.navHeaders[group.header] = header
	for _, name in ipairs(group.items) do
		local entry = CreateFrame("Button", nil, nav)
		entry:SetSize(NAV_W - 12, 18)
		entry.text = entry:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		entry.text:SetPoint("LEFT", 14, 0)
		entry.text:SetText(SectionLabel(name))
		entry:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		entry.selected = entry:CreateTexture(nil, "BACKGROUND")
		entry.selected:SetAllPoints()
		entry.selected:SetColorTexture(1, 0.82, 0, 0.25)
		entry.selected:Hide()
		entry:SetScript("OnClick", function()
			ShowTab(name)
		end)
		tabs[name] = entry
		local page = CreateFrame("Frame", nil, frame)
		page:SetPoint("TOPLEFT", CONTENT_X, -80)
		page:SetPoint("BOTTOMRIGHT", -12, 12)
		page:Hide()
		page.refreshers = {}
		pages[name] = page
		if pageDefs[name] then
			pageDefs[name].build(page)
		end
	end
end

local function Build()
	frame = CreateFrame("Frame", "DisorderItemManagerSettings", UIParent, "BackdropTemplate")
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	-- HIGH, one layer under DIALOG: Start Fresh's confirmation and Your Bags' zones menu stay above it.
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		DisorderItemManagerDB.settingsPos = { x = self:GetLeft(), y = self:GetTop() } -- kept across sessions
	end)
	frame:SetBackdrop({
		-- A solid texture: the tooltip background art is translucent itself, so the world showed through.
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.05, 0.05, 0.05, 1) -- opaque: at 0.96 nameplates showed through the text
	frame:Hide()
	tinsert(UISpecialFrames, "DisorderItemManagerSettings")

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText(L("AddonName"))
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- The section list.
	local nav = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	nav:SetPoint("TOPLEFT", 10, -40)
	nav:SetPoint("BOTTOMLEFT", 10, 10)
	nav:SetWidth(NAV_W)
	nav:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	nav:SetBackdropColor(0, 0, 0, 0.5)
	frame.nav = nav
	frame.navHeaders = {}

	-- The settings pane: the section's name, then its settings.
	frame.pageTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	frame.pageTitle:SetPoint("TOPLEFT", CONTENT_X, -42)
	local rule = frame:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(1, 0.82, 0, 0.25)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", CONTENT_X, -66)
	rule:SetPoint("RIGHT", -14, 0)
	for _, group in ipairs(NAV_GROUPS) do
		BuildGroup(group)
	end
	Settings.LayoutNav()
	-- The real bags close when the window opens (the redesign: Your Bags shows them, sorted); the player may open
	-- them again. Nothing new sorts until the window closes.
	frame:SetScript("OnShow", function()
		ns.Rules.UndoStart() -- Undo and Redo last as long as the window is open
		ns.AutoSort.WindowOpened()
		if CloseAllBags then
			CloseAllBags()
		end
		Settings.Refresh()
	end)
	frame:SetScript("OnHide", function()
		for _, group in ipairs(NAV_GROUPS) do
			for _, name in ipairs(group.items) do
				local def = pageDefs[name]
				if def and def.onWindowHide then
					def.onWindowHide()
				end
			end
		end
		ns.Rules.UndoStop()
		ns.AutoSort.WindowClosed()
	end)
	ShowTab("Order")
end

local function RunRefreshers(page)
	for _, f in ipairs(page.refreshers or {}) do
		f()
	end
end

function Settings.Refresh()
	if not frame or not frame:IsShown() then
		return
	end
	RefreshNav()
	for name, page in pairs(pages) do
		if page:IsShown() then
			local def = pageDefs[name]
			if def and def.refresh then
				def.refresh(page)
			else
				RunRefreshers(page)
			end
		end
	end
end

-- One section, if it's the one showing (the test bench after a sort).
function Settings.RefreshPage(name)
	if frame and frame:IsShown() and pages[name] and pages[name]:IsShown() then
		RunRefreshers(pages[name])
	end
end

-- Item names that weren't loaded yet: relabel in place.
function Settings.RefreshNames()
	if not frame or not frame:IsShown() then
		return
	end
	if pages.Order:IsShown() then
		ns.Order.Refresh()
	end
end

-- Where the window goes: where it was dragged (DisorderItemManagerDB.settingsPos), else the middle of the screen.
local function Place()
	frame:ClearAllPoints()
	local pos = DisorderItemManagerDB.settingsPos
	if pos then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
	else
		frame:SetPoint("CENTER")
	end
end

-- tab: a section name; nil keeps the last one (Order the first time). Not in combat: the window closes in combat,
-- and the gear shows red then (SortButton.lua).
function Settings.Open(tab)
	if InCombatLockdown() then
		return
	end
	if not frame then
		Build()
	end
	local wasShown = frame:IsShown()
	frame:Show()
	ShowTab(tab or Settings.currentTab or "Order")
	if not wasShown then
		Place()
	end
end

-- The gear on the bag and /dim: the settings at Ordering (user, 2026-11-25: one place to arrange).
function Settings.OpenDefault()
	Settings.Open("Order")
end

-- /dim: close it if open, else open it. In combat it answers in chat, where it was typed (user, 2026-12-01: the
-- buttons in the bag show red instead).
function Settings.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	elseif InCombatLockdown() then
		Print("settings are closed during combat.")
	else
		Settings.OpenDefault()
	end
end
