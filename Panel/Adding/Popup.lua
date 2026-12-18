-- Popup: a small window beside the pointer, one at a time: the drop menu (Menu.lua) or the Custom editor
-- (CustomEditor.lua). Under it, over everything else, a catcher: a click anywhere but the popup cancels it (user,
-- 2026-12-01: like a context menu at the pointer). Escape cancels too, and stops there, so the game's own Escape
-- doesn't close anything else.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Panel/Adding/Popup.lua"] = true -- see ns.FILES (Core.lua)
local Popup = {}
ns.Popup = Popup

local catcher
local open -- the popup shown: { frame, close }

local Trace = ns.Trace -- Core/Trace.lua

-- Close the popup that's open, if any: its own close runs (hides it, tidies up, tells whoever opened it).
function Popup.Close()
	local o = open
	open = nil
	if o then
		o.close()
	end
	if catcher then
		catcher:Hide()
	end
end

function Popup.Cancel()
	Trace("bag:", "menu cancelled")
	Popup.Close()
end

-- Is a popup open? Nothing new starts on the panel or the palette while one is (the catcher takes clicks elsewhere
-- anyway).
function Popup.IsOpen()
	return open ~= nil
end

local function Catcher()
	if not catcher then
		catcher = CreateFrame("Button", nil, UIParent)
		catcher:SetAllPoints(UIParent)
		catcher:SetFrameStrata("DIALOG")
		catcher:RegisterForClicks("AnyUp")
		catcher:SetScript("OnClick", Popup.Cancel)
		catcher:Hide()
		Popup.catcher = catcher -- for Tests/setup_check.lua
	end
	return catcher
end

-- A popup frame, as it's made: over the catcher, kept on screen, the popup look, Escape cancels.
function Popup.Prepare(f)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(Catcher():GetFrameLevel() + 10)
	f:SetClampedToScreen(true)
	ns.Look.StylePopup(f)
	f:EnableKeyboard(true)
	f:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false)
			Popup.Cancel()
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
end

-- Show `f` beside the pointer, a little up and to its right, as the popup; `close` hides it again (Popup.Close).
function Popup.Open(f, close)
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, y / scale + 32)
	open = { frame = f, close = close }
	Catcher():Show()
	f:Show()
end
