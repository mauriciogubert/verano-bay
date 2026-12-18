--!strict
-- Client bootstrap: loads every controller module in ./Controllers (sorted by Name) and runs its lifecycle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Wait for replication, then require by static path so strict type checking can resolve the module.
ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Loader")
local Loader = require(ReplicatedStorage.Shared.Util.Loader)

local started = os.clock()

local modules: { ModuleScript } = {}
for _, child in script.Parent:WaitForChild("Controllers"):GetChildren() do
	if child:IsA("ModuleScript") then
		table.insert(modules, child)
	end
end
table.sort(modules, function(a, b)
	return a.Name < b.Name
end)

local entries: { Loader.Entry } = {}
for _, moduleScript in modules do
	table.insert(entries, { name = moduleScript.Name, module = (require :: any)(moduleScript) })
end

Loader.run(entries, os.clock)

print(`[Boot] client ready: {#entries} controllers in {math.round((os.clock() - started) * 1000)} ms`)
