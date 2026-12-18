-- Names: a rule's name as the player reads it (an item, a flag, a group, a group/part, a Custom), and its icon for
-- items.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Names.lua"] = true -- see ns.FILES (Core.lua)
local Names = {}
ns.Names = Names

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

-- A group with a part of the same name ("Quest/Quest"): the part line says nothing the group line doesn't.
function Names.PartSameAsGroup(subKey)
	local c, sc = tostring(subKey):match("^(%d+):(%d+)$")
	if not c then
		return false
	end
	local group = C_Item.GetItemClassInfo(tonumber(c))
	return group ~= nil and C_Item.GetItemSubClassInfo(tonumber(c), tonumber(sc)) == group
end

-- A rule's name, and its icon for an item.
function Names.Rule(kind, key)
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
