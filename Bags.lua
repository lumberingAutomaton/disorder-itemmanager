-- Bags: read the bags into a list of slots, grouped into zones.
-- Zone "main" = the backpack and every general bag, in on-screen order (verified in game: backpack
-- slot 1 is top-left, the last bag's last slot bottom-right). Every special bag is its own zone
-- with a rule for what it accepts: a reagent bag takes crafting reagents; a profession bag (herb,
-- mining, soul, ...) takes items whose family matches its own. On Forever the reagent bag slot can
-- hold a profession bag (an herb bag, say), so a bag's type is read from the bag itself, never
-- assumed from its slot.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Bags.lua"] = true -- see ns.FILES (Core.lua) and the Files section
local Bags = {}
ns.Bags = Bags

local FIRST_BAG = Enum.BagIndex.Backpack
local LAST_BAG = Enum.BagIndex.Bag_4
local REAGENT_BAG = Enum.BagIndex.ReagentBag

local CLASS_FAMILIES = 7 -- bag family bits 1, 2, 4: arrows, bullets, soul shards
local CONTAINER_CLASS = Enum.ItemClass and Enum.ItemClass.Container or 1
local REAGENT_SUBCLASS = Enum.ItemContainerSubclass and Enum.ItemContainerSubclass.Reagent or 11

-- What kind of bag is in this bag slot. Returns nil for an empty slot, else a description:
-- { zone = "main" } for a general bag, { zone, kind = "reagent" } for a reagent bag, or
-- { zone, kind = "family", family } for a profession bag, or { zone, kind = "class", family } for a class bag.
-- Profession bags (and the reagent bag) are filled and sorted inside. Class bags (quiver, ammo pouch, soul bag) are
-- fill only (user, 2026-12-01): ammo and shards are moved in; nothing inside is sorted (Sort.lua). Blizzard's per-bag
-- "Ignore cleanup" setting is deliberately ignored: a bag that opts out works against the whole addon (the user's
-- call).
-- A bag's icon, as the real bag shows it in that bag's empty slots (user, 2026-12-03): the backpack's from its button,
-- any other bag's from the item in its bag slot.
function Bags.Icon(bag)
	if bag == FIRST_BAG then
		local t = _G.MainMenuBarBackpackButtonIconTexture
		return t and t:GetTexture() or "Interface\\Buttons\\Button-Backpack-Up"
	end
	local inv = C_Container.ContainerIDToInventoryID(bag)
	return inv and GetInventoryItemTexture("player", inv)
end

function Bags.Describe(bag)
	if C_Container.GetContainerNumSlots(bag) == 0 then
		return nil
	end
	local subclass
	if bag ~= FIRST_BAG then
		local inv = C_Container.ContainerIDToInventoryID(bag)
		local bagItem = inv and GetInventoryItemID("player", inv)
		if bagItem then
			local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(bagItem)
			if classID == CONTAINER_CLASS then
				subclass = subclassID
			end
		end
	end
	if subclass == REAGENT_SUBCLASS then
		return { zone = "reagent", kind = "reagent", priority = 2 }
	end
	local _, family = C_Container.GetContainerNumFreeSlots(bag)
	if family and family ~= 0 then
		-- Class bags, family bits 1, 2 and 4: a quiver (arrows), an ammo pouch (bullets), a soul bag (soul shards).
		-- Every other family is a profession bag (herb, enchanting, mining, ...).
		local kind = bit.band(family, CLASS_FAMILIES) ~= 0 and "class" or "family"
		return { zone = "bag" .. bag, kind = kind, family = family, priority = 1 }
	end
	return { zone = "main" }
end

-- Does this item belong in a special bag of this description?
function Bags.Fits(item, info)
	if info.kind == "reagent" then
		return item.isCraftingReagent
	elseif info.kind == "family" or info.kind == "class" then
		return bit.band(item.family or 0, info.family) ~= 0
	end
	return true
end

-- Items a special bag refused this session (in case Forever's rule differs from what the item data
-- says), keyed "zone:itemID". They stay where they are.
Bags.refused = {}

-- The special bags the player has right now: { bag, name, slots, kind = "reagent"|"family"|"class" }.
function Bags.SpecialBags()
	local list = {}
	local bags = {}
	for bag = FIRST_BAG, LAST_BAG do
		bags[#bags + 1] = bag
	end
	if REAGENT_BAG then
		bags[#bags + 1] = REAGENT_BAG
	end
	for _, bag in ipairs(bags) do
		local info = Bags.Describe(bag)
		if info and info.zone ~= "main" then
			local inv = C_Container.ContainerIDToInventoryID(bag)
			local bagItem = inv and GetInventoryItemID("player", inv)
			list[#list + 1] = {
				bag = bag,
				name = bagItem and C_Item.GetItemNameByID(bagItem) or "bag",
				slots = C_Container.GetContainerNumSlots(bag),
				kind = info.kind,
			}
		end
	end
	return list
end

-- Moved into a special bag that takes it: always (Hold out and the fill switch went 2026-12-11), unless that bag
-- refused it this session.
function Bags.ShouldTransfer(item, info)
	return Bags.Fits(item, info) and not Bags.refused[info.zone .. ":" .. item.itemID]
end

-- Facts about an item type that never change (class, names, stack size), looked up once per item
-- ID instead of on every read.
local static = {}

local function Static(itemID)
	local st = static[itemID]
	if not st then
		local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
		classID, subclassID = classID or -1, subclassID or -1
		st = {
			classID = classID,
			subclassID = subclassID,
			subKey = classID .. ":" .. subclassID,
			className = classID >= 0 and C_Item.GetItemClassInfo(classID) or nil,
			subclassName = classID >= 0 and subclassID >= 0 and C_Item.GetItemSubClassInfo(classID, subclassID) or nil,
			equipLoc = equipLoc,
			maxStack = C_Item.GetItemMaxStackSizeByID(itemID),
		}
		local itemName, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, isCraftingReagent = C_Item.GetItemInfo(itemID)
		st.isCraftingReagent = isCraftingReagent or false
		st.family = C_Item.GetItemFamily(itemID) or 0
		-- A bag or quiver gets the family of what it holds (a quiver: arrows), but never goes in a special bag
		-- itself (user, 2026-11-29: a spare quiver sent to the equipped one, "only arrows").
		if equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_QUIVER" then
			st.family = 0
		end
		-- Only keep it once the game actually knew the item; otherwise look again next time.
		if st.maxStack and itemName then
			static[itemID] = st
		end
		st.maxStack = st.maxStack or 1
	end
	return st
end

-- Full description of one slot's item, or nil if the slot is empty.
function Bags.ReadSlot(bag, slot)
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not info then
		return nil
	end
	local st = Static(info.itemID)
	local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
	local inSet, setList = C_Container.GetContainerItemEquipmentSetInfo(bag, slot)
	local item = {
		bag = bag,
		slot = slot,
		itemID = info.itemID,
		name = info.itemName,
		link = info.hyperlink,
		count = info.stackCount,
		quality = info.quality,
		isBound = info.isBound,
		isLocked = info.isLocked,
		classID = st.classID,
		subclassID = st.subclassID,
		subKey = st.subKey,
		className = st.className,
		subclassName = st.subclassName,
		equipLoc = st.equipLoc,
		isQuestItem = quest and quest.isQuestItem or false,
		inEquipmentSet = inSet or false,
		equipmentSets = inSet and setList or "", -- comma-separated set names
		maxStack = st.maxStack,
		isCraftingReagent = st.isCraftingReagent,
		family = st.family,
	}
	-- Two slots are interchangeable only if they hold the same item in the same bind state and the
	-- same equipment sets (sets remember the exact copy, so a set copy can't stand in for a spare).
	-- Never swap two slots with the same signature: the game would merge them instead.
	item.sig = item.link .. (item.isBound and "|B" or "|U") .. "|" .. item.equipmentSets
	return item
end

-- Every slot. Each entry: { bag, slot, zone, info, item = ReadSlot() or nil }, info being the bag's
-- description from Describe. Main-zone slots come first in on-screen order, then each special bag
-- (profession bags before the reagent bag). Also returns the locked slots (mid-move, or held by the game) as a
-- list, or false when none are.
function Bags.Read()
	local main, special, anyLocked = {}, {}, false
	local function AddBag(list, bag, info)
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local item = Bags.ReadSlot(bag, slot)
			if item and item.isLocked then
				anyLocked = anyLocked or {}
				anyLocked[#anyLocked + 1] = { bag = bag, slot = slot, item = item }
			end
			list[#list + 1] = { bag = bag, slot = slot, zone = info.zone, info = info, item = item }
		end
	end
	local bagsInOrder = {}
	for bag = FIRST_BAG, LAST_BAG do
		bagsInOrder[#bagsInOrder + 1] = bag
	end
	if REAGENT_BAG then
		bagsInOrder[#bagsInOrder + 1] = REAGENT_BAG
	end
	local specialBags = {}
	for _, bag in ipairs(bagsInOrder) do
		local info = Bags.Describe(bag)
		if info and info.zone == "main" then
			AddBag(main, bag, info)
		elseif info then
			specialBags[#specialBags + 1] = { bag = bag, info = info }
		end
	end
	table.sort(specialBags, function(x, y)
		if x.info.priority ~= y.info.priority then
			return x.info.priority < y.info.priority
		end
		return x.bag < y.bag
	end)
	for _, sb in ipairs(specialBags) do
		AddBag(special, sb.bag, sb.info)
	end
	for _, s in ipairs(special) do
		main[#main + 1] = s
	end
	return main, anyLocked
end
