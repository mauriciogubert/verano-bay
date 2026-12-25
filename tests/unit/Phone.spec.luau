--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local Calls = loadShared("Logic/Calls")
	local Phone = loadShared("Logic/Phone")
	local Config = loadShared("Config/Phone")
	return {
		["a call rings, is answered, connects both and ends for both"] = function()
			local b = Calls.new()
			expect.eq(Calls.dial(b, 1, 2, 0), nil)
			expect.eq(Calls.with(b, 1), nil)
			expect.eq(Calls.answer(b, 1, 1), nil) -- the caller can't pick up
			expect.eq(Calls.answer(b, 2, 1), 1)
			expect.eq(Calls.with(b, 1), 2)
			expect.eq(Calls.with(b, 2), 1)
			Calls.hang(b, 2)
			expect.eq(Calls.with(b, 1), nil)
			expect.eq(Calls.dial(b, 2, 1, 2), nil)
		end,
		["busy lines and yourself"] = function()
			local b = Calls.new()
			Calls.dial(b, 1, 2, 0)
			expect.eq(Calls.dial(b, 3, 2, 0), "The line is busy")
			expect.eq(Calls.dial(b, 1, 3, 0), "You're already on the phone")
			expect.eq(Calls.dial(b, 4, 4, 0), "That's you")
		end,
		["unanswered calls run out, answered ones don't"] = function()
			local b = Calls.new()
			Calls.dial(b, 1, 2, 0)
			Calls.dial(b, 3, 4, 0)
			Calls.answer(b, 4, 1)
			expect.eq(#Calls.expire(b, 10, 20), 0)
			local over = Calls.expire(b, 100, 20)
			expect.eq(#over, 1)
			expect.eq(over[1].b, 2)
			expect.eq(Calls.with(b, 3), 4)
		end,
		["chat carries nearby and down the phone"] = function()
			local b = Calls.new()
			expect.eq(Calls.hears(b, 1, 1, nil, 75), true)
			expect.eq(Calls.hears(b, 1, 2, 70, 75), true)
			expect.eq(Calls.hears(b, 1, 2, 80, 75), false)
			expect.eq(Calls.hears(b, 1, 2, nil, 75), false)
			Calls.dial(b, 1, 2, 0)
			expect.eq(Calls.hears(b, 1, 2, 4000, 75), false)
			Calls.answer(b, 2, 0)
			expect.eq(Calls.hears(b, 1, 2, 4000, 75), true)
			expect.eq(Calls.hears(b, 2, 1, nil, 75), true)
			expect.eq(Calls.hears(b, 1, 3, 4000, 75), false)
		end,
		["the tow plan is three a day"] = function()
			local tow = { plan = true }
			for _ = 1, 3 do
				expect.eq(Phone.towPrice(50000, false, tow, 7), 0)
				Phone.useFree(tow, 7)
			end
			expect.eq(Phone.freeLeft(tow, 7), 0)
			expect.eq(Phone.towPrice(50000, false, tow, 7) > 0, true)
			expect.eq(Phone.freeLeft(tow, 8), 3)
			expect.eq(Phone.towPrice(8000, true, {}, 7), 1000)
		end,
		["a bill takes half until it is paid"] = function()
			local take, left = Phone.garnish(1000, 200)
			expect.eq(take, 200)
			expect.eq(left, 800)
			take, left = Phone.garnish(1000, 5000)
			expect.eq(take, 500)
			expect.eq(left, 500)
		end,
		["every property fits more cars, ids are unique"] = function()
			local all, seen = {}, {}
			local slots = 0
			for _, p in Config.properties do
				expect.eq(seen[p.id], nil)
				seen[p.id], all[p.id] = true, true
				slots += p.slots
			end
			expect.eq(Phone.capacity(12, all), 12 + slots)
			expect.eq(Phone.capacity(12, {}), 12)
		end,
		["areas and fares"] = function()
			expect.eq(Phone.area(Vector3.new(10, 0, 20)), "Downtown")
			expect.eq(Phone.area(Vector3.new(5400, 0, -1900)), "Palmera")
			for _, t in Config.tiers do
				expect.eq(Phone.fare(t, 3000) > Phone.fare(t, 500), true)
			end
		end,
	}
end

return makeTests()
