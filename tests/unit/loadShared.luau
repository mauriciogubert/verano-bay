--!nonstrict
-- Loads a module from src/shared for the Lune unit tests, the way Roblox would see it:
-- the Roblox datatypes the shared modules use (Color3, Vector3, CFrame, ...) are globals,
-- and relative string requires ("./X", "../Config/Y") resolve against the module's own
-- folder. One cache for the whole test run, like one Roblox server's module cache.
-- Run the tests from the repo root (paths are relative to it):
--   local RoadGraph = loadShared("Traffic/RoadGraph")

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local ROOT = "src/shared/"

local cache = {}
local loadFile

local function normalize(path: string): string
	local parts = {}
	for part in string.gmatch(path, "[^/]+") do
		if part == ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return table.concat(parts, "/")
end

local function dirOf(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or "."
end

local function makeRequire(fromFile: string)
	return function(target)
		if type(target) ~= "string" then
			error(`loadShared: {fromFile} requires a non-string target; shared modules use string requires`)
		end
		return loadFile(normalize(dirOf(fromFile) .. "/" .. target) .. ".luau")
	end
end

function loadFile(file: string)
	if cache[file] == nil then
		local chunk = luau.load(fs.readFile(file), {
			debugName = file,
			environment = {
				Vector3 = roblox.Vector3,
				Vector2 = roblox.Vector2,
				CFrame = roblox.CFrame,
				Color3 = roblox.Color3,
				Enum = roblox.Enum,
				require = makeRequire(file),
			},
			injectGlobals = true,
		})
		cache[file] = chunk()
	end
	return cache[file]
end

return function(path: string): any
	return loadFile(ROOT .. path .. ".luau")
end
