--!strict
-- Server bootstrap: loads every service module in ./Services (sorted by Name) and runs its lifecycle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage.Shared.Util.Loader)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local started = os.clock()

local modules: { ModuleScript } = {}
for _, child in script.Parent.Services:GetChildren() do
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

Net.serverInit()
Loader.run(entries, os.clock)

print(`[Boot] server ready: {#entries} services in {math.round((os.clock() - started) * 1000)} ms`)
