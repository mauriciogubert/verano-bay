--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function near(a, b, tolerance: number, label: string)
	expect.truthy((a - b).Magnitude <= tolerance, `{label}: {a} vs {b}`)
end

-- A flat floor at height 0 for Grenade.simulate.
local function floor(from, delta)
	local to = from + delta
	if from.Y > 0 and to.Y <= 0 then
		return from + delta * (from.Y / (from.Y - to.Y)), Vector3.new(0, 1, 0)
	end
	return nil, nil
end

local function open(_from, _delta)
	return nil, nil
end

local function makeTests(): { [string]: () -> () }
	local Grenade = loadShared("Logic/Grenade")

	return {
		["position follows the ballistic path"] = function()
			local origin, velocity = Vector3.new(0, 10, 0), Vector3.new(10, 0, 0)
			near(Grenade.position(origin, velocity, 20, 0), origin, 1e-9, "t = 0")
			near(Grenade.position(origin, velocity, 20, 1), Vector3.new(10, 0, 0), 1e-9, "t = 1")
			near(Grenade.velocityAt(velocity, 20, 0.5), Vector3.new(10, -10, 0), 1e-9, "velocity")
		end,
		["the throw leaves the look raised by 8 degrees at full speed"] = function()
			local v = Grenade.launchVelocity(Vector3.new(0, 0, -1), 75, 8)
			expect.truthy(math.abs(v.Magnitude - 75) < 1e-6, "speed")
			expect.truthy(math.abs(math.deg(math.asin(v.Y / 75)) - 8) < 1e-6, "pitch 8")
			expect.truthy(v.Z < 0 and math.abs(v.X) < 1e-9, "heading kept")
			local down = Grenade.launchVelocity(Vector3.new(1, -1, 0), 75, 8)
			expect.truthy(math.abs(math.deg(math.asin(down.Y / 75)) + 37) < 1e-3, "45 down becomes 37 down")
			local up = Grenade.launchVelocity(Vector3.new(0, 1, -0.01), 75, 8)
			expect.truthy(math.deg(math.asin(up.Y / 75)) <= 89 + 1e-3, "capped at 89 up")
		end,
		["landing on a flat plane"] = function()
			expect.eq(Grenade.timeToPlane(Vector3.new(0, 10, 0), Vector3.new(3, 0, 0), 20, 0), 1)
			expect.eq(Grenade.timeToPlane(Vector3.new(0, 0, 0), Vector3.new(0, 10, 0), 20, 0), 1)
			expect.eq(Grenade.timeToPlane(Vector3.new(0, 0, 0), Vector3.new(0, 10, 0), 20, 10), nil)
			local land = Grenade.landingOnPlane(Vector3.new(0, 10, 0), Vector3.new(3, 0, 0), 20, 0)
			near(land, Vector3.new(3, 0, 0), 1e-9, "land")
		end,
		["a stepped flight stops at the first hit"] = function()
			local flight = Grenade.simulate(Vector3.new(0, 10, 0), Vector3.new(10, 0, 0), 20, 1 / 60, 4, floor)
			expect.truthy(flight.hit, "hit")
			expect.truthy(math.abs(flight.time - 1) < 0.01, `time {flight.time}`)
			near(flight.pos, Vector3.new(10, 0, 0), 0.1, "pos")
			near(flight.normal, Vector3.new(0, 1, 0), 1e-9, "normal")
		end,
		["a flight that hits nothing bursts in the air at maxFlight"] = function()
			local origin, velocity = Vector3.new(0, 10, 0), Vector3.new(10, 5, 0)
			local flight = Grenade.simulate(origin, velocity, 20, 1 / 60, 2, open)
			expect.falsy(flight.hit, "no hit")
			expect.eq(flight.time, 2)
			near(flight.pos, Grenade.position(origin, velocity, 20, 2), 1e-6, "pos")
			expect.eq(flight.normal, nil)
		end,
		["the arc samples run from the hand to the landing"] = function()
			local origin, velocity = Vector3.new(0, 10, 0), Vector3.new(10, 0, 0)
			local points = Grenade.sample(origin, velocity, 20, 11, 1)
			expect.eq(#points, 11)
			near(points[1], origin, 1e-9, "first")
			near(points[11], Vector3.new(10, 0, 0), 1e-9, "last")
			near(points[6], Grenade.position(origin, velocity, 20, 0.5), 1e-9, "middle")
		end,
		["the blast sits off the surface a fuse after the hit"] = function()
			local ground = { pos = Vector3.new(5, 0, 0), normal = Vector3.new(0, 1, 0), time = 0.4, hit = true }
			local pos, delay = Grenade.blast(ground, 0.15)
			near(pos, Vector3.new(5, Grenade.LIFT, 0), 1e-9, "lifted")
			expect.truthy(math.abs(delay - 0.55) < 1e-9, "delay")
			pos, delay = Grenade.blast({ pos = Vector3.new(1, 2, 3), time = 4, hit = false }, 0.15)
			near(pos, Vector3.new(1, 2, 3), 1e-9, "air burst")
			expect.eq(delay, 4)
		end,
		["a broadcast grenade recovers its flight time"] = function()
			local origin, velocity = Vector3.new(0, 10, 0), Vector3.new(10, 0, 0)
			local landed = Grenade.flightTime(origin, velocity, 20, Vector3.new(10, Grenade.LIFT, 0), 1.15, 0.15)
			expect.truthy(math.abs(landed - 1) < 1e-9, "ground blast")
			local air = Grenade.position(origin, velocity, 20, 4)
			expect.eq(Grenade.flightTime(origin, velocity, 20, air, 4, 0.15), 4)
		end,
		["damage is full inside half the radius and 25% at the edge"] = function()
			expect.eq(Grenade.falloff(0, 16), 1)
			expect.eq(Grenade.falloff(8, 16), 1)
			expect.eq(Grenade.falloff(12, 16), 0.625)
			expect.eq(Grenade.falloff(16, 16), 0.25)
			expect.eq(Grenade.falloff(16.01, 16), 0)
			expect.eq(Grenade.damageAt(85, 4, 16), 85)
			expect.eq(Grenade.damageAt(85, 16, 16), 21)
			expect.eq(Grenade.damageAt(85, 20, 16), 0)
		end,
	}
end

return makeTests()
