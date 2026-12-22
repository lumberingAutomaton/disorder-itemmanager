-- Profiles: each character runs on one profile, a named setup (the order, Rules.lua, and the options) that saves
-- itself as it changes. A profile is shared: every character that loads one uses the same, an edit on any of them is
-- an edit of it. Copying makes a profile of the setup in use and switches to it; a new one starts blank. Each profile
-- keeps its own undo history of order edits (Undo.lua), across sessions; options have none (putting one back is a
-- click).
--
-- A character has no profile until it changes something: until then it runs on the defaults, and the profile made then
-- is named after it. So characters logged into only for their mail leave nothing behind. Names are never asked for:
-- copying and a new profile pick one (L("CopyOfName") with the name copied; the character's name; a number only when
-- needed), the profiles view opens it
-- for renaming. A profile any character uses can't be deleted; a delete only marks one (shown greyed, a click brings
-- it back) until the panel closes (PurgeDeleted).
--
-- Saved (DisorderItemManagerDB):
--   profiles      the list: { id, name, order, options, undo = { back, ahead }, changed, used, deleted }
--   profileOf     a character's full name -> its profile's id
--   characters    a character's full name -> { class }, for the class icons
-- The order and options in use stay where every reader finds them (db.order, db[option]): a profile is loaded into
-- them, and they're written back to it on each change (Store). No compatibility with the old saves: the first time,
-- they go, and the setup in use becomes the first character's profile.

local _, ns = ...
ns.loadedFiles = ns.loadedFiles or {}
ns.loadedFiles["Order/Profiles.lua"] = true -- see ns.FILES (Core.lua)
local Profiles = {}
ns.Profiles = Profiles
local Rules = ns.Rules

local character -- this character's full name (set at login: Profiles.Login)
local loading = false -- a profile being put in place: not a change of it, not an undo step

-- Settings --------------------------------------------------------------------------------------------------------

-- The options a profile holds with its order. nil is each one's default.
Profiles.OPTION_KEYS = { "mergeStacks", "categoryBorders", "hoverLook", "hoverEffects", "idleEffects",
	"hideGameQuestBorders", "hideGameNewItems", "newItemGlow" }

function Profiles.CurrentOptions()
	local db, out = DisorderItemManagerDB, {}
	for _, k in ipairs(Profiles.OPTION_KEYS) do
		out[k] = db[k]
	end
	return out
end

-- Put options in place. A look that isn't installed any more (looks are files, which can be taken out), at rest or on
-- hover, keeps the current one. Profiles.OptionsApplied (Options.lua) redraws what shows them.
function Profiles.ApplyOptions(opts)
	local db = DisorderItemManagerDB
	for _, k in ipairs(Profiles.OPTION_KEYS) do
		local v = opts[k]
		if not ((k == "categoryBorders" or k == "hoverLook") and v ~= nil and ns.Borders and not ns.Borders.Look(v)) then
			db[k] = v
		end
	end
	if Profiles.OptionsApplied then
		Profiles.OptionsApplied()
	end
end

-- Characters ------------------------------------------------------------------------------------------------------

-- A character's full name: on Forever UnitName gives the first name and the surname apart (elsewhere the second is the
-- realm), joined by the game's own separator, a space if it has none. Two characters can share a first name, so
-- profiles go by the full name.
function Profiles.FullName(unit)
	local first, surname = UnitName(unit)
	if type(surname) ~= "string" or surname:match("^%s*$") then
		return first
	end
	local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
	local sep = type(consts) == "table" and consts.CHARACTERNAME_SURNAME_SEPARATOR
	return first .. (type(sep) == "string" and sep ~= "" and sep or " ") .. surname:match("^%s*(.-)%s*$")
end

-- A character's class, as the game names it ("MAGE").
function Profiles.ClassOf(unit)
	local _, class = UnitClass(unit)
	return class
end

function Profiles.Character()
	return character
end

-- The list --------------------------------------------------------------------------------------------------------

