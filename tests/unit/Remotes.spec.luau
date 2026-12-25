--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Remotes = loadShared("Net/Remotes")

	return {
		["every c2s remote declares args and a rate limit"] = function()
			for name, def in Remotes do
				if def.dir == "c2s" then
					expect.eq(type(def.args), "table", name .. ".args")
					expect.truthy(type(def.ratePerSec) == "number" and def.ratePerSec > 0, name .. ".ratePerSec")
					expect.truthy(type(def.burst) == "number" and def.burst >= 1, name .. ".burst")
				end
			end
		end,
		["s2c remotes declare no args or rate limit"] = function()
			for name, def in Remotes do
				if def.dir == "s2c" then
					expect.eq(def.args, nil, name .. ".args")
					expect.eq(def.ratePerSec, nil, name .. ".ratePerSec")
				end
			end
		end,
		["Ping takes one string of at most 32 chars"] = function()
			expect.deepEq(Remotes.Ping.args, { { type = "string", maxLen = 32 } })
		end,
		["HitFx is an unreliable s2c remote"] = function()
			expect.eq(Remotes.HitFx.dir, "s2c")
			expect.eq(Remotes.HitFx.reliable, false)
		end,
		["ThrowGrenade takes an origin and a velocity, 2 a second"] = function()
			local def = Remotes.ThrowGrenade
			expect.eq(def.dir, "c2s")
			expect.eq(def.reliable, true)
			expect.deepEq(def.args, { { type = "Vector3" }, { type = "Vector3" } })
			expect.eq(def.ratePerSec, 2)
			expect.eq(def.burst, 3)
		end,
		["GrenadeFx is a reliable s2c remote"] = function()
			expect.eq(Remotes.GrenadeFx.dir, "s2c")
			expect.eq(Remotes.GrenadeFx.reliable, true)
		end,
	}
end

return makeTests()
