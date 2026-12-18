-- SavesView: the bag panel's Saves tab (the bag customizer's step 5a, 2026-12-16, then called the Load
-- view). The saves (Saves.lua), pinned first, as rows in the Sorting view's style,
-- each with three icons for whose save it is (CharacterIcons.lua: user, item icons "won't mean anything to anyone").
-- The Sorting view's metaphor (user):
-- - Point at a save: the bag lays itself out in that order and its options (Preview.lua: nothing saved, nothing moves,
--   no Undo step), "Preview: ..." over it (user, 2026-12-16: no outline round the bag, the items moving and the tag are
--   enough); moving off puts it back.
-- - Click: load it (no Load button: the preview shows it already). Not an Undo step (step 5b): what was in use is
--   saved first, the way back.
-- - Drag off the panel: delete it, the copy red and reading Delete (DragCopy), as Order's remove. The
--   row stays greyed; a click brings it back, until the panel closes (Saves.PurgeDeleted).
-- - Right-click: pin or unpin. One pin, as before (several maybe later, user).
-- The tooltip says the rest; no paragraph on the page.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Saves/SavesView.lua"] = true -- see ns.FILES (Core.lua)
local SavesView = {}
ns.SavesView = SavesView
local L = ns.L
local Look = ns.Look

local ROW_H, ROW_GAP = Look.ROW.H, Look.ROW.GAP -- as the Sorting view's rows
local ROW_W, BAR_W = 306, 24 -- the rows' width with no scroll bar, and what the bar takes
local CLICK_GUARD = 0.3 -- clicks right after the list redrew are ignored (rows may have moved)

local page, scroll, child, bar
local rows = {}
local pd         -- the press on a row that may become a drag (PressDrag.New, made with the page)
local dragging   -- the row being dragged off
local hovered    -- the row under the pointer
local redrawn = 0 -- rows shift after a load: clicks right after a redraw are ignored (a double-click would load
                  -- the save just made)

-- Words -----------------------------------------------------------------------------------------------------------

local function Kind(entry)
	if entry.kind == "created" then
		return L("EntryCreated")
	end
	return L("EntrySnapshot")
end

-- A row's title: whose save it is, the full name (its kind, Snapshot or Created, isn't shown: user, 2026-12-16). A save
-- with no name: its kind.
local function Title(entry)
	return entry.character or Kind(entry)
end

local function When(entry)
	return ns.Saves.ShortTime(entry.time)
end

-- Point at a save: the bag laid out as it would make it; nil: as it is.
local function Preview(entry)
	ns.SavePreview.Show(entry, entry and ("Preview: " .. Title(entry) .. ", " .. When(entry)))
end

-- The tooltip -----------------------------------------------------------------------------------------------------

local function ShowTip(row)
	local e = row.entry
	if not e or dragging then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_LEFT")
	-- What to do, a line each (user, 2026-12-16: the sentences before were "vague and abstract"); only what works on
	-- this save: one in use has nothing to preview or apply, a deleted one only comes back.
	GameTooltip:SetText(Title(e), 1, 0.82, 0, 1, true)
	if e.deleted then
		GameTooltip:AddLine("Left click to keep", 1, 1, 1)
		GameTooltip:Show()
		return
	end
	if not ns.Saves.IsCurrent(e) then
		GameTooltip:AddLine("Hover to preview", 1, 1, 1)
		GameTooltip:AddLine("Left click to apply", 1, 1, 1)
	end
	GameTooltip:AddLine(e.pinned and "Right click to unpin" or "Right click to pin", 1, 1, 1)
	GameTooltip:AddLine("Drag out to delete", 1, 1, 1)
	GameTooltip:Show()
end

local HideTip = ns.Tooltip.Hide

-- Rows ------------------------------------------------------------------------------------------------------------

local function Changed()
	SavesView.Refresh()
end

local Rim = Look.Rim

local function Draw(row, e, previous)
	row.entry = e
	row:SetAlpha(1)
	if not e then
		ns.CharacterIcons.Paint(row.pics, { false, false, false })
		Look.PlateStyle(row, "dim", row.title)
		row.title:SetText("Nothing saved yet.")
		row.info:SetText("")
		row.tag:SetText("")
		return
	end
	ns.CharacterIcons.Paint(row.pics, ns.CharacterIcons.Of(e))
	row.title:SetText(Title(e))
	local tag = ""
	if e.deleted then
		tag = "Deleted"
	elseif ns.Saves.IsCurrent(e) then
		tag = "|cff66ff66" .. L("SaveInUse") .. "|r"
	elseif e == previous then
		tag = "|cff9ad1ff" .. L("SaveBefore") .. "|r"
	end
	row.tag:SetText(tag)
	-- The time and the size (user, 2026-12-16: the count says more than Snapshot or Created, which aren't shown).
	row.info:SetText(When(e) .. " · " .. ns.Saves.VersionSummary(e))
	if e.deleted then
		row.plate:SetColorTexture(0.06, 0.06, 0.07, 0.8)
		Rim(row, 0.22, 0.21, 0.2, 1)
		row.title:SetTextColor(0.45, 0.45, 0.45)
		row:SetAlpha(0.6)
	elseif e.pinned then
		row.plate:SetColorTexture(0.2, 0.17, 0.06, 0.92)
		Rim(row, 1, 0.82, 0, 1) -- gold: pinned
		row.title:SetTextColor(1, 1, 1)
	else
		Look.PlateStyle(row, "normal", row.title)
	end
end

local function Load(row)
	local e = row.entry
	if not e or GetTime() - redrawn < CLICK_GUARD then
		return
	end
	if e.deleted then
		ns.Saves.UndeleteVersion(e)
		Changed()
		return
	end
	if ns.Saves.IsCurrent(e) or InCombatLockdown() then
		return
	end
	ns.SavePreview.Forget() -- what it showed becomes the real setup; the change lays the bag out (BagPanel's watch)
	ns.Saves.LoadVersion(e)
	ns.Display.PreviewOptions(nil)
	Changed()
end

local function Pin(row)
	local e = row.entry
	if not e or e.deleted then
		return
	end
	if e.pinned then
		ns.Saves.Unpin(e)
	else
		ns.Saves.Pin(e) -- one pin: this replaces any other
	end
	Changed()
	ShowTip(row)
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
	end, label = Title(row.entry), colour = Look.NEUTRAL, like = row })
	row:SetAlpha(0.3)
