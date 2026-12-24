--!strict
-- Lune test runner. Run from the repo root: lune run tests/unit/run
-- Each spec file returns { [testName]: () -> () } and is listed here by hand.
-- The specs other than Harness are ports of tests/studio/<Name>_spec.luau (the Studio
-- runner): keep the two in step when a test changes.

type Spec = { name: string, tests: { [string]: () -> () } }

local specs: { Spec } = {
	{ name = "Harness", tests = require("./Harness.spec") },
	{ name = "Schema", tests = require("./Schema.spec") },
	{ name = "RateLimiter", tests = require("./RateLimiter.spec") },
	{ name = "Signal", tests = require("./Signal.spec") },
	{ name = "Loader", tests = require("./Loader.spec") },
	{ name = "Remotes", tests = require("./Remotes.spec") },
	{ name = "DefaultData", tests = require("./DefaultData.spec") },
	{ name = "Migrations", tests = require("./Migrations.spec") },
	{ name = "Receipts", tests = require("./Receipts.spec") },
	{ name = "Money", tests = require("./Money.spec") },
	{ name = "VehicleMath", tests = require("./VehicleMath.spec") },
	{ name = "TrafficLogic", tests = require("./TrafficLogic.spec") },
	{ name = "RoadGraph", tests = require("./RoadGraph.spec") },
	{ name = "Heat", tests = require("./Heat.spec") },
	{ name = "Weapons", tests = require("./Weapons.spec") },
	{ name = "Grenade", tests = require("./Grenade.spec") },
	{ name = "Police", tests = require("./Police.spec") },
	{ name = "Robberies", tests = require("./Robberies.spec") },
	{ name = "Movement", tests = require("./Movement.spec") },
	{ name = "Aim", tests = require("./Aim.spec") },
	{ name = "Anim", tests = require("./Anim.spec") },
	{ name = "NpcAnim", tests = require("./NpcAnim.spec") },
	{ name = "CameraFeel", tests = require("./CameraFeel.spec") },
	{ name = "Crumple", tests = require("./Crumple.spec") },
	{ name = "Island", tests = require("./Island.spec") },
	{ name = "Flight", tests = require("./Flight.spec") },
	{ name = "Sounds", tests = require("./Sounds.spec") },
	{ name = "TrackPath", tests = require("./TrackPath.spec") },
	{ name = "Garage", tests = require("./Garage.spec") },
	{ name = "Loot", tests = require("./Loot.spec") },
	{ name = "Safehouse", tests = require("./Safehouse.spec") },
	{ name = "Prison", tests = require("./Prison.spec") },
	{ name = "Phone", tests = require("./Phone.spec") },
	{ name = "Look", tests = require("./Look.spec") },
	{ name = "Crash", tests = require("./Crash.spec") },
	{ name = "Armor", tests = require("./Armor.spec") },
	{ name = "Items", tests = require("./Items.spec") },
	{ name = "Inventory", tests = require("./Inventory.spec") },
	{ name = "PanelMath", tests = require("./PanelMath.spec") },
	{ name = "Qte", tests = require("./Qte.spec") },
	{ name = "Heist", tests = require("./Heist.spec") },
	{ name = "Hud", tests = require("./Hud.spec") },
	{ name = "Impact", tests = require("./Impact.spec") },
	{ name = "Limbs", tests = require("./Limbs.spec") },
	{ name = "Route", tests = require("./Route.spec") },
	{ name = "CarMods", tests = require("./CarMods.spec") },
}

local passed, failed = 0, 0

for _, spec in specs do
	local names = {}
	for name in spec.tests do
		table.insert(names, name)
	end
	table.sort(names)

	for _, name in names do
		local ok, err = pcall(spec.tests[name])
		if ok then
			passed += 1
			print(`PASS {spec.name}: {name}`)
		else
			failed += 1
			print(`FAIL {spec.name}: {name}: {err}`)
		end
	end
end

print(`{passed} passed, {failed} failed`)

if failed > 0 then
	require("@lune/process").exit(1)
end
