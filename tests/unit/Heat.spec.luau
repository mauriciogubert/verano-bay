--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local H = loadShared("Logic/Heat")

	return {
		["minimum crimes"] = function()
			expect.eq(H.applyCrime(0, "Carjack"), 1)
			expect.eq(H.applyCrime(3, "Carjack"), 3)
			expect.eq(H.applyCrime(0, "CornerStore"), 2)
			expect.eq(H.applyCrime(1, "Bank"), 4)
		end,
		["plus one with caps"] = function()
			expect.eq(H.applyCrime(0, "FirePublic"), 1)
			expect.eq(H.applyCrime(2, "FirePublic"), 3)
			expect.eq(H.applyCrime(3, "FirePublic"), 3)
			expect.eq(H.applyCrime(4, "FirePublic"), 4)
			expect.eq(H.applyCrime(3, "AttackPolice"), 4)
			expect.eq(H.applyCrime(4, "AttackPolice"), 4)
			expect.eq(H.applyCrime(4, "KnockdownCivilian"), 4)
		end,
		["only downing police reaches 5"] = function()
			expect.eq(H.applyCrime(4, "KnockdownPolice"), 5)
			expect.eq(H.applyCrime(5, "KnockdownPolice"), 5)
			expect.eq(H.applyCrime(5, "FirePublic"), 5)
		end,
		["unknown crime errors"] = function()
			expect.errors(function()
				H.applyCrime(0, "Jaywalking")
			end, "unknown crime")
		end,
		["evade timer"] = function()
			expect.eq(H.evadeSeconds(0, false), 0)
			expect.eq(H.evadeSeconds(1, false), 14)
			expect.eq(H.evadeSeconds(5, false), 38)
			expect.eq(H.evadeSeconds(5, true), 19)
		end,
		["search radius and response"] = function()
			expect.eq(H.searchRadius(1), 250)
			expect.eq(H.searchRadius(5), 650)
			expect.eq(H.response(0), nil)
			expect.eq(H.response(2).cars, 2)
			expect.eq(H.response(3).roadblock, true)
			expect.eq(H.response(4).heli, true)
			expect.eq(H.response(5).spikes, true)
		end,
		["jail sentence"] = function()
			expect.eq(H.sentence(2), 60)
			expect.eq(H.sentence(5), 105)
		end,
	}
end

return makeTests()
