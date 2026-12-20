-- Checks the words table (Text.lua): every key the addon uses with L / N / B (ns.L, ns.Noun, ns.Btn) exists,
-- and every key in the table is used somewhere. A missing key wouldn't error in game; it would quietly show
-- the key itself ("ClearAllButton") as the text. Run: lua Tests/text_check.lua (from the addon folder).
local ns = {}
assert(loadfile("Core/Text.lua"))("Disorder_ItemManager", ns)

-- Every file the game loads, from the .toc, so a new file can't be missed.
local files = {}
for line in io.lines("Disorder_ItemManager.toc") do
	if line:match("%.lua%s*$") then
		files[#files + 1] = line:match("^%s*(.-)%s*$")
	end
end
local used, problems = {}, {}
for _, file in ipairs(files) do
	local f = assert(io.open(file))
	local n = 0
	for line in f:lines() do
		n = n + 1
		for fn, key in line:gmatch('([%w%.]+)%("([%a]+)"%)') do
			if fn == "L" or fn == "N" or fn == "B" or fn == "ns.L" or fn == "ns.Noun" or fn == "ns.Btn" then
				used[key] = true
				if ns.TEXT[key] == nil then
					problems[#problems + 1] = ("%s:%d: no key %q in Text.lua"):format(file, n, key)
				end
			end
		end
	end
	f:close()
end
for key in pairs(ns.TEXT) do
	if not used[key] then
		problems[#problems + 1] = ("Text.lua: %q isn't used anywhere"):format(key)
	end
end

-- Nothing outside Text.lua spells a word Text.lua holds: comments and strings name the thing by its role or its key
-- (L("LootGap")), so a word changed there leaves nothing out of date. A word counts in its own capitalised form, on
-- its own: Custom.lua, ns.Undo and ProfilesView are names in the code, not the word. In the code's strings only a
-- string that is the word itself counts (a label typed in): a sentence for players may use "Add" as plain English.
-- Comments also carry no history (dates, who asked, step numbers): the reason stands as a rule, and the history is in
-- git. Tests are held to the same.
local words = {}
for key, word in pairs(ns.TEXT) do
	words[#words + 1] = { key = key, word = word, pattern = "%f[%w_%.]" .. word:gsub("%p", "%%%0") .. "%f[^%w_%.%(:/]" }
end
local HISTORY = { "%d%d%d%d%-%d%d%-%d%d", "%f[%a][Uu]ser,", "%f[%a][Ss]tep %d" }

-- A line's comment, and its code's string literals: a plain scan, enough for this code.
local function Parts(line)
	local texts, i = {}, 1
	while i <= #line do
		local c = line:sub(i, i)
		if c == '"' or c == "'" then
			local j = i + 1
			while j <= #line and line:sub(j, j) ~= c do
				j = j + (line:sub(j, j) == "\\" and 2 or 1)
			end
			texts[#texts + 1] = line:sub(i + 1, j - 1)
			i = j + 1
		elseif line:sub(i, i + 1) == "--" then
			return texts, line:sub(i + 2)
		else
			i = i + 1
		end
	end
	return texts, nil
end

local checked = {}
for _, file in ipairs(files) do
	checked[#checked + 1] = file
end
for name in io.popen("ls Tests/*.lua"):lines() do
	if name ~= "Tests/text_check.lua" then
		checked[#checked + 1] = name
	end
end
for _, file in ipairs(checked) do
	if file ~= "Core/Text.lua" then
		local n = 0
		for line in io.lines(file) do
			n = n + 1
			local strings, comment = Parts(line)
			for _, t in ipairs(strings) do
				for _, w in ipairs(words) do
					if t == w.word then
						problems[#problems + 1] = ("%s:%d: types in %s's word"):format(file, n, w.key)
					end
				end
			end
			if comment then
				for _, h in ipairs(HISTORY) do
					if comment:find(h) then
						problems[#problems + 1] = ("%s:%d: history in a comment"):format(file, n)
						break
					end
				end
				for _, w in ipairs(words) do
					if comment:find(w.pattern) then
						problems[#problems + 1] = ("%s:%d: spells %s's word"):format(file, n, w.key)
					end
				end
			end
		end
	end
end

table.sort(problems)
for _, p in ipairs(problems) do
	print(p)
end
assert(#problems == 0, #problems .. " problem(s)")
print("text OK")
