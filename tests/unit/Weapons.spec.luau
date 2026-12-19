--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

-- Lune has no Random datatype. Weapons.spread only calls NextNumber, so the port uses a
-- seeded Park-Miller generator; the Studio spec uses Roblox's Random.
local Random = {
	new = function(seed: number)
		local state = seed
		return {
			NextNumber = function(_self): number
				state = (state * 16807) % 2147483647
				return state / 2147483647
			end,
		}
	end,
}

local function makeTests(): { [string]: () -> () }
	local Config = loadShared("Config/Weapons")
	local Weapons = loadShared("Logic/Weapons")

	return {
		["fire interval comes from rpm"] = function()
			expect.eq(Weapons.interval(Config.list.P9), 0.2)
			expect.eq(Weapons.interval(Config.list.MX), 0.08)
		end,
		["headshots do 1.5x"] = function()
			expect.eq(Weapons.damageFor(Config.list.P9, false), 18)
			expect.eq(Weapons.damageFor(Config.list.P9, true), 27)
		end,
		["armor soaks damage first"] = function()
			local hp, left = Weapons.applyArmor(18, 50)
			expect.eq(hp, 0, "hp")
			expect.eq(left, 32, "armor")
			hp, left = Weapons.applyArmor(27, 10)
			expect.eq(hp, 17, "hp through")
			expect.eq(left, 0, "armor gone")
			hp, left = Weapons.applyArmor(12, 0)
			expect.eq(hp, 12, "no armor")
		end,
		["pellets stay inside the cone"] = function()
			local dir = Vector3.new(1, 0.2, -0.5).Unit
			local dirs = Weapons.spread(dir, 8, 5, Random.new(7))
			expect.eq(#dirs, 8, "count")
			for _, d in dirs do
				expect.truthy(math.abs(d.Magnitude - 1) < 1e-6, "unit")
				expect.truthy(math.deg(math.acos(math.clamp(d:Dot(dir), -1, 1))) <= 5.0001, "inside 5 degrees")
			end
		end,
		["spread is repeatable for a seed"] = function()
			local a = Weapons.spread(Vector3.new(0, 0, 1), 3, 5, Random.new(42))
			local b = Weapons.spread(Vector3.new(0, 0, 1), 3, 5, Random.new(42))
			for i = 1, 3 do
				expect.truthy((a[i] - b[i]).Magnitude < 1e-9, "same")
			end
		end,
		["rank gate blocks a rank-1 player from the MX"] = function()
			local ok, reason = Weapons.canBuy(Config.list.MX, 1, false, 100000)
			expect.falsy(ok)
			expect.eq(reason, "needs rank 5")
			expect.eq((Weapons.canBuy(Config.list.MX, 5, false, 6000)), true)
			expect.eq(select(2, Weapons.canBuy(Config.list.MX, 5, false, 5999)), "not enough cash")
			expect.eq(select(2, Weapons.canBuy(Config.list.P9, 1, true, 0)), "already owned")
		end,
		["police-only weapons are not sold at the counter"] = function()
			local ok, reason = Weapons.canBuy(Config.list.STUN, 1, false, 100000)
			expect.falsy(ok)
			expect.eq(reason, "not sold here")
		end,
		["ammo purchases stop at the cap"] = function()
			local add, cost = Weapons.ammoPurchase(30, 48)
			expect.eq(add, 30)
			expect.eq(cost, 60)
			add, cost = Weapons.ammoPurchase(100, 950)
			expect.eq(add, 49)
			expect.eq(cost, 98)
		end,
	}
end

return makeTests()
