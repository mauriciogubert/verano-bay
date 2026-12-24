--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(`{label or "value"}: expected {expected} +/- {tolerance}, got {actual}`, 2)
	end
end

local function makeTests(): { [string]: () -> () }
	local VM = loadShared("Logic/VehicleMath")
	local Vehicles = loadShared("Config/Vehicles")

	return {
		["alignYaw pulls the nose toward the way the car moves"] = function()
			expect.eq(VM.alignYaw(0.1, 0.16), 0, "a small slide is the driver's")
			expect.truthy(VM.alignYaw(0.6, 0.16) < 0, "moving right of the nose: turn right")
			expect.truthy(VM.alignYaw(-0.6, 0.16) > 0, "moving left of the nose: turn left")
			expect.truthy(math.abs(VM.alignYaw(0.6, 0.5)) < math.abs(VM.alignYaw(0.6, 0.16)), "free")
		end,
		["easy handling: steering stays within the grip"] = function()
			for id, spec in Vehicles do
				if spec.bike or spec.air then
					continue
				end
				local sideways = (spec.grip.front + spec.grip.rear) / 2 * 1.95 * 196.2
				for _, v in { 40, 90, 150 } do
					local angle =
						VM.usefulSteer(VM.steerAngle(1, v, spec.maxSteer, spec.topSpeed), v, spec.wheelbase, sideways)
					expect.truthy(angle > 3, `{id} still steers at {v}`)
					expect.truthy(
						math.abs(VM.yawFor(angle, v, spec.wheelbase, sideways)) * v <= sideways + 0.01,
						`{id} within grip at {v}`
					)
				end
			end
			expect.eq(VM.usefulSteer(30, 5, 10, 70), 30, "full lock when parking")
			expect.truthy(VM.yawFor(10, 50, 10, 70) < 0, "right is a negative turn")
		end,
		["suspension: spring plus damper"] = function()
			near(VM.suspensionForce(0.5, 0, 20000, 1500), 10000, 1e-6)
			near(VM.suspensionForce(0.5, 2, 20000, 1500), 13000, 1e-6, "compressing")
			near(VM.suspensionForce(0.5, -2, 20000, 1500), 7000, 1e-6, "extending")
		end,
		["suspension: never pulls, zero when the ray misses"] = function()
			expect.eq(VM.suspensionForce(0, 5, 20000, 1500), 0, "no compression")
			expect.eq(VM.suspensionForce(-1, 0, 20000, 1500), 0, "miss")
			expect.eq(VM.suspensionForce(0.1, -10, 20000, 1500), 0, "fast rebound")
		end,
		["grip curve: peaks at 8 deg, 0.7 past 20 deg"] = function()
			near(VM.gripCurve(0), 0, 1e-9, "0")
			near(VM.gripCurve(8), 1, 1e-9, "8")
			near(VM.gripCurve(-8), 1, 1e-9, "-8")
			near(VM.gripCurve(14), 0.85, 1e-9, "14")
			near(VM.gripCurve(20), 0.7, 1e-9, "20")
			near(VM.gripCurve(45), 0.7, 1e-9, "45")
			expect.truthy(VM.gripCurve(4) < VM.gripCurve(7), "rising")
			expect.truthy(VM.gripCurve(10) > VM.gripCurve(18), "falling")
		end,
		["lateral force opposes slip and never overshoots"] = function()
			local f = VM.lateralForce(50, 5, 10000, 0.2, 75, 1 / 60)
			expect.truthy(f < 0, "opposes")
			near(f, -VM.gripCurve(VM.slipAngle(50, 5)) * 10000 * 0.2, 1e-6, "grip-limited")
			-- tiny drift: capped at the force that stops it in one step
			near(VM.lateralForce(0, 0.01, 10000, 0.2, 75, 1 / 60), -0.01 * 75 * 60, 1e-6, "cap")
			expect.eq(VM.lateralForce(50, 5, 0, 0.2, 75, 1 / 60), 0, "airborne")
		end,
		["friction circle clamps the combined force"] = function()
			local x, y = VM.frictionCircle(300, 400, 1000)
			expect.eq(x, 300)
			expect.eq(y, 400)
			x, y = VM.frictionCircle(3000, 4000, 1000)
			near(x, 600, 1e-9, "x")
			near(y, 800, 1e-9, "y")
			near(math.sqrt(x * x + y * y), 1000, 1e-9, "length")
			x, y = VM.frictionCircle(-3000, 0, 1000)
			near(x, -1000, 1e-9, "sign kept")
		end,
		["torque curve interpolates and holds at the ends"] = function()
			local c = { { rpm = 1000, torque = 100 }, { rpm = 3000, torque = 300 } }
			expect.eq(VM.torqueAt(c, 500), 100)
			expect.eq(VM.torqueAt(c, 2000), 200)
			expect.eq(VM.torqueAt(c, 9000), 300)
		end,
		["gearbox: up at 6200, down at 2800, within range"] = function()
			expect.eq(VM.autoShift(2, 6300, 5), 3, "up")
			expect.eq(VM.autoShift(2, 6100, 5), 2, "hold high")
			expect.eq(VM.autoShift(3, 2700, 5), 2, "down")
			expect.eq(VM.autoShift(3, 2900, 5), 3, "hold low")
			expect.eq(VM.autoShift(5, 7000, 5), 5, "top gear")
			expect.eq(VM.autoShift(1, 900, 5), 1, "first gear")
		end,
		["engine rpm from speed, never below idle"] = function()
			local rpm = VM.engineRpm(2 * math.pi, 1, 1, 1, 0)
			near(rpm, 60, 1e-9, "1 rev/s = 60 rpm")
			expect.eq(VM.engineRpm(0, 1.1, 3.5, 4, 850), 850, "idle")
		end,
		["drive force: none at redline or without throttle"] = function()
			local c = { { rpm = 0, torque = 100 } }
			near(VM.driveForce(1, 3000, 6800, c, 2, 4, 1), 800, 1e-9, "full")
			near(VM.driveForce(0.5, 3000, 6800, c, 2, 4, 1), 400, 1e-9, "half")
			expect.eq(VM.driveForce(1, 6800, 6800, c, 2, 4, 1), 0, "redline")
			expect.eq(VM.driveForce(0, 3000, 6800, c, 2, 4, 1), 0, "no throttle")
		end,
		["pedals: brake while moving, reverse after 0.3 s held at a standstill"] = function()
			local s = VM.newDriveState()
			local drive, brake = VM.pedals(s, -1, 30, 1 / 60)
			expect.eq(drive, 0, "moving: no drive")
			expect.eq(brake, 1, "moving: brake")
			for _ = 1, 17 do
				drive, brake = VM.pedals(s, -1, 0, 1 / 60)
			end
			expect.falsy(s.reverse, "0.28 s: not yet")
			for _ = 1, 2 do
				drive, brake = VM.pedals(s, -1, 0, 1 / 60)
			end
			expect.truthy(s.reverse, "0.32 s: reverse")
			expect.eq(drive, -1, "reverse drive")
			drive, brake = VM.pedals(s, 1, -10, 1 / 60)
			expect.eq(brake, 1, "W brakes while reversing")
			expect.truthy(s.reverse, "still reverse while rolling back")
			drive, brake = VM.pedals(s, 1, 0, 1 / 60)
			expect.falsy(s.reverse, "W at a standstill leaves reverse")
			expect.eq(drive, 1)
		end,
		["pedals: letting go resets the reverse timer"] = function()
			local s = VM.newDriveState()
			for _ = 1, 15 do
				VM.pedals(s, -1, 0, 1 / 60)
			end
			VM.pedals(s, 0, 0, 1 / 60)
			for _ = 1, 15 do
				VM.pedals(s, -1, 0, 1 / 60)
			end
			expect.falsy(s.reverse)
		end,
		["steering narrows with speed"] = function()
			near(VM.steerAngle(1, 0, 30, 150), 30, 1e-9, "standstill")
			near(VM.steerAngle(-1, 150, 30, 150), -10.5, 1e-9, "top speed")
			near(VM.steerAngle(2, 0, 30, 150), 30, 1e-9, "input clamped")
		end,
		["collision damage formula"] = function()
			expect.eq(VM.collisionDamage(20, 300, 300), 0, "below 25")
			near(VM.collisionDamage(75, 300, 300), 60, 1e-9, "equal mass")
			near(VM.collisionDamage(75, 300, math.huge), 120, 1e-9, "world clamps to 2")
			near(VM.collisionDamage(75, 450, 100), 30, 1e-9, "light other clamps to 0.5")
		end,
		["speedometer conversion"] = function()
			near(VM.toMph(100), 62.6, 1e-9)
		end,
		["every car reaches its top speed on a straight"] = function()
			for id, spec in Vehicles do
				if spec.air then
					continue
				end
				local state = VM.newDriveState()
				local v, t, dt = 0, 0, 1 / 60
				while t < 60 and v < spec.topSpeed - 0.5 do
					local ratio = spec.gearRatios[state.gear]
					local rpm = VM.engineRpm(v, spec.wheelRadius, ratio, spec.finalDrive, spec.idleRpm)
					state.gear = VM.autoShift(state.gear, rpm, #spec.gearRatios)
					ratio = spec.gearRatios[state.gear]
					rpm = VM.engineRpm(v, spec.wheelRadius, ratio, spec.finalDrive, spec.idleRpm)
					local force =
						VM.driveForce(1, rpm, spec.redline, spec.torqueCurve, ratio, spec.finalDrive, spec.wheelRadius)
					local driven = if spec.drive == "FWD" then spec.grip.front else spec.grip.rear
					force =
						math.min(force, spec.mass * (196.2 + VM.downforceAccel(v, spec.aero.downforce)) * 0.5 * driven)
					v += (force / spec.mass - VM.dragAccel(v, spec.aero.drag) - 0.012 * 196.2) * dt
					t += dt
				end
				expect.truthy(v >= spec.topSpeed - 0.5, `{id} only reached {math.floor(v)} of {spec.topSpeed}`)
			end
		end,
	}
end

return makeTests()
