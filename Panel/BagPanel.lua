-- BagPanel: the panel beside the bag, titled with L("OrderPanel"): a tall panel left of the Combined Backpack with
-- three views under tabs, sorting (SortingView.lua), settings (Options.lua) and profiles (ProfilesView.lua), and any another
-- addon adds (Panel.AddView); undo and redo on the sorting view.
-- - Opened by the gear on the bag and /dim, the bag with it; closes with the bag, and in combat.
-- - Its bottom sits just above the profession bag windows Blizzard puts left of the bag, or level with the bag's
--   bottom if there are none ("move down if no trade bag"); it grows upward with the sorting view's list, to a margin
--   under the screen's top, then the list scrolls. One height for every view.
-- - Every change to the order, from anywhere (an edit, undo, loading a profile), lays the open bag
--   out again (BagView.LayOutNow) and redraws; while the sorting view shows, the bag shows every group's borders (Display.SetEditing).
-- The panel is the shell: it knows its views by their pages, not what's in them.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/BagPanel.lua"] = true -- see ns.FILES (Core.lua)
local Panel = {}
ns.BagPanel = Panel
local L = ns.L
local Look = ns.Look

local W = 330         -- the panel's width, in the bag's scale
local PAD = 10
local HEADER = 70     -- the title and the tab row
local GAP = 4         -- between header buttons
local BUTTON_ENDS = 24 -- a header button's width past its label
local SIDE_GAP = 6    -- between the panel and the bag
local TOP_MARGIN = 60 -- kept clear under the screen's top (screen pixels)
local MIN_H = 160
local OPTIONS_H = 510 -- the settings view's own height: the panel is never shorter while it might show

local frame
local view = "order"  -- the view showing: order, settings or profiles, or one another addon added
local pages = {}      -- each view's frame
local extraViews = {} -- views another addon added (Panel.AddView): { name, build }
local MakePage        -- below
local pending         -- a redraw asked for after a change, not done yet


-- Placement -----------------------------------------------------------------------------------------------------

-- Screen pixels of a frame's edge.
local function Screen(f, edge)
	local v = f and f[edge] and f[edge](f)
	return v and v * f:GetEffectiveScale()
end

-- Where the panel's bottom goes, in screen pixels: above the highest other bag window under the panel's span, or the
-- bag's bottom.
local function BottomLimit(bag)
	local bottom = Screen(bag, "GetBottom") or 0
	local right = Screen(bag, "GetLeft") or 0
	local left = right - (W + SIDE_GAP) * bag:GetEffectiveScale()
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f and f ~= bag and f:IsShown() then
			local fl, fr, ft = Screen(f, "GetLeft"), Screen(f, "GetRight"), Screen(f, "GetTop")
			if fl and fr and ft and fr > left and fl < right then
				bottom = math.max(bottom, ft + 4 * bag:GetEffectiveScale())
			end
		end
	end
	return bottom
end

local function Place()
	local bag = Look.Bag()
	if not (frame and bag and bag:IsShown()) then
		return
	end
	local scale = bag:GetEffectiveScale() / UIParent:GetEffectiveScale()
	frame:SetScale(scale)
	local eff = frame:GetEffectiveScale()
	local bagBottom = Screen(bag, "GetBottom") or 0
	local bottom = BottomLimit(bag)
	local top = (Screen(UIParent, "GetTop") or 0) - TOP_MARGIN
	local room = math.max(MIN_H, (top - bottom) / eff)
	local want = HEADER + ns.SortingView.ContentHeight() + PAD + 4
	-- One height for the three views (the same window): the sorting view's, at least the settings'; the
	-- profiles scroll in it.
	frame:SetHeight(math.max(MIN_H, math.min(math.max(want, OPTIONS_H), room)))
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMRIGHT", bag, "BOTTOMLEFT", -SIDE_GAP, (bottom - bagBottom) / eff)
	ns.SortingView.Fit(want <= room)
end

-- Building ------------------------------------------------------------------------------------------------------

