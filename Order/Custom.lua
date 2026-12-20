-- Custom: rules the player writes as text. A custom rule matches an item by its name, its tooltip, or either: starts with,
-- contains, ends with, case-insensitive plain text, every box filled in matching some line. Its key is the boxes and
-- ticks in a fixed text form, so profiles, undo and combining handle it like any rule. It ranks just under single items
-- (Rules.lua); when two match one item, the higher entry wins.
--
-- Tooltips are read by item ID with C_TooltipInfo (measured in game: about 0.06 ms an item, and none of other
-- addons' lines, which a hidden tooltip picks up), the first time a custom rule asks about the item; the text is kept
-- for the session only. Two things can arrive late, and each is asked for and read again when it does:
--   - the item itself (a tooltip with no lines): it matches nothing until ITEM_DATA_LOAD_RESULT;
--   - its use spell's text (the item is there but its "Use:" line isn't; which items, changes from login to login):
--     C_Spell.IsSpellDataCached says so, RequestLoadSpellData brings SPELL_DATA_LOAD_RESULT about 13 ms later.
-- Each custom rule's answer per item is remembered, so sorting checks it as cheaply as a group.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Custom.lua"] = true -- see ns.FILES (Core.lua)
local Custom = {}
ns.Custom = Custom

-- Keys -------------------------------------------------------------------------------------------------------------
-- "<where>:<starts>:<contains>:<ends>", where is "n" (name), "t" (tooltip) or "nt" (either); a box left empty is
-- empty between its colons. "%" and ":" in the text are written %25 and %3A. Example: "t::well fed:".

local function Escape(s)
	return (s:gsub("%%", "%%25"):gsub(":", "%%3A"))
end

local function Unescape(s)
	return (s:gsub("%%3A", ":"):gsub("%%25", "%%"))
end

-- A spec: { name = bool, tooltip = bool, starts = text, contains = text, ends = text }, any text may be "" or nil.
function Custom.Key(spec)
	local where = (spec.name and "n" or "") .. (spec.tooltip and "t" or "")
	return table.concat({ where, Escape(spec.starts or ""), Escape(spec.contains or ""), Escape(spec.ends or "") },
		":")
end

local parsed = {} -- key -> spec, plus each box lowered for matching
function Custom.Parse(key)
	local spec = parsed[key]
	if spec == nil then
		local where, s, c, e = tostring(key):match("^(n?t?):([^:]*):([^:]*):([^:]*)$")
		spec = false
		if where and where ~= "" then
			spec = { name = where:find("n") ~= nil, tooltip = where:find("t") ~= nil,
				starts = Unescape(s), contains = Unescape(c), ends = Unescape(e) }
			spec.s, spec.c, spec.e = spec.starts:lower(), spec.contains:lower(), spec.ends:lower()
			if spec.s == "" and spec.c == "" and spec.e == "" then
				spec = false -- nothing to match: it matches nothing
			end
		end
		parsed[key] = spec
	end
	return spec or nil
end

-- The entry's name, from its boxes: "Heavy…Leather", "…Potion", "…well fed…".
function Custom.Label(key)
	local spec = Custom.Parse(key)
	if not spec then
		return ns.L("CustomRule")
	end
	local label = spec.starts .. "…"
	if spec.contains ~= "" then
		label = label .. spec.contains .. "…"
	end
	return label .. spec.ends
end

-- Tooltip text ------------------------------------------------------------------------------------------------------

-- A line as the player reads it, lowered: no colour codes (both kinds), texture or atlas codes; a grammar code ("1 |4Sec:Sec;") as the
-- word the game would show; the spaces at either end gone.
function Custom.CleanLine(text)
	text = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
	while true do
		local before, one, many, after = text:match("^(.-)|4([^:;]*):([^;]*);(.*)$")
		if not before then
			break
		end
		text = before .. (before:match("^.-(%d+)%s*$") == "1" and one or many) .. after
	end
	return (text:gsub("^%s+", ""):gsub("%s+$", "")):lower()
end

local read = {} -- item ID -> { name = line, lines = { line, ... } } or false: asked for, not loaded yet
local waitingSpell = {} -- spell ID -> { itemID, ... } whose "Use:" line is on its way
local answers = {} -- key -> { [itemID] = bool }

local function ItemSpell(itemID)
	local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
	if get then
		local _, spellID = get(itemID)
		return spellID
	end
end

