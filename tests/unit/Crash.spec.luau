--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function makeTests(): { [string]: () -> () }
	local Crash = loadShared("Logic/Crash")
	local Chassis = loadShared("Vehicles/Chassis")
	local Vehicles = loadShared("Config/Vehicles")

	local function sample(t: number, v: Vector3, yaw: number?)
		return { t = t, v = v, own = CFrame.Angles(0, yaw or 0, 0):VectorToObjectSpace(v) }
	end

	-- Feeds a drive to the watcher; true when it ever sees a jolt.
	local function jolts(step: number, seconds: number, tires: number, at: (number) -> (Vector3, number?)): boolean
		local history = {}
		for i = 0, math.ceil(seconds / step) do
			local v, yaw = at(i * step)
			local now = sample(i * step, v, yaw)
			if Crash.before(history, now, tires) then
				return true
			end
			table.insert(history, now)
		end
		return false
	end

	return {
		["braking to a stop is no crash, in any car, at any frame rate"] = function()
			for id, spec in Vehicles do
				if spec.air then
					continue
				end
				local tires = Chassis.hold(spec, spec.topSpeed)
				for _, step in { 1 / 60, 1 / 30, 1 / 15 } do
					local braked = jolts(step, 5, Chassis.hold(spec, 0), function(t)
						return Vector3.new(0, 0, -math.max(0, spec.topSpeed - Chassis.hold(spec, 0) * t))
					end)
					expect.eq(braked, false, id)
				end
				expect.eq(tires >= spec.brakeDecel, true, `{id}: the brakes are part of what the tires do`)
			end
		end,
		["a hard bend is no crash"] = function()
			expect.eq(
				jolts(1 / 60, 3, 80, function(t)
					local yaw = t * 2.5
					return CFrame.Angles(0, yaw, 0):VectorToWorldSpace(Vector3.new(0, 0, -150)), yaw
				end),
				false
			)
		end,
		["spinning around is no crash"] = function()
			expect.eq(
				jolts(1 / 60, 2, 80, function(t)
					return Vector3.new(0, 0, -90), t * 9
				end),
				false
			)
		end,
		["running into a wall is one, also when it is seen in steps"] = function()
			for _, step in { 1 / 60, 1 / 30, 1 / 15 } do
				local hit = jolts(step, 2, 100, function(t)
					return Vector3.new(0, 0, if t < 1 then -60 else 0)
				end)
				expect.eq(hit, true, `step {step}`)
			end
		end,
		["so is being hit while parked, but not a nudge"] = function()
			local function pushed(speed: number): boolean
				return jolts(1 / 60, 2, 80, function(t)
					return Vector3.new(if t < 1 then 0 else speed, 0, 0)
				end)
			end
			expect.eq(pushed(40), true)
			expect.eq(pushed(8), false)
		end,
		["braking up to something and bumping it softly is no crash"] = function()
			expect.eq(
				jolts(1 / 60, 3, 95, function(t)
					local v = 80 - 75 * t
					return Vector3.new(0, 0, if v > 9 then -v else 0)
				end),
				false
			)
		end,
	}
end

return makeTests()
