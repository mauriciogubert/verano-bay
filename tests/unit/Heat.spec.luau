--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local H = loadShared("Logic/Heat")

	return {
		["each crime lifts to its own level and never lowers"] = function()
			expect.eq(H.applyCrime(0, "Carjack"), 1)
			expect.eq(H.applyCrime(3, "Carjack"), 3)
			expect.eq(H.applyCrime(0, "CornerStore"), 1)
			expect.eq(H.applyCrime(1, "KnockdownCivilian"), 2)
			expect.eq(H.applyCrime(0, "KnockdownPolice"), 3)
			expect.eq(H.applyCrime(1, "Bank"), 4)
			expect.eq(H.applyCrime(2, "TrespassMilitary"), 4)
			expect.eq(H.applyCrime(3, "DestroyHelicopter"), 5)
			expect.eq(H.applyCrime(5, "FirePublic"), 5)
		end,
		["only a tank or sustained carnage reaches six"] = function()
			expect.eq(H.applyCrime(0, "StealTank"), 6)
			expect.eq(H.applyCrime(5, "Carnage"), 6)
			expect.eq(H.applyCrime(5, "KnockdownPolice"), 5)
			expect.eq(H.applyCrime(5, "DestroyHelicopter"), 5)
		end,
		["unknown crime errors"] = function()
			expect.errors(function()
				H.applyCrime(0, "Jaywalking")
			end, "unknown crime")
		end,
		["carrying on makes it worse"] = function()
			expect.eq(H.escalate(1, 10, 0, 0), nil)
			expect.eq(H.escalate(1, 41, 0, 0), "Fleeing")
			expect.eq(H.escalate(3, 5, 2, 0), nil)
			expect.eq(H.escalate(3, 5, 3, 0), "Officers4")
			expect.eq(H.escalate(4, 101, 0, 0), "LongShootout")
			expect.eq(H.escalate(4, 5, 9, 0), "LongShootout")
			expect.eq(H.escalate(5, 30, 9, 100), nil)
			expect.eq(H.escalate(5, 61, 9, 30), "Carnage")
			expect.eq(H.escalate(6, 999, 99, 999), nil)
			expect.eq(H.applyCrime(3, H.escalate(3, 5, 3, 0)), 4)
		end,
		["evade timer"] = function()
			expect.eq(H.evadeSeconds(0, false), 0)
			expect.eq(H.evadeSeconds(1, false), 14)
			expect.eq(H.evadeSeconds(5, false), 38)
			expect.eq(H.evadeSeconds(5, true), 19)
			expect.eq(H.evadeSeconds(6, true), math.huge)
		end,
		["search radius and response"] = function()
			expect.eq(H.searchRadius(1), 250)
			expect.eq(H.searchRadius(5), 650)
			expect.eq(H.response(0), nil)
			expect.eq(H.response(1).taser, true)
			expect.eq(H.response(1).shoot, false)
			expect.eq(H.response(2).roadblock, true)
			expect.eq(H.response(3).helis, 1)
			expect.eq(H.response(4).rappel, true)
			expect.eq(H.response(5).helis, 2)
			expect.eq(H.response(6).tanks > 0, true)
		end,
		["jail sentence"] = function()
			expect.eq(H.sentence(2), 60)
			expect.eq(H.sentence(5), 105)
		end,
	}
end

return makeTests()
