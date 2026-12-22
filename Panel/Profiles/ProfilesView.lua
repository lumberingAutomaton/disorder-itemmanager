-- ProfilesView: the bag panel's profiles view. The profiles (Profiles.lua), this character's first and highlighted, then the
-- rest most recently used first, as rows in the sorting view's style: one class icon per class using it
-- (CharacterIcons.lua), its name, when it last changed and its size. The copy and new buttons at the
-- top right.
-- - Point at a profile: the bag lays itself out by it, order and options (Preview.lua: nothing saved, nothing moves),
--   "Preview: ..." over it; moving off puts it back.
-- - Click: this character switches to it (no load button: the preview shows it already). Not an undo step: nothing is
--   lost. Click this character's own: rename it, in place.
-- - The copy and new buttons make a profile, switch to it and open its name for typing, the default selected: no name is ever
--   asked for.
-- - Drag off the panel: delete it, the copy red and reading L("DeleteProfile") (DragCopy); the row stays greyed, a
--   click brings it back, until the panel closes (Profiles.PurgeDeleted). A profile any character uses can't be: the
--   copy goes grey and says who (L("InUseBy")) on two lines in place of its icons, and letting go leaves it.
-- The tooltip says the rest; no paragraph on the page.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Profiles/ProfilesView.lua"] = true -- see ns.FILES (Core.lua)
local ProfilesView = {}
ns.ProfilesView = ProfilesView
local L = ns.L
local Look = ns.Look

local ROW_H, ROW_GAP = Look.ROW.H, Look.ROW.GAP -- as the sorting view's rows
local ROW_W, BAR_W = 306, 24 -- the rows' width with no scroll bar, and what the bar takes
local TOP = 28 -- the strip over the list, for the copy and new buttons
local CLICK_GUARD = 0.3 -- clicks right after the list redrew are ignored (rows may have moved)

local page, scroll, child, bar
local rows = {}
local pd         -- the press on a row that may become a drag (PressDrag.New, made with the page)
local dragging   -- the row being dragged off
local hovered    -- the row under the pointer
local redrawn = 0 -- rows shift after a switch: clicks right after a redraw are ignored (a double-click would switch
                  -- again)

-- Words -----------------------------------------------------------------------------------------------------------

local function When(p)
	return ns.Profiles.ShortTime(p.changed)
end

-- Point at a profile: the bag laid out as it would make it; nil: as it is.
local function Preview(p)
	ns.ProfilePreview.Show(p, p and ("Preview: " .. p.name))
end

local function IsCurrent(p)
	return p ~= nil and p == ns.Profiles.Current()
end

-- The tooltip -----------------------------------------------------------------------------------------------------

local function ShowTip(row)
	local p = row.entry
	if not p or dragging then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_LEFT")
	GameTooltip:SetText(p.name, 1, 0.82, 0, 1, true)
	local users = ns.Profiles.Users(p)
	if #users > 0 then
		GameTooltip:AddLine(table.concat(users, ", "), 0.8, 0.8, 0.8, true)
	end
	-- What to do, a line each, plainly; only what works on this one.
	if p.deleted then
		GameTooltip:AddLine("Left click to keep", 1, 1, 1)
	elseif IsCurrent(p) then
		GameTooltip:AddLine("Left click to rename", 1, 1, 1)
	else
		GameTooltip:AddLine("Hover to preview", 1, 1, 1)
		GameTooltip:AddLine("Left click to load", 1, 1, 1)
	end
	if not p.deleted and #users == 0 then
		GameTooltip:AddLine("Drag out to delete", 1, 1, 1)
	end
	GameTooltip:Show()
end

local HideTip = ns.Tooltip.Hide

-- Renaming ------------------------------------------------------------------------------------------------------------

local function EndRename(row, keep)
	local edit = row.edit
	if not edit:IsShown() then
		return
	end
	edit:Hide()
	row.title:Show()
	if keep and row.entry then
		ns.Profiles.Rename(row.entry, edit:GetText())
	end
	ProfilesView.Refresh()
end

-- The row's name made a box to type in, the name selected: Enter or clicking away keeps it, Escape puts it back.
local function StartRename(row)
	local p = row.entry
	if not p then
		return
	end
	HideTip()
	row.title:Hide()
	row.edit:SetText(p.name)
	row.edit:Show()
	row.edit:SetFocus()
	row.edit:HighlightText()
end

-- Rows ------------------------------------------------------------------------------------------------------------

local Rim = Look.Rim

