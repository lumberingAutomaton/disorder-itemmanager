-- No parentheticals in text the game shows (the user's rule): fails on any string in the addon's files, and the
-- debug addon's when its repo is beside this one, that holds "(" or ")". Comments don't count; Lua patterns
-- (strings starting with "^") don't either. The only exceptions are the ones the user approved, by name (APPROVED).
-- Run: lua dev/parens_check.lua (from the addon folder).

-- Approved by the user, 2026-12-01: status words after a greyed row with Undo.
local APPROVED = { "(removed)", "(deleted)" }

local function Files()
	local files = {}
	local toc = io.open("Disorder_ItemManager.toc")
	for line in toc:lines() do
		if line:match("%.lua%s*$") then
			files[#files + 1] = line:match("^%s*(.-)%s*$")
		end
	end
	toc:close()
	local debug = (os.getenv("DISORDER_DEBUG") or "../disorder-itemmanager-debug") .. "/"
	local debugToc = io.open(debug .. "Disorder_ItemManager_Debug.toc")
	if debugToc then
		for line in debugToc:lines() do
			if line:match("%.lua%s*$") then
				files[#files + 1] = debug .. line:match("^%s*(.-)%s*$")
			end
		end
		debugToc:close()
	end
	return files
end

-- Every string literal in a Lua source, with its line: quoted and long-bracket strings, comments skipped.
local function Strings(src)
	local found, i, line, n = {}, 1, 1, #src
	while i <= n do
		local c = src:sub(i, i)
		if c == "\n" then
			line, i = line + 1, i + 1
		elseif src:sub(i, i + 1) == "--" then
			local level = src:match("^%-%-%[(=*)%[", i)
			local close = level and src:find("]" .. level .. "]", i, true)
			local stop = close or src:find("\n", i, true) or n
			if close then
				local _, lines = src:sub(i, close):gsub("\n", "")
				line = line + lines
				i = close + #level + 2
			else
				i = stop
			end
		elseif src:match("^%[=*%[", i) then
			local level = src:match("^%[(=*)%[", i)
			local close = assert(src:find("]" .. level .. "]", i, true), "unclosed long string")
			found[#found + 1] = { line = line, text = src:sub(i + #level + 2, close - 1) }
			local _, lines = src:sub(i, close):gsub("\n", "")
			line = line + lines
			i = close + #level + 2
		elseif c == '"' or c == "'" then
			local j = i + 1
			while j <= n and src:sub(j, j) ~= c do
				if src:sub(j, j) == "\\" then
					j = j + 1
				end
				j = j + 1
			end
			found[#found + 1] = { line = line, text = src:sub(i + 1, j - 1) }
			i = j + 1
		else
			i = i + 1
		end
	end
	return found
end

local problems, checked = {}, 0
for _, file in ipairs(Files()) do
	local f = assert(io.open(file))
	local src = f:read("a")
	f:close()
	checked = checked + 1
	for _, s in ipairs(Strings(src)) do
		local text = s.text
		for _, ok in ipairs(APPROVED) do
			text = text:gsub(ok:gsub("%p", "%%%0"), "")
		end
		if text:find("[()]") and not text:find("^%^") then
			problems[#problems + 1] = ("%s:%d: %s"):format(file, s.line, s.text)
		end
	end
end
assert(#problems == 0, "parentheses in text the game shows:\n  " .. table.concat(problems, "\n  "))
print(("parens OK (%d files)"):format(checked))
