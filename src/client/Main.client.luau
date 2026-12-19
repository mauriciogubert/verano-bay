--!strict
-- Client bootstrap: waits for game.Loaded, then loads every ModuleScript in
-- Controllers (sorted by Name) and runs the Init/Start lifecycle.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loader = require(Shared:WaitForChild("Util"):WaitForChild("Loader") :: ModuleScript)
local Net = require(Shared:WaitForChild("Net"):WaitForChild("Net") :: ModuleScript)

local bootStart = os.clock()

Net.clientInit()

local controllersFolder = (script.Parent :: Instance):WaitForChild("Controllers")
local modules: { ModuleScript } = {}
for _, child in controllersFolder:GetChildren() do
	if child:IsA("ModuleScript") then
		table.insert(modules, child)
	end
end
table.sort(modules, function(a, b)
	return a.Name < b.Name
end)

local entries: { Loader.Entry } = {}
for _, module in modules do
	table.insert(entries, { name = module.Name, module = (require :: any)(module) })
end

Loader.run(entries, os.clock)

print(`[Boot] client ready: {#entries} controllers in {math.round((os.clock() - bootStart) * 1000)} ms`)