local function Draw(row, p)
	row.entry = p
	row:SetAlpha(1)
	if not p then
		ns.CharacterIcons.Paint(row.pics, { false, false, false })
		Look.PlateStyle(row, "dim", row.title)
		row.title:SetText("No profiles yet.")
		row.info:SetText("")
		row.tag:SetText("")
		return
	end
	ns.CharacterIcons.Paint(row.pics, ns.CharacterIcons.Of(p))
	row.title:SetText(p.name)
	row.tag:SetText(p.deleted and "Deleted" or "")
	row.info:SetText(When(p) .. " · " .. ns.Profiles.Summary(p))
	if p.deleted then
		row.plate:SetColorTexture(0.06, 0.06, 0.07, 0.8)
		Rim(row, 0.22, 0.21, 0.2, 1)
		row.title:SetTextColor(0.45, 0.45, 0.45)
		row:SetAlpha(0.6)
	elseif IsCurrent(p) then
		row.plate:SetColorTexture(0.2, 0.17, 0.06, 0.92)
		Rim(row, 1, 0.82, 0, 1) -- gold: this character's
		row.title:SetTextColor(1, 1, 1)
	else
		Look.PlateStyle(row, "normal", row.title)
	end
end

local function Click(row)
	local p = row.entry
	if not p or GetTime() - redrawn < CLICK_GUARD then
		return
	end
	if p.deleted then
		ns.Profiles.Undelete(p)
		ProfilesView.Refresh()
		return
	end
	if IsCurrent(p) then
		StartRename(row)
		return
	end
	if InCombatLockdown() then
		return
	end
	ns.ProfilePreview.Forget() -- what it showed becomes the real setup; the change lays the bag out (BagPanel's watch)
	ns.Profiles.Load(p)
	ns.Display.PreviewOptions(nil)
	ProfilesView.Refresh()
end

local function Out()
	return not ns.BagPanel.IsMouseOver()
end

local function DragStart(row)
	dragging = row
	HideTip()
	Preview(nil)
	local specs = ns.CharacterIcons.Of(row.entry)
	ns.DragCopy.Show({ icons = function(pics)
		ns.CharacterIcons.Paint(pics, specs)
	end, label = row.entry.name, colour = Look.NEUTRAL, like = row })
	row:SetAlpha(0.3)
end

-- Outside the panel: red and L("DeleteProfile"), or grey and who uses it.
local function DragMove()
	local users = dragging and dragging.entry and ns.Profiles.Users(dragging.entry) or {}
	if #users > 0 then
		ns.DragCopy.Out(Out(), L("InUseBy"), true, users)
	else
		ns.DragCopy.Out(Out(), L("DeleteProfile"))
	end
end

-- Let go: off the panel, deleted (undoable: it shows greyed until the panel closes), unless a character uses it; a
-- click switches to it.
local function Release(row, dragged)
	if dragged then
		local out = Out()
		dragging = nil
		ns.DragCopy.Hide()
		if out and row.entry and not row.entry.deleted then
			ns.Profiles.Delete(row.entry)
		end
		ProfilesView.Refresh()
	else
		Click(row)
	end
end

local function Enter(row)
	hovered = row
	ShowTip(row)
	local p = row.entry
	local pressed = pd and pd.Pressed()
	if not dragging and not pressed and p and not p.deleted and not IsCurrent(p) then
		Preview(p)
	elseif not dragging and not pressed then
		Preview(nil)
	end
end

-- Leaving a row: the real order back, unless the pointer is on another row by the next frame (no flicker between).
local function Leave(row)
	HideTip(row)
	if hovered == row then
		hovered = nil
	end
	C_Timer.After(0, function()
		if not hovered and not dragging then
			Preview(nil)
		end
	end)
end

local function Row(i)
	if rows[i] then
		return rows[i]
	end
	local row = CreateFrame("Button", nil, child)
	row.profileRow = true -- for Tests/setup_check.lua
	row:SetSize(ROW_W, ROW_H)
	-- Its hit area reaches half the gap above and below, so the pointer moving from row to row is always on one: in
	-- the gap, the bag went back to the real order for a moment, a flicker.
	local reach = math.ceil(ROW_GAP / 2)
	row:SetHitRectInsets(0, 0, -reach, -reach)
	row:RegisterForClicks("AnyUp")
	Look.MakePlate(row)
	Look.MakePics(row)
	row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.title:SetPoint("TOPLEFT", Look.ROW.TEXT_X, -4)
	-- Deleted: at the title line's end (on the line under it, the size was cut off).
	row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.tag:SetPoint("TOPRIGHT", -6, -6)
	row.tag:SetJustifyH("RIGHT")
	row.title:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
	row.title:SetJustifyH("LEFT")
	row.title:SetWordWrap(false)
	row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.info:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
	row.info:SetPoint("RIGHT", -6, 0)
	row.info:SetJustifyH("LEFT")
	row.info:SetWordWrap(false)
	-- The name, made typeable to rename it.
	local edit = CreateFrame("EditBox", nil, row)
	edit:SetFontObject("GameFontHighlight")
	edit:SetPoint("TOPLEFT", row.title, "TOPLEFT", 0, 2)
	edit:SetPoint("RIGHT", -6, 0)
	edit:SetHeight(16)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(48)
	edit:Hide()
	edit:SetScript("OnEnterPressed", function() EndRename(row, true) end)
	edit:SetScript("OnEscapePressed", function() EndRename(row, false) end)
	edit:SetScript("OnEditFocusLost", function() EndRename(row, true) end)
	row.edit = edit
	row:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and not pd.Pressed() and not GetCursorInfo() then
			pd.Press(self)
		end
	end)
	row:SetScript("OnEnter", Enter)
	row:SetScript("OnLeave", Leave)
	rows[i] = row
	return row
