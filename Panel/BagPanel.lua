-- BagPanel: the panel beside the bag (the bag customizer, step 2, 2026-12-15), titled Disorder:
-- a tall panel left of the Combined Backpack with three views under tabs, Sorting (SortingView.lua), Options
-- (Options.lua) and Saves (SavesView.lua), and any another addon adds (Panel.AddView); Undo and Redo on Sorting.
-- - Opened by the gear on the bag and /dim, the bag with it; closes with the bag, and in combat.
-- - Its bottom sits just above the profession bag windows Blizzard puts left of the bag, or level with the bag's
--   bottom if there are none ("move down if no trade bag"); it grows upward with the Sorting list, to a margin under
--   the screen's top, then the list scrolls. One height for every view (step 5a, 2026-12-16).
-- - Every change to the order, from anywhere (an edit, Undo, Load, Reset), lays the open bag out again
--   (BagView.LayOutNow) and redraws; while Sorting shows, the bag shows every group's borders (Display.SetEditing).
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
local SIDE_GAP = 6    -- between the panel and the bag
local TOP_MARGIN = 60 -- kept clear under the screen's top (screen pixels)
local MIN_H = 160
local OPTIONS_H = 380 -- the Options view's own height: the panel is never shorter while it might show

local frame
local view = "Order"  -- the view showing: Order, Options or Load (step 5a, 2026-12-16), or one another addon added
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
	-- One height for the three views (the same window): the Order view's, at least Options'; Load scrolls in it.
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

local function HeaderButton(text, width)
	local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	return b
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
	-- Tabs on the left, the current one lit; Undo and Redo on the right (user, 2026-12-15).
	frame.tabs = {}
	local x = PAD
	-- Named Sorting, Options and Saves (user, 2026-12-16); known inside as Order, Options and Load.
	for _, tab in ipairs({ { "Order", 64, L("SortingTab") }, { "Options", 66, "Options" }, { "Load", 54, L("SavesTab") } }) do
		local b = HeaderButton(tab[3], tab[2])
		b:SetPoint("TOPLEFT", x, -34)
		frame.tabs[tab[1]] = b
		x = x + tab[2] + 4
	end
	for name, b in pairs(frame.tabs) do
		b:SetScript("OnClick", function()
			Panel.ShowView(name)
		end)
	end
	frame.redo = HeaderButton(L("RedoButton"), 54)
	frame.redo:SetPoint("TOPRIGHT", -PAD, -34)
	frame.redo:SetScript("OnClick", function()
		if not InCombatLockdown() then
			ns.Undo.Redo()
		end
	end)
	frame.undo = HeaderButton(L("UndoButton"), 54)
	frame.undo:SetPoint("RIGHT", frame.redo, "LEFT", -4, 0)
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

	pages.Order = ns.SortingView.Build(frame, PAD, HEADER, W)
	-- Options and Load (step 5a): pages over the same place as the list; then any another addon added (AddView).
	for _, name in ipairs({ "Options", "Load" }) do
		MakePage(name)
	end
	frame.pages = pages
	ns.Options.Build(pages.Options)
	ns.SavesView.Build(pages.Load)
	for _, v in ipairs(extraViews) do
		v.build(MakePage(v.name))
	end
	-- Opening: the palette shown with it, then the Sorting view, which draws everything once (editing on, the list,
	-- the palette's chips).
	frame:SetScript("OnShow", function()
		ns.Undo.Start()
		ns.Custom.ReadAgain() -- a tooltip read short earlier: read again, the bag laid out again if any changed
		ns.BagBorders.Point(nil) -- a group lit by the pointer crossing the bag on its way here: out now, not a moment later
		ns.Palette.Open()
		Panel.ShowView("Order")
	end)
	frame:SetScript("OnHide", function()
		ns.SortingView.Stop()
		if ns.Popup.IsOpen() then
			ns.Popup.Close() -- a combine still being asked, or a Custom being typed: cancelled
		end
		ns.SortingView.Closed()
		ns.SavesView.Close() -- a preview put back, discarded saves gone for good
		ns.Palette.Close()
		ns.Undo.Stop()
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
	if view == "Load" then
		ns.SavesView.Refresh()
	elseif view == "Options" then
		ns.Options.RefreshPage(pages.Options)
	end
end

-- Switch the view (the header's tabs). Options and Saves show the player's real settings on the bag, so a switch or
-- a save shows as it is (user, 2026-12-16); Sorting shows every group, as editing does. The palette dims off Order: nothing
-- drops on Options or Load (picking something up switches back).
function Panel.ShowView(name)
	if not (frame and pages[name]) then
		return
	end
	if view ~= name then
		if view == "Order" then
			ns.SortingView.Stop()
		elseif view == "Load" then
			ns.SavesView.Leave()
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
	-- Only Sorting edits the bag (every group shown, a white Glow if borders are off). Options and Saves show the real setup,
	-- since there you judge what a setting or a save looks like (user, 2026-12-16: Saves showed Glass for a setup
	-- with no borders).
	ns.Display.SetEditing(name == "Order")
	ns.Palette.SetDimmed(name ~= "Order")
	-- Undo and Redo are for order edits: only on Sorting (step 5b; Load and Reset aren't steps, user 2026-12-16).
	frame.undo:SetShown(name == "Order")
	frame.redo:SetShown(name == "Order")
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

-- Is the pointer over the panel (a drag let go off it removes, or deletes a save)?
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

-- After any change to the order: once, a frame later, the bag laid out again and the list redrawn (and the window's
-- own, if it's open too).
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
	Panel.Close() -- closed in combat, as the window is
end)
