--!strict
-- Client bootstrap: loads every controller module in ./Controllers (sorted by Name) and runs its lifecycle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- String requires inside Shared don't wait for replication, so wait for the whole game first.
if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- Wait for replication, then require by static path so strict type checking can resolve the module.
local Shared = ReplicatedStorage:WaitForChild("Shared")
Shared:WaitForChild("Util"):WaitForChild("Loader")
Shared:WaitForChild("Net"):WaitForChild("Net")
local Loader = require(ReplicatedStorage.Shared.Util.Loader)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local started = os.clock()

local modules: { ModuleScript } = {}
for _, child in script.Parent:WaitForChild("Controllers"):GetChildren() do
	if child:IsA("ModuleScript") then
		table.insert(modules, child)
	end
end
table.sort(modules, function(a: ModuleScript, b: ModuleScript)
	return a.Name < b.Name
end)

local entries: { Loader.Entry } = {}
for _, moduleScript in modules do
	table.insert(entries, { name = moduleScript.Name, module = (require :: any)(moduleScript) })
end

Net.clientInit()
Loader.run(entries, os.clock)

print(`[Boot] client ready: {#entries} controllers in {math.round((os.clock() - started) * 1000)} ms`)