end

-- Building and showing ------------------------------------------------------------------------------------------

-- A copy or a new profile: made, switched to, and its name opened for typing (it's the first row).
local function Make(fn)
	if InCombatLockdown() then
		return
	end
	ns.ProfilePreview.Forget()
	ns.Display.PreviewOptions(nil)
	if fn() then
		ProfilesView.Refresh()
		StartRename(rows[1])
	end
end

local function TopButton(text, width)
	local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	return b
end

function ProfilesView.Build(p)
	page = p
	-- A press on a profile drags once the mouse moves a little (not a deleted one: a click brings that back), the
	-- copy red while it's off the panel (grey if in use); let go there, deleted. A click switches to it.
	pd = ns.PressDrag.New(page, {
		canStart = function(row)
			return row.entry ~= nil and not row.entry.deleted
		end,
		start = DragStart,
		move = DragMove,
		release = Release,
	})
	page.new = TopButton(L("NewProfile"), 60)
	page.new:SetPoint("TOPRIGHT", -4, 0)
	page.new:SetScript("OnClick", function() Make(ns.Profiles.New) end)
	page.copy = TopButton(L("CopyProfile"), 60)
	page.copy:SetPoint("RIGHT", page.new, "LEFT", -4, 0)
	page.copy:SetScript("OnClick", function() Make(ns.Profiles.Copy) end)
	scroll = CreateFrame("ScrollFrame", "DisorderItemManagerBagPanelProfilesScroll", page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", -2, -TOP)
	scroll:SetPoint("BOTTOMRIGHT", 0, 0)
	bar = scroll.ScrollBar or _G["DisorderItemManagerBagPanelProfilesScrollScrollBar"]
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(ROW_W, 100)
	scroll:SetScrollChild(child)
	page.scroll = scroll
end

-- The profiles as they stand: this character's first, then the most recently used; the scroll bar only when they
-- don't fit.
function ProfilesView.Refresh()
	if not page then
		return
	end
	redrawn = GetTime()
	local list = ns.Profiles.List()
	local n = math.max(1, #list)
	local need = n * (ROW_H + ROW_GAP) + ROW_GAP
	local fits = need <= (scroll:GetHeight() or 0)
	if bar then
		bar:SetShown(not fits)
	end
	-- The template puts the bar just outside the scroll frame's right edge: with it shown, the edge comes in to make room
	-- inside the panel, as the sorting view's list does (or it sits on the panel's border).
	scroll:SetPoint("BOTTOMRIGHT", fits and 0 or -22, 0)
	local w = fits and ROW_W or ROW_W - BAR_W
	child:SetSize(w, need)
	for i = 1, n do
		local row = Row(i)
		row:SetWidth(w)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(ROW_GAP + (i - 1) * (ROW_H + ROW_GAP)))
		if not row.edit:IsShown() then
			Draw(row, list[i])
		end
		row:Show()
	end
	for i = n + 1, #rows do
		rows[i]:Hide()
		rows[i].entry = nil
	end
	if fits then
		scroll:SetVerticalScroll(0)
	end
end

-- The view goes (another tab): any drag dropped, a name being typed kept, the bag back to the real order.
function ProfilesView.Leave()
	if pd then
		pd.Cancel()
	end
	if dragging then
		dragging:SetAlpha(1)
		ns.DragCopy.Hide()
	end
	for _, row in ipairs(rows) do
		EndRename(row, true)
	end
	dragging, hovered = nil, nil
	HideTip()
	Preview(nil)
end

-- The panel closes: as leaving, and deleted profiles go for good.
function ProfilesView.Close()
	ProfilesView.Leave()
	ns.Profiles.PurgeDeleted()
end