end

-- Let go: a save dragged off the panel is deleted (Undo-able: it shows greyed until the panel closes); a click
-- loads it.
local function Release(row, dragged)
	if dragged then
		local out = Out()
		dragging = nil
		ns.DragCopy.Hide()
		if out and row.entry and not row.entry.deleted then
			ns.Saves.DeleteVersion(row.entry)
		end
		Changed()
	else
		Load(row)
	end
end

local function Enter(row)
	hovered = row
	ShowTip(row)
	local e = row.entry
	local pressed = pd and pd.Pressed()
	if not dragging and not pressed and e and not e.deleted and not ns.Saves.IsCurrent(e) then
		Preview(e)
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
	row.saveRow = true -- for Tests/setup_check.lua
	row:SetSize(ROW_W, ROW_H)
	-- Its hit area reaches half the gap above and below, so the pointer moving from save to save is always on one: in
	-- the gap, the bag went back to the real order for a moment, a flicker.
	local reach = math.ceil(ROW_GAP / 2)
	row:SetHitRectInsets(0, 0, -reach, -reach)
	row:RegisterForClicks("AnyUp")
	Look.MakePlate(row)
	Look.MakePics(row)
	row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.title:SetPoint("TOPLEFT", Look.ROW.TEXT_X, -4)
	-- Active or Previous, or Deleted: at the title line's end (user's screenshot, 2026-12-16: on the line under
	-- it, the size was cut off).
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
	row:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and not pd.Pressed() and not GetCursorInfo() then
			pd.Press(self)
		elseif button == "RightButton" and not pd.Pressed() then
			Pin(self)
		end
	end)
	row:SetScript("OnEnter", Enter)
	row:SetScript("OnLeave", Leave)
	rows[i] = row
	return row
end

-- Building and showing ------------------------------------------------------------------------------------------

function SavesView.Build(p)
	page = p
	-- A press on a save drags once the mouse moves a little (not a deleted one: a click brings that back), the copy
	-- red while it's off the panel; let go there, deleted. A click loads it.
	pd = ns.PressDrag.New(page, {
		canStart = function(row)
			return row.entry ~= nil and not row.entry.deleted
		end,
		start = DragStart,
		move = function()
			ns.DragCopy.Out(Out(), L("DiscardSave"))
		end,
		release = Release,
	})
	scroll = CreateFrame("ScrollFrame", "DisorderItemManagerBagPanelLoadScroll", page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", -2, 0)
	scroll:SetPoint("BOTTOMRIGHT", 0, 0)
	bar = scroll.ScrollBar or _G["DisorderItemManagerBagPanelLoadScrollScrollBar"]
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(ROW_W, 100)
	scroll:SetScrollChild(child)
	page.scroll = scroll
end

-- The saves as they stand: pinned first, then newest first; the scroll bar only when they don't fit.
function SavesView.Refresh()
	if not page then
		return
	end
	redrawn = GetTime()
	local list = ns.Saves.HistoryForDisplay()
	local previous = ns.Saves.PreviousSave()
	local n = math.max(1, #list)
	local need = n * (ROW_H + ROW_GAP) + ROW_GAP
	local fits = need <= (scroll:GetHeight() or 0)
	if bar then
		bar:SetShown(not fits)
	end
	-- The template puts the bar just outside the scroll frame's right edge: with it shown, the edge comes in to make room
	-- inside the panel, as the Sorting list's does (it sat on the panel's border: user's screenshot, 2026-12-17).
	scroll:SetPoint("BOTTOMRIGHT", fits and 0 or -22, 0)
	local w = fits and ROW_W or ROW_W - BAR_W
	child:SetSize(w, need)
	for i = 1, n do
		local row = Row(i)
		row:SetWidth(w)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(ROW_GAP + (i - 1) * (ROW_H + ROW_GAP)))
		Draw(row, list[i], previous)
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

-- The view goes (another tab): any drag dropped, the bag back to the real order.
function SavesView.Leave()
	if pd then
		pd.Cancel()
	end
	if dragging then
		dragging:SetAlpha(1)
		ns.DragCopy.Hide()
	end
	dragging, hovered = nil, nil
	HideTip()
	Preview(nil)
end

-- The panel closes: as leaving, and deleted saves go for good.
function SavesView.Close()
	SavesView.Leave()
	ns.Saves.PurgeDeleted()
end
