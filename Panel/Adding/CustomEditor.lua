-- CustomEditor: the custom rule chip let go on the list: a small editor beside the pointer (a popup:
-- Popup.lua) in place of the menu. Searching the name and/or the tooltip; starts with, contains, ends with; how many
-- items match, marked in the bag while typing; its add button. Cancelled as the menu is: a click outside,
-- right-click on it, or Escape.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Adding/CustomEditor.lua"] = true -- see ns.FILES (Core.lua)
local CustomEditor = {}
ns.CustomEditor = CustomEditor
local N, L = ns.Noun, ns.L

local EDITOR_W, EDITOR_LABEL_W, EDITOR_BOX_W, EDITOR_ROW = 300, 84, 186, 26
local EDITOR_BOXES = { { "starts", "Starts with" }, { "contains", "Contains" }, { "ends", "Ends with" } }

local editor     -- the frame, made the first time
local previewKey -- the custom rule being typed: the bag marks what it would take

local Trace = ns.Trace -- Core/Trace.lua

-- The preview ----------------------------------------------------------------------------------------------------

-- The items the custom rule being typed would sort if it were added where it was dropped, marked in the bag
-- (BagBorders.Mark), and how many (an item a higher entry sorts isn't its, so it isn't marked or counted).
local function MarkMatches()
	if not editor:IsShown() then
		return 0 -- its boxes being emptied as it opens
	end
	local list = previewKey and ns.Adding.WithAdded(editor.target, { kind = "custom", key = previewKey })
	local taken, count = {}, 0
	if list then
		ns.Rules.TryOrder(list, function()
			for _, item in ipairs((ns.BagView.LaidOut())) do
				local levels, winner = ns.Place.Explain(item)
				if levels[winner].kind == "custom" and levels[winner].key == previewKey then
					taken[item] = true
					count = count + 1
				end
			end
		end)
	end
	ns.BagBorders.Mark(list and function(item) return taken[item] end or nil)
	return count
end

-- The editor ------------------------------------------------------------------------------------------------------

-- The custom rule the editor describes now: its key, or nil when no box or no tick is filled in.
local function EditorKey()
	local spec = { name = editor.name:GetChecked(), tooltip = editor.tooltip:GetChecked() }
	for _, b in ipairs(EDITOR_BOXES) do
		spec[b[1]] = editor.boxes[b[1]]:GetText()
	end
	local key = ns.Custom.Key(spec)
	return ns.Custom.Parse(key) and key or nil
end

-- Is a custom rule that matches the same items already in the order? Case doesn't count: matching ignores it.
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

-- After every keystroke and tick: what matches, marked in the bag and counted; the add button only for a new
-- custom rule.
local function Update()
	local key = EditorKey()
	local taken = key ~= nil and CustomTaken(key)
	previewKey = key
	local count = MarkMatches()
	if not key then
		editor.count:SetText("Type in a box to find items.")
	elseif taken then
		editor.count:SetText("This one is already in " .. N("OrderPanel") .. ".")
	else
		editor.count:SetText(count == 1 and "1 item matches." or (count .. " items match."))
	end
	editor.add:SetEnabled(key ~= nil and not taken)
end

-- Closing (Popup.Close): the preview goes, typing never stays caught in a hidden box, whoever opened it is told.
local function Closed()
	previewKey = nil
	for _, box in pairs(editor.boxes) do
		box:ClearFocus()
	end
	editor:Hide()
	ns.BagBorders.Mark(nil)
	local onClose = editor.target and editor.target.onClose
	if onClose then
		editor.target.onClose = nil
		onClose()
	end
end

local function AddIt()
	local key = editor.add:IsEnabled() and EditorKey()
	local t = editor.target
	if not key or not t then
		return
	end
	ns.Popup.Close()
	Trace("bag:", "custom added", key, t.type, t.at or t.pos)
	ns.Adding.Add(t, { kind = "custom", key = key })
end

local function Build()
	editor = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	ns.Popup.Prepare(editor)
	editor:EnableMouse(true) -- a click on it isn't a click outside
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
	-- Where to search: the name, the tooltip.
	local y = -26
	Label("Look in", y - 2)
	local function Tick(text, x)
		local check = CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
		check:SetSize(24, 24)
		check:SetPoint("TOPLEFT", 10 + EDITOR_LABEL_W + x, y)
		check:SetScript("OnClick", Update)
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
		box:SetScript("OnTextChanged", Update)
		box:SetScript("OnEnterPressed", AddIt)
		box:SetScript("OnEscapePressed", ns.Popup.Cancel)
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
	editor.add:SetScript("OnClick", AddIt)
	editor:SetSize(EDITOR_W, -y + 22 + 10)
	-- Right-click on the editor cancels it.
	editor:SetScript("OnMouseDown", function(_, button)
		if button == "RightButton" then
			ns.Popup.Cancel()
		end
	end)
	editor:Hide()
	CustomEditor.frame = editor -- for Tests/setup_check.lua
end

-- The editor for a custom rule let go on `t`: empty, Name ticked, beside the pointer, the first box ready to type in.
function CustomEditor.Show(t)
	if not editor then
		Build()
	end
	ns.Custom.ReadAgain() -- what it previews read fresh (Custom.lua, "Reading again")
	editor.target = t
	editor.head:SetText(t.type == "onto" and "Add a " .. L("CustomRule") .. " to this entry:"
		or "New " .. L("CustomRule") .. " entry here:")
	editor.name:SetChecked(true)
	editor.tooltip:SetChecked(false)
	for _, box in pairs(editor.boxes) do
		box:SetText("")
	end
	ns.Popup.Open(editor, Closed)
	editor.first:SetFocus()
	Update()
	Trace("bag:", "custom editor open", t.type, t.at or t.pos)
end
