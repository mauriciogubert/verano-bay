--!strict
-- Server bootstrap: loads every ModuleScript in Services (sorted by Name) and runs
-- the Init/Start lifecycle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Util.Loader)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local bootStart = os.clock()

Net.serverInit()

local servicesFolder = (script.Parent :: Instance):WaitForChild("Services")
local modules: { ModuleScript } = {}
for _, child in servicesFolder:GetChildren() do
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

print(`[Boot] server ready: {#entries} services in {math.round((os.clock() - bootStart) * 1000)} ms`)