local function All()
	return DisorderItemManagerDB.profiles
end

local function ById(id)
	if id then
		for _, p in ipairs(All()) do
			if p.id == id then
				return p
			end
		end
	end
end

-- This character's profile, or nil (none yet: the defaults).
function Profiles.Current()
	return character and ById(DisorderItemManagerDB.profileOf[character]) or nil
end

-- The characters using a profile, by name, sorted.
function Profiles.Users(p)
	local out = {}
	for name, id in pairs(DisorderItemManagerDB.profileOf) do
		if id == p.id then
			out[#out + 1] = name
		end
	end
	table.sort(out)
	return out
end

-- The classes among a profile's users, each once ("MAGE", "ROGUE"), in the order of their names.
function Profiles.Classes(p)
	local out, seen = {}, {}
	for _, name in ipairs(Profiles.Users(p)) do
		local info = DisorderItemManagerDB.characters[name]
		local class = info and info.class
		if class and not seen[class] then
			seen[class] = true
			out[#out + 1] = class
		end
	end
	return out
end

-- The profiles as the profiles view lists them: this character's first, then the rest, the most recently used first.
-- One marked deleted stays in place (shown greyed).
function Profiles.List()
	local current, rest = Profiles.Current(), {}
	for _, p in ipairs(All()) do
		if p ~= current then
			rest[#rest + 1] = p
		end
	end
	table.sort(rest, function(a, b)
		return (a.used or 0) > (b.used or 0)
	end)
	if current then
		table.insert(rest, 1, current)
	end
	return rest
end

-- Names -----------------------------------------------------------------------------------------------------------

local function Taken(name, except)
	for _, p in ipairs(All()) do
		if p ~= except and p.name == name then
			return true
		end
	end
	return false
end

-- `name`, or with the next free number after it ("Alba Stone 2"): no two profiles share a name.
local function Unique(name, except)
	if not Taken(name, except) then
		return name
	end
	local n = 2
	while Taken(name .. " " .. n, except) do
		n = n + 1
	end
	return name .. " " .. n
end

-- A copy's name: L("CopyOfName") with the name copied, less a copy's own prefix and number (never a copy of a copy's
-- name).
local function CopyName(name)
	local base = name:gsub("^" .. ns.L("CopyOfName"):gsub("%%s", ""):gsub("%p", "%%%0"), ""):gsub(" %d+$", "")
	return Unique(ns.L("CopyOfName"):format(base))
end

-- Rename a profile: blank keeps the name it had; a name another profile has gets a number.
function Profiles.Rename(p, name)
	name = name and name:match("^%s*(.-)%s*$") or ""
	if name ~= "" then
		p.name = Unique(name, p)
	end
end

-- Changing and switching ------------------------------------------------------------------------------------------

local function Now()
	return date("%Y-%m-%d %H:%M")
end

local function Create(name, order, options, undo)
	local db = DisorderItemManagerDB
	db.nextProfileId = (db.nextProfileId or 0) + 1
	local p = { id = db.nextProfileId, name = Unique(name), order = Rules.CopyOrder(), options = options,
		undo = undo or { back = {}, ahead = {} }, changed = Now() }
	if order then
		p.order = order
	end
	table.insert(All(), p)
	return p
end

-- This character uses p from now on (the most recently used).
local function Assign(p)
	local db = DisorderItemManagerDB
	db.profileClock = (db.profileClock or 0) + 1
	db.profileOf[character], p.used = p.id, db.profileClock
end

-- The setup in use, written to this character's profile (made now if it has none yet, named after the character, with
-- the undo steps that led here). After every change to the order (Rules.Watch) and every option switched (Options.lua).
function Profiles.Store()
	if loading or not character then
		return
	end
	local p = Profiles.Current()
	if not p then
		p = Create(character, nil, nil, ns.Undo.Stacks())
		Assign(p)
		ns.Undo.Bind(p.undo)
	end
	p.order, p.options, p.changed = Rules.CopyOrder(), Profiles.CurrentOptions(), Now()
end

Rules.Watch(Profiles.Store)

-- Is a profile being put in place (Undo.lua: not a step)?
function Profiles.Loading()
	return loading
end

-- Put a setup in use without it being a change: the order and options, and its undo history (nil: a fresh one).
local function PutInPlace(order, options, undo)
	loading = true
	local ok, err = pcall(function()
		Profiles.ApplyOptions(options or {})
		Rules.SetOrder(order or {})
	end)
	loading = false
	ns.Undo.Bind(undo)
	if not ok then
		error(err, 0)
	end
end

-- This character switches to p: its setup put in place. Not an undo step: nothing is lost, the other is still there.
function Profiles.Load(p)
	if not character or p.deleted or p == Profiles.Current() then
		return
	end
	Assign(p)
	PutInPlace(p.order, p.options, p.undo)
end

-- A copy of the setup in use, under a name of its own, and switched to. Returns it.
function Profiles.Copy()
	if not character then
		return
	end
	local current = Profiles.Current()
	local p = Create(CopyName(current and current.name or character), nil, Profiles.CurrentOptions())
	Assign(p)
	ns.Undo.Bind(p.undo)
	return p
end

-- A blank profile (just the free-space line, every option its default), named after the character, switched to.
function Profiles.New()
	if not character then
		return
	end
	local p = Create(character, { { divider = true } }, {})
	Assign(p)
	PutInPlace(p.order, p.options, p.undo)
	return p
end

-- Deleting --------------------------------------------------------------------------------------------------------

-- Mark p deleted: false and its users if any character uses it.
function Profiles.Delete(p)
	local users = Profiles.Users(p)
	if #users > 0 then
		return false, users
	end
	p.deleted = true
	return true
end

function Profiles.Undelete(p)
	p.deleted = nil
end

function Profiles.PurgeDeleted()
	local all = All()
	for i = #all, 1, -1 do
		if all[i].deleted and #Profiles.Users(all[i]) == 0 then
			table.remove(all, i)
		end
	end
end

-- How a profile reads in a list: "23 ordered"; "Dec 19, 14:05".
function Profiles.Summary(p)
	local n = 0
	for _, e in ipairs(p.order or {}) do
		n = n + (e.rules and #e.rules or 0)
	end
	return ("%d ordered"):format(n)
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

function Profiles.ShortTime(t)
	local _, m, d, hm = (t or ""):match("^(%d+)%-(%d+)%-(%d+) (%d+:%d+)$")
	if not m then
		return t or "?"
	end
	return ("%s %d, %s"):format(MONTHS[tonumber(m)] or m, tonumber(d), hm)
end

-- Starting --------------------------------------------------------------------------------------------------------

local OLD_SAVES = { "orderHistory", "orderActiveId", "orderPreviousId", "orderNextId" }

-- At load (ADDON_LOADED): the lists ready; profiles marked deleted at the last logout go.
function Profiles.Init()
	local db = DisorderItemManagerDB
	db.profileOf = db.profileOf or {}
	db.characters = db.characters or {}
	if not db.profiles then
		db.profiles = {}
		db.adoptSetup = true -- the first login keeps the setup in use, as its character's profile
		for _, k in ipairs(OLD_SAVES) do
			db[k] = nil
		end
	end
	Profiles.PurgeDeleted()
end

-- At login: this character's profile put in place, or the defaults while it has none (the first time ever, the setup
-- that was in use becomes its profile).
function Profiles.Login(name, class)
	local db = DisorderItemManagerDB
	character = name
	db.characters[name] = { class = class }
	local p = Profiles.Current()
	if p then
		db.adoptSetup = nil
		PutInPlace(p.order, p.options, p.undo)
	elseif db.adoptSetup then
		db.adoptSetup = nil
		if Rules.HasEntries() or next(Profiles.CurrentOptions()) then
			Profiles.Store()
		end
	else
		PutInPlace({ { divider = true } }, {}, nil)
	end
end
