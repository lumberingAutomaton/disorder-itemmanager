-- PressDrag: a press that becomes a drag, for the list's rows, the palette's chips and the profiles.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["UI/PressDrag.lua"] = true -- see ns.FILES (Core.lua)
local PressDrag = {}
ns.PressDrag = PressDrag

local DRAG_START = 5 -- pixels the mouse moves, pressed on a row or chip, before it drags

-- A press becomes a drag once the mouse has moved DRAG_START, and ends when the left button comes up, wherever the
-- mouse is (the pressed frame may not get the release). `owner` is a frame whose OnUpdate this takes while a press
-- lasts. how (each optional):
--   canStart(subject)          may this press start a drag now (asked each frame, once moved far enough)
--   start(subject)             the drag begins
--   move(subject)              every frame while dragging, the first one included
--   release(subject, dragged)  the button came up: after a drag, or a click
-- Returns: Press(subject) to begin one, Release() to end it now as if let go, Cancel() to drop it with no release,
-- Pressed() (the subject, or nil), Dragging().
function PressDrag.New(owner, how)
	local press -- { subject, x, y, started }
	local handle = {}
	local function Finish(release)
		owner:SetScript("OnUpdate", nil)
		local p = press
		press = nil
		if p and release and how.release then
			how.release(p.subject, p.started)
		end
	end
	local function Update()
		if not IsMouseButtonDown("LeftButton") then
			Finish(true)
			return
		end
		if not press.started then
			local x, y = GetCursorPosition()
			if math.abs(x - press.x) + math.abs(y - press.y) < DRAG_START then
				return
			end
			if how.canStart and not how.canStart(press.subject) then
				return
			end
			press.started = true
			if how.start then
				how.start(press.subject)
			end
		end
		if press and how.move then
			how.move(press.subject)
		end
	end
	function handle.Press(subject)
		local x, y = GetCursorPosition()
		press = { subject = subject, x = x, y = y }
		owner:SetScript("OnUpdate", Update)
	end
	function handle.Release()
		if press then
			Finish(true)
		end
	end
	function handle.Cancel()
		Finish(false)
	end
	function handle.Pressed()
		return press and press.subject
	end
	function handle.Dragging()
		return press ~= nil and press.started == true
	end
	return handle
end