-- A view's page, over the same place as the list.
function MakePage(name)
	local page = CreateFrame("Frame", nil, frame)
	page:SetPoint("TOPLEFT", PAD + 2, -HEADER - 4)
	page:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	page:Hide()
	pages[name] = page
	return page
end

-- A header button as wide as its label, plus room for the button's ends.
local function HeaderButton(text)
	local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	b:SetText(text)
	local width = math.ceil(b:GetTextWidth()) + BUTTON_ENDS
	b:SetSize(width, 22)
	return b, width
end

local function Build()
	if frame then
		return
	end
	frame = CreateFrame("Frame", "DisorderItemManagerBagPanel", UIParent, "BackdropTemplate")
	Panel.frame = frame
	frame:SetWidth(W)
	frame:SetHeight(MIN_H)
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	Look.StylePanel(frame)
	frame:Hide()

	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	frame.title:SetPoint("TOPLEFT", PAD + 2, -PAD)
	frame.title:SetText(L("OrderPanel"))
	-- The tabs on their own row, the current one lit; undo and redo on the title's line, at the right.
	frame.tabs = {}
	local x = PAD
	-- Each view's name inside, its label.
	for _, tab in ipairs({ { "order", L("SortingTab") }, { "settings", L("OptionsTab") }, { "profiles", L("ProfilesTab") } }) do
		local b, width = HeaderButton(tab[2])
		b:SetPoint("TOPLEFT", x, -34)
		frame.tabs[tab[1]] = b
		x = x + width + GAP
	end
	for name, b in pairs(frame.tabs) do
		b:SetScript("OnClick", function()
			Panel.ShowView(name)
		end)
	end
	frame.redo = HeaderButton(L("RedoButton"))
	frame.redo:SetPoint("TOPRIGHT", -PAD, -PAD + 3) -- centred on the title
	frame.redo:SetScript("OnClick", function()
		if not InCombatLockdown() then
			ns.Undo.Redo()
		end
	end)
	frame.undo = HeaderButton(L("UndoButton"))
	frame.undo:SetPoint("RIGHT", frame.redo, "LEFT", -GAP, 0)
	frame.undo:SetScript("OnClick", function()
		if not InCombatLockdown() then
			ns.Undo.Undo()
		end
	end)
	local rule = frame:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(1, 0.82, 0, 0.25)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", PAD, -HEADER + 6)
	rule:SetPoint("TOPRIGHT", -PAD, -HEADER + 6)

	pages.order = ns.SortingView.Build(frame, PAD, HEADER, W)
	-- The settings and the profiles: pages over the same place as the list; then any another addon added (AddView).
	for _, name in ipairs({ "settings", "profiles" }) do
		MakePage(name)
	end
	frame.pages = pages
	ns.Options.Build(pages.settings)
	ns.ProfilesView.Build(pages.profiles)
	for _, v in ipairs(extraViews) do
		v.build(MakePage(v.name))
	end
	-- Opening: the palette shown with it, then the sorting view, which draws everything once (editing on, the list,
	-- the palette's chips).
	frame:SetScript("OnShow", function()
		ns.Undo.Start()
		ns.Custom.ReadAgain() -- a tooltip read short earlier: read again, the bag laid out again if any changed
		ns.BagBorders.Point(nil) -- a group lit by the pointer crossing the bag on its way here: out now, not a moment later
		ns.Palette.Open()
		Panel.ShowView("order")
	end)
	frame:SetScript("OnHide", function()
		ns.SortingView.Stop()
		if ns.Popup.IsOpen() then
			ns.Popup.Close() -- a combine still being asked, or a custom rule being typed: cancelled
		end
		ns.SortingView.Closed()
		ns.ProfilesView.Close() -- a preview put back, deleted profiles gone for good
		ns.Palette.Close()
		ns.Display.SetEditing(false)
	end)
	local bag = Look.Bag()
	if bag and bag.HookScript then
		bag:HookScript("OnHide", function()
			frame:Hide()
		end)
	end
	-- Blizzard moving its bag windows (a profession bag's opening or closing): the panel's bottom with them.
	if _G.UpdateContainerFrameAnchors then
		hooksecurefunc("UpdateContainerFrameAnchors", function()
			if frame:IsShown() then
				Place()
			end
		end)
	end
end

-- Showing -------------------------------------------------------------------------------------------------------

function Panel.Refresh()
	if not (frame and frame:IsShown()) then
		return
	end
	frame.undo:SetEnabled(ns.Undo.CanUndo())
	frame.redo:SetEnabled(ns.Undo.CanRedo())
	ns.SortingView.Refresh()
	Place()
	ns.Palette.Refresh()
	if view == "profiles" then
		ns.ProfilesView.Refresh()
	elseif view == "settings" then
		ns.Options.RefreshPage(pages.settings)
	end
end

-- Switch the view (the header's tabs). The settings and the profiles show the player's real settings on the bag, so
-- a switch or a profile shows as it is; the sorting view shows every group, as editing does. The palette dims off the
-- sorting view: nothing drops on the others (picking something up switches back).
function Panel.ShowView(name)
	if not (frame and pages[name]) then
		return
	end
	if view ~= name then
		if view == "order" then
			ns.SortingView.Stop()
		elseif view == "profiles" then
			ns.ProfilesView.Leave()
		end
		view = name
	end
	for n, page in pairs(pages) do
		page:SetShown(n == name)
		local tab = frame.tabs[n] -- an added view has none
		if tab and n == name then
			tab:LockHighlight()
		elseif tab then
			tab:UnlockHighlight()
		end
	end
	-- Only the sorting view edits the bag (every group shown, a white glow if borders are off). The settings and the
	-- profiles show the real setup, since there you judge what a setting or a profile looks like.
	ns.Display.SetEditing(name == "order")
	ns.Palette.SetDimmed(name ~= "order")
	-- The undo and redo buttons are for order edits: only on the sorting view (loading a profile isn't a step).
	frame.undo:SetShown(name == "order")
	frame.redo:SetShown(name == "order")
	Panel.Refresh()
end

function Panel.View()
	return view
end

-- A view of another addon's (a hook for outside tools): no tab, opened by name (Panel.OpenView); the tabs leave it.
-- build(page) fills its page.
function Panel.AddView(name, build)
	extraViews[#extraViews + 1] = { name = name, build = build }
	if frame then
		build(MakePage(name))
	end
end

function Panel.HasView(name)
	for _, v in ipairs(extraViews) do
		if v.name == name then
			return true
		end
	end
	return false
end

-- Open the panel (the bag with it) on that view.
function Panel.OpenView(name)
	Panel.Open()
	if Panel.IsOpen() then
		Panel.ShowView(name)
	end
end

-- The gear and /dim: open it, the bag too if it's closed. Not in combat (the gear shows red then).
function Panel.Open()
	if InCombatLockdown() or not Look.Bag() then
		return
	end
	Build()
	ns.BagView.FirstOpen() -- the first open ever turns Blizzard's Combined Backpack on
	if not Look.Bag():IsShown() and OpenAllBags then
		OpenAllBags()
	end
	if Look.Bag():IsShown() then
		frame:Show()
	end
end

function Panel.Close()
	if frame then
		frame:Hide()
	end
end

-- Is the pointer over the panel (a drag let go off it removes, or deletes a profile)?
function Panel.IsMouseOver()
	return frame ~= nil and frame:IsMouseOver()
end

function Panel.IsOpen()
	return frame ~= nil and frame:IsShown()
end

function Panel.Toggle()
	if Panel.IsOpen() then
		Panel.Close()
	elseif InCombatLockdown() then
		ns.Print(L("OrderPanel") .. " is closed during combat.")
	else
		Panel.Open()
	end
end

-- After any change to the order: once, a frame later, the bag laid out again and the panel redrawn.
ns.Rules.Watch(function()
	if pending or not Panel.IsOpen() then
		return
	end
	pending = true
	C_Timer.After(0, function()
		pending = nil
		if not Panel.IsOpen() then
			return
		end
		ns.BagView.LayOutNow()
		Panel.Refresh()
	end)
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
	Panel.Close() -- closed in combat
end)