-- The item's name and the tooltip lines under it, cleaned, read now; nil while the game hasn't loaded the item.
local function Fetch(itemID)
	local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(itemID)
	local first = data and data.lines and data.lines[1]
	if not first or not first.leftText or first.leftText == "" then
		return nil
	end
	local r = { name = Custom.CleanLine(first.leftText), lines = {} }
	for i = 2, #data.lines do
		local l = data.lines[i]
		for _, text in ipairs({ l.leftText, l.rightText }) do
			text = Custom.CleanLine(text)
			if text ~= "" then
				r.lines[#r.lines + 1] = text
			end
		end
	end
	return r
end
Custom.Fetch = Fetch -- for outside tools

-- The item's text as kept for the session, read the first time it's asked for; nil while it's loading.
local function Read(itemID)
	local r = read[itemID]
	if r ~= nil then
		return r or nil
	end
	r = Fetch(itemID)
	if not r then
		read[itemID] = false
		if C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(itemID)
		end
		return nil
	end
	read[itemID] = r
	-- The use spell's text may not be here yet: ask for it, and read again when it comes.
	local spellID = ItemSpell(itemID)
	if spellID and C_Spell and C_Spell.IsSpellDataCached and not C_Spell.IsSpellDataCached(spellID) then
		local waiting = waitingSpell[spellID]
		if not waiting then
			waiting = {}
			waitingSpell[spellID] = waiting
			if C_Spell.RequestLoadSpellData then
				C_Spell.RequestLoadSpellData(spellID)
			end
		end
		waiting[#waiting + 1] = itemID
	end
	return r
end

-- Matching ------------------------------------------------------------------------------------------------------------

-- The three boxes, and how each one tests a line.
local BOXES = {
	{ "s", function(line, text) return line:sub(1, #text) == text end },
	{ "c", function(line, text) return line:find(text, 1, true) ~= nil end },
	{ "e", function(line, text) return line:sub(-#text) == text end },
}

-- Does this custom rule match this item? The lines looked in: the name (one line), the tooltip (every line under the
-- name), or both. Each box filled in must match some line, not necessarily the same one (any line starting
-- with X and any line ending with Y is a match). An item not loaded yet matches nothing.
local function Match(spec, itemID)
	local r = Read(itemID)
	if not r then
		return false
	end
	local lines = {}
	if spec.name then
		lines[1] = r.name
	end
	if spec.tooltip then
		for _, line in ipairs(r.lines) do
			lines[#lines + 1] = line
		end
	end
	for _, box in ipairs(BOXES) do
		local text, test = spec[box[1]], box[2]
		if text ~= "" then
			local found = false
			for _, line in ipairs(lines) do
				if test(line, text) then
					found = true
					break
				end
			end
			if not found then
				return false
			end
		end
	end
	return true
end

function Custom.Matches(key, itemID)
	local known = answers[key]
	if not known then
		known = {}
		answers[key] = known
	end
	local a = known[itemID]
	if a == nil then
		local spec = Custom.Parse(key)
		a = spec ~= nil and Match(spec, itemID)
		-- An item still loading isn't remembered as a no: it's asked again once it arrives (Forget).
		if read[itemID] ~= false then
			known[itemID] = a
		end
	end
	return a
end

-- Late arrivals ------------------------------------------------------------------------------------------------------

local redrawSoon = false

-- Redraw what shows the rules once, next frame, however many ask before then.
local function RedrawSoon()
	if not redrawSoon and Custom.OnArrived then
		redrawSoon = true
		C_Timer.After(0, function()
			redrawSoon = false
			Custom.OnArrived()
		end)
	end
end

-- Read the item again next time, and redraw what shows the rules (once, however many arrive together). Nothing is
-- sorted for it: the next sort uses the new answer.
local function Forget(itemID)
	read[itemID] = nil
	for _, known in pairs(answers) do
		known[itemID] = nil
	end
	RedrawSoon()
end

-- ITEM_DATA_LOAD_RESULT: an item asked for has loaded. One that failed stays unmatched (asking again could go on
-- for ever); a later bag change doesn't retry it either, until a /reload.
function Custom.OnItemLoaded(itemID, ok)
	if ok and read[itemID] == false then
		Forget(itemID)
	end
end

-- Reading again (a custom rule can miss a line, like "This Item Begins a Quest", until a /reload; the guess: a
-- tooltip read before all its lines were there, kept as it was): when the bag panel or the custom rule editor opens, every item
-- kept is read again, about 0.06 ms each. One that reads differently is replaced, its answers dropped, and noted in
-- Custom.changes (the last 20, for outside tools), so the guess can be checked; then the bag is laid out again.
Custom.changes = {}

local function Same(a, b)
	if a.name ~= b.name or #a.lines ~= #b.lines then
		return false
	end
	for i, line in ipairs(a.lines) do
		if b.lines[i] ~= line then
			return false
		end
	end
	return true
end

function Custom.ReadAgain()
	local changed = 0
	for itemID, was in pairs(read) do
		local now = was and Fetch(itemID)
		if now and not Same(was, now) then
			changed = changed + 1
			read[itemID] = now
			for _, known in pairs(answers) do
				known[itemID] = nil
			end
			table.insert(Custom.changes, { itemID = itemID, was = was, now = now })
			if #Custom.changes > 20 then
				table.remove(Custom.changes, 1)
			end
		end
	end
	if changed > 0 then
		RedrawSoon()
	end
	return changed
end

-- SPELL_DATA_LOAD_RESULT: a use spell's text has come; the items waiting on it are read again.
function Custom.OnSpellLoaded(spellID)
	local waiting = waitingSpell[spellID]
	if waiting then
		waitingSpell[spellID] = nil
		for _, itemID in ipairs(waiting) do
			Forget(itemID)
		end
	end
end
