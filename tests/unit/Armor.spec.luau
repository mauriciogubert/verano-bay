--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Armor = loadShared("Logic/Armor")
	return {
		["a hit wears the armor of its own region only"] = function()
			local pools = { Head = 10, Chest = 50, Arms = 20, Legs = 0 }
			expect.eq(Armor.absorb(pools, "LeftArm", 15), 0)
			expect.eq(Armor.absorb(pools, "RightArm", 15), 10, "the arms share one pool")
			expect.eq(Armor.absorb(pools, "RightLeg", 7), 7, "bare legs")
			expect.eq(Armor.absorb(pools, "Head", 30), 20)
			expect.deepEq(pools, { Head = 0, Chest = 50, Arms = 0, Legs = 0 })
		end,
		["nothing comes back from a zero or negative hit"] = function()
			local pools = { Head = 10, Chest = 50, Arms = 20, Legs = 0 }
			expect.eq(Armor.absorb(pools, "Chest", 0), 0)
			Armor.absorb(pools, "Chest", -5)
			expect.eq(pools.Chest, 50)
		end,
		["repair stops at the caps"] = function()
			local pools, caps =
				{ Head = 0, Chest = 50, Arms = 5, Legs = 0 }, { Head = 15, Chest = 60, Arms = 20, Legs = 0 }
			expect.eq(Armor.isFull(pools, caps), false)
			Armor.repair(pools, caps, 12)
			expect.deepEq(pools, { Head = 12, Chest = 60, Arms = 17, Legs = 0 })
			Armor.repair(pools, caps, math.huge)
			expect.eq(Armor.isFull(pools, caps), true)
		end,
	}
end

return makeTests()
