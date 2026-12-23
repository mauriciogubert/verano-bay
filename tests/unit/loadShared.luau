--!nonstrict
-- Loads a module from src/shared for the Lune unit tests, the way Roblox would see it:
-- the Roblox datatypes the shared modules use (Color3, Vector3, CFrame, ...) are globals,
-- and relative string requires ("./X", "../Config/Y") resolve against the module's own
-- folder. Instance requires (script.Parent.X, script.Child) walk the same folders. One cache for the whole test run, like one Roblox server's module cache.
-- Run the tests from the repo root (paths are relative to it):
--   local RoadGraph = loadShared("Traffic/RoadGraph")

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Random = require("./Random")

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

-- The only service calls the tested modules make.
local HttpService = {}
function HttpService.JSONEncode(_self, value): string
	return serde.encode("json", value)
end
function HttpService.JSONDecode(_self, text: string): any
	return serde.decode("json", text)
end
-- Services that tested modules hold on to but only use in functions no unit test calls.
local UNUSED = { Workspace = {}, ReplicatedStorage = {} }
local game = {}
function game.GetService(_self, name: string): any
	if name == "HttpService" then
		return HttpService
	elseif UNUSED[name] then
		return UNUSED[name]
	end
	error(`loadShared: no fake for the service {name}`)
end

-- A stand-in for `script`: Parent goes up a folder, any other name goes down to a child.
local function node(path: string): any
	return setmetatable({ __path = path }, {
		__index = function(_, key: string)
			return if key == "Parent" then node(dirOf(path)) else node(path .. "/" .. key)
		end,
	})
end

-- A folder with an init.luau is one module that has children, as in Rojo.
local function fileOf(path: string): string
	return if fs.isFile(path .. ".luau") then path .. ".luau" else path .. "/init.luau"
end

local function scriptOf(file: string): any
	return node((string.gsub(string.gsub(file, "%.luau$", ""), "/init$", "")))
end

local function makeRequire(fromFile: string)
	return function(target)
		if type(target) ~= "string" then
			return loadFile(fileOf(target.__path))
		end
		return loadFile(fileOf(normalize(dirOf(fromFile) .. "/" .. target)))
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
				Random = Random,
				game = game,
				script = scriptOf(file),
				require = makeRequire(file),
			},
			injectGlobals = true,
		})
		cache[file] = chunk()
	end
	return cache[file]
end

return function(path: string): any
	return loadFile(fileOf(ROOT .. path))
end
