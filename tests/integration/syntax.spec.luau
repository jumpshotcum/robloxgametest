-- Compiles every .luau source file (including Roblox-only glue that cannot execute here)
-- with the Luau compiler to catch syntax errors. Not a type check.
local T = require("../TestKit")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path, out)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(out, path)
		end
	end
end

return function(root: string)
	T.suite("syntax (luau compile)")
	local files = {}
	walk(root .. "/src", files)
	table.sort(files)
	for _, path in files do
		T.test(string.sub(path, #root + 2), function()
			luau.compile(fs.readFile(path))
		end)
	end
end
