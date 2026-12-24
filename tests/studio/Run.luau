--!strict
-- Studio unit-test runner (stand-in for `lune run tests/unit/run`).
-- Run from the Edit command bar or execute_luau on a fresh clone, so edits are
-- never hidden by the module cache:
--
--   local tmp = Instance.new("Folder"); tmp.Name = "__TestRun"
--   game.ReplicatedStorage.Shared:Clone().Parent = tmp
--   game.ServerStorage.Tests:Clone().Parent = tmp
--   tmp.Parent = game.ServerStorage
--   local result = require(tmp.Tests.Run)(tmp.Shared)
--   tmp:Destroy()
--
-- Each spec module returns function(Shared) -> { [testName]: () -> () }.

local SPECS = {
	"Items",
	"Inventory",
	"Loot",
	"PanelMath",
	"Schema",
	"RateLimiter",
	"Signal",
	"Loader",
	"Remotes",
	"DefaultData",
	"Migrations",
	"Receipts",
	"Money",
	"VehicleMath",
	"TrafficLogic",
	"RoadGraph",
	"Heat",
	"Weapons",
	"Grenade",
	"Police",
	"Robberies",
	"Movement",
	"Aim",
	"Anim",
	"NpcAnim",
	"CameraFeel",
	"Crumple",
	"Crash",
	"Flight",
	"Island",
	"Armor",
	"Qte",
	"Heist",
	"Hud",
	"Impact",
	"Limbs",
	"Route",
	"CarMods",
	"Look",
	"Prison",
	"Phone",
	"Garage",
	"Sounds",
	"Safehouse",
	"TrackPath",
}

return function(Shared: Instance): { passed: number, failed: number, lines: { string } }
	local passed, failed = 0, 0
	local lines: { string } = {}

	local function out(line: string)
		table.insert(lines, line)
		print(line)
	end

	for _, specName in SPECS do
		local specModule = (script.Parent :: Instance):FindFirstChild(specName .. "_spec")
		if specModule == nil then
			continue
		end
		local okLoad, testsOrErr = pcall(function()
			return ((require :: any)(specModule))(Shared)
		end)
		if not okLoad then
			failed += 1
			out(`FAIL {specName}: <load>: {testsOrErr}`)
			continue
		end
		local names = {}
		for name in testsOrErr do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			local ok, err = pcall(testsOrErr[name])
			if ok then
				passed += 1
				out(`PASS {specName}: {name}`)
			else
				failed += 1
				out(`FAIL {specName}: {name}: {err}`)
			end
		end
	end

	out(`{passed} passed, {failed} failed`)
	return { passed = passed, failed = failed, lines = lines }
end
