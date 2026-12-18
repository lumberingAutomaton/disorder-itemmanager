-- Tooltip: an entry's tooltip, shared by the sorting view's list and the palette's chips, and hiding it.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["UI/Tooltip.lua"] = true -- see ns.FILES (Core.lua)
local Tooltip = {}
ns.Tooltip = Tooltip

-- An entry's tooltip (the sorting view's list), or a palette chip's (Palette.lua, the same lines for what it would
-- take): its name; with more than one part, each on a line with its icon and how many different items of it the bag holds; the total; a hint.
function Tooltip.Entry(owner, anchor, title, parts, counts, total, hint)
	GameTooltip:SetOwner(owner, anchor)
	GameTooltip:SetText(title, 1, 0.82, 0, 1, true)
	if #parts > 1 then
		for k, p in ipairs(parts) do
			local name = p.icon and ("|T" .. p.icon .. ":16|t " .. p.label) or p.label
			local n = counts[k] or 0
			GameTooltip:AddDoubleLine(name, n > 0 and tostring(n) or "-", 1, 1, 1,
				n > 0 and 1 or 0.5, n > 0 and 1 or 0.5, n > 0 and 1 or 0.5)
		end
	end
	if total == 0 then
		GameTooltip:AddLine("None in your bag.", 0.5, 0.5, 0.5)
	else
		GameTooltip:AddLine(total .. " in your bag.", 0.6, 0.6, 0.6)
	end
	if hint then
		GameTooltip:AddLine(hint, 0.5, 0.5, 0.5, true)
	end
	GameTooltip:Show()
end

-- Hide the tooltip if this owns it (nil: whoever does).
function Tooltip.Hide(owner)
	if not owner or GameTooltip:GetOwner() == owner then
		GameTooltip:Hide()
	end
end
