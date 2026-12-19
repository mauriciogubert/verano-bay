--!strict
-- Lune simulation runner (engine code + fake Roblox). Run from the repo root: lune run tests/sim/run
-- Each spec file returns { [testName]: () -> () } and is listed here by hand.

type Spec = { name: string, tests: { [string]: () -> () } }

local specs: { Spec } = {
	{ name = "Net", tests = require("./Net.sim") },
	{ name = "Data", tests = require("./Data.sim") },
	{ name = "ClientBoot", tests = require("./ClientBoot.sim") },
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

-- Exit explicitly: engine code leaves background threads running (Analytics flushes
-- every 30 s), which would keep Lune alive forever.
require("@lune/process").exit(if failed > 0 then 1 else 0)
