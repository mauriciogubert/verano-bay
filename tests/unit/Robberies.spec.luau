--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Config = loadShared("Config/Robberies")
	local Hack = Config.Hack

	return {
		["hack marker is a triangle wave over [0, 1]"] = function()
			expect.truthy(math.abs(Hack.marker(0) - 0) < 1e-6, "start")
			expect.truthy(math.abs(Hack.marker(Hack.period / 4) - 0.5) < 1e-6, "quarter")
			expect.truthy(math.abs(Hack.marker(Hack.period / 2) - 1) < 1e-6, "half")
			expect.truthy(math.abs(Hack.marker(Hack.period * 3 / 4) - 0.5) < 1e-6, "three quarters")
			expect.truthy(math.abs(Hack.marker(Hack.period * 10) - 0) < 1e-6, "wraps")
		end,
		["hack hit window is the zone plus the slack"] = function()
			expect.eq(Hack.isHit(Hack.period / 4), true, "middle of the zone")
			expect.eq(Hack.isHit(0), false, "left end")
			expect.eq(Hack.isHit(Hack.period / 2), false, "right end")
			-- marker 0.37 is inside the slack, 0.35 is not
			expect.eq(Hack.isHit(0.37 * Hack.period / 2), true, "inside slack")
			expect.eq(Hack.isHit(0.35 * Hack.period / 2), false, "outside slack")
		end,
		["crew split is even with the remainder to the robber"] = function()
			local each, mine = Hack.split(1000, 3)
			expect.eq(each, 333, "each")
			expect.eq(mine, 334, "robber")
			each, mine = Hack.split(500, 1)
			expect.eq(each + 0, 500, "solo each")
			expect.eq(mine, 500, "solo")
			each, mine = Hack.split(3000, 4)
			expect.eq(each * 3 + mine, 3000, "nothing lost")
		end,
		["every robbery step is well formed"] = function()
			for id, def in Config.defs do
				expect.truthy(def.timeLimit > 0, id .. " time limit")
				for key, step in def.steps do
					expect.eq(step.kind, key, id .. "." .. key .. " kind")
					expect.truthy(step.hold > 0, id .. "." .. key .. " hold")
					if step.after then
						for _, k in step.after do
							expect.truthy(def.steps[k] ~= nil, id .. "." .. key .. " after " .. k)
						end
					end
				end
				if def.opensEvery then
					expect.truthy(def.openFor < def.opensEvery, id .. " open shorter than the cycle")
				end
			end
		end,
		["plan values: jewelers 720/480, bank 1200 with $1,000 carts"] = function()
			expect.eq(Config.defs.Jewelry.opensEvery, 720, "jewelers cycle")
			expect.eq(Config.defs.Jewelry.openFor, 480, "jewelers open")
			expect.eq(Config.defs.Jewelry.steps.case.cash, 500, "case")
			expect.eq(Config.defs.Jewelry.steps.safe.cash, 3000, "safe")
			expect.eq(Config.defs.Bank.opensEvery, 1200, "bank cycle")
			expect.eq(Config.defs.Bank.steps.cart.cash, 1000, "cart")
		end,
	}
end

return makeTests()
