--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function makeTests(): { [string]: () -> () }
	local Flight = loadShared("Logic/Flight")
	local Vehicles = loadShared("Config/Vehicles")

	local STEP = 1 / 60

	-- A flight without an engine: flat ground at height 0, on which the landing gear holds the craft up and level.
	local function craft(id: string, at: Vector3?, speed: number?, power: number?): any
		local spec = Vehicles[id]
		local cf = CFrame.new(at or Vector3.new(0, 0, 0))
		return {
			air = spec.air,
			top = spec.topSpeed,
			cf = cf,
			v = Vector3.new(0, 0, -(speed or 0)),
			spin = Vector3.new(0, 0, 0),
			power = power or 0,
			alive = true,
			worst = 0, -- the hardest touch of the ground, studs/s down
		}
	end
	local function run(c: any, seconds: number, stick: (any) -> any)
		for _ = 1, math.round(seconds / STEP) do
			local input = stick(c)
			c.power = Flight.power(c.air, c.power, input, c.alive, STEP)
			local down = c.cf.Position.Y <= 0.02
			local state = {
				cframe = c.cf,
				velocity = c.v,
				spin = c.spin,
				power = c.power,
				grounded = down,
				height = c.cf.Position.Y,
				alive = c.alive,
			}
			local push, spin = Flight.step(c.air, c.top, state, input, STEP)
			c.v += push - Vector3.new(0, Flight.GRAVITY * STEP, 0)
			c.spin = spin
			local at = c.cf.Position + c.v * STEP
			local turned = c.cf.Rotation
			if spin.Magnitude > 1e-6 then
				turned = CFrame.fromAxisAngle(spin.Unit, spin.Magnitude * STEP) * turned
			end
			if at.Y <= 0 then
				c.worst = math.max(c.worst, -c.v.Y)
				at = Vector3.new(at.X, 0, at.Z)
				c.v = Vector3.new(c.v.X, math.max(0, c.v.Y), c.v.Z)
				local yaw = Flight.headingOf(turned.LookVector)
				local pitch = math.max(0, Flight.pitchOf(turned))
				turned = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch * 0.9, 0, 0)
			end
			c.cf = CFrame.new(at) * turned
		end
	end
	local function hold(throttle: number, turn: number, lift: number): (any) -> any
		return function()
			return { throttle = throttle, turn = turn, lift = lift }
		end
	end
	local planes, helis = {}, {}
	for id, spec in Vehicles do
		if spec.air then
			table.insert(if spec.air.kind == "heli" then helis else planes, id)
		end
	end

	return {
		["there are helicopters, a propeller plane and jets"] = function()
			expect.eq(#helis, 2)
			expect.eq(#planes, 3)
		end,
		["a helicopter lifts off with up and hovers when the keys are let go"] = function()
			for _, id in helis do
				local c = craft(id)
				run(c, 6, hold(0, 0, 1))
				expect.truthy(c.cf.Position.Y > 60)
				run(c, 4, hold(0, 0, 0))
				local y = c.cf.Position.Y
				run(c, 5, hold(0, 0, 0))
				expect.truthy(math.abs(c.cf.Position.Y - y) < 1)
				expect.truthy(c.v.Magnitude < 1)
			end
		end,
		["a helicopter does not lift off by itself"] = function()
			local c = craft("HaldenHeron")
			run(c, 8, hold(1, 0, 0))
			expect.truthy(c.cf.Position.Magnitude < 1)
		end,
		["a helicopter reaches its speed forward, stops by itself and turns right with +1"] = function()
			local c = craft("HaldenHeron", Vector3.new(0, 200, 0), 0, 1)
			run(c, 8, hold(1, 0, 0))
			expect.truthy(-c.v.Z > c.top * 0.95)
			expect.truthy(-c.v.Z < c.top * 1.05)
			expect.truthy(math.abs(c.cf.Position.Y - 200) < 5)
			expect.truthy(Flight.pitchOf(c.cf) < -0.1)
			run(c, 6, hold(0, 0, 0))
			expect.truthy(c.v.Magnitude < 2)
			run(c, 1, hold(0, 1, 0))
			expect.truthy(c.cf.LookVector.X > 0.5)
		end,
		["a helicopter put down with the key held lands softly"] = function()
			local c = craft("HaldenHeron", Vector3.new(0, 150, 0), 0, 1)
			run(c, 14, hold(0, 0, -1))
			expect.eq(c.cf.Position.Y, 0)
			expect.truthy(c.worst < Flight.SCRATCH * 0.5)
		end,
		["a helicopter left on the ground does not slide or spin away"] = function()
			local c = craft("HaldenHeron", nil, 20, 0)
			c.spin = Vector3.new(0, 2, 0)
			run(c, 3, function()
				return nil
			end)
			expect.truthy(c.v.Magnitude < 0.6)
			expect.truthy(math.abs(c.spin.Y) < 0.05)
		end,
		["a helicopter whose engine is dead comes down, hard but not like a stone"] = function()
			local c = craft("HaldenHeron", Vector3.new(0, 300, 0), 60, 1)
			c.alive = false
			run(c, 10, hold(0, 0, 1))
			expect.eq(c.cf.Position.Y, 0)
			expect.truthy(c.worst > Flight.SCRATCH)
			expect.truthy(c.worst < 160)
		end,
		["planes stay down when slow, take off within the runway and climb"] = function()
			for _, id in planes do
				local c = craft(id)
				run(c, 1, hold(1, 0, 1))
				expect.truthy(c.cf.Position.Y < 0.5)
				local far = 0
				run(c, 12, function(now: any): any
					if now.cf.Position.Y < 3 then
						far = math.max(far, -now.cf.Position.Z)
					end
					local _, lift = Flight.steer(now.cf, 0, 0.35)
					return { throttle = 1, turn = 0, lift = lift }
				end)
				expect.truthy(far < 700)
				expect.truthy(c.cf.Position.Y > 80)
			end
		end,
		["planes fly level and straight with the stick let go, at their top speed"] = function()
			for _, id in planes do
				local c = craft(id, Vector3.new(0, 400, 0), Vehicles[id].topSpeed, 1)
				run(c, 10, hold(0, 0, 0))
				expect.truthy(math.abs(c.cf.Position.Y - 400) < 25)
				expect.truthy(math.abs(c.cf.Position.X) < 5)
				expect.truthy(c.v.Magnitude > c.top * 0.93)
			end
		end,
		["the stick turns a plane right, banking right, without losing its height"] = function()
			for _, id in planes do
				local c = craft(id, Vector3.new(0, 400, 0), Vehicles[id].topSpeed * 0.8, 0.8)
				run(c, 1.2, function(now: any): any
					local _, lift = Flight.steer(now.cf, 0, 0)
					return { throttle = 0, turn = 1, lift = lift }
				end)
				expect.truthy(c.cf.LookVector.X > 0.4)
				expect.truthy(Flight.rollOf(c.cf) < -0.3)
				expect.truthy(math.abs(c.cf.Position.Y - 400) < 25)
			end
		end,
		["a plane follows the view round to any heading and stays there"] = function()
			for _, id in planes do
				local c = craft(id, Vector3.new(0, 200, 0), Vehicles[id].topSpeed * 0.8, 0.8)
				run(c, 8, function(now: any): any
					local turn, lift = Flight.steer(now.cf, -2.5, 0.2)
					return { throttle = 0, turn = turn, lift = lift }
				end)
				local yaw, pitch = Flight.headingOf(c.cf.LookVector), Flight.pitchOf(c.cf)
				expect.truthy(math.abs(Flight.wrap(yaw + 2.5)) < 0.06, `{id} heading {yaw}`)
				expect.truthy(math.abs(pitch - 0.2) < 0.08, `{id} pitch {pitch}`)
				expect.truthy(math.abs(Flight.rollOf(c.cf)) < 0.1, `{id} roll {Flight.rollOf(c.cf)}`)
			end
		end,
		["a plane without power drops its nose and comes down instead of hanging in the air"] = function()
			for _, id in planes do
				local c = craft(id, Vector3.new(0, 400, 0), 30, 0)
				run(c, 0.7, hold(0, 0, 1))
				expect.truthy(Flight.pitchOf(c.cf) < 0, `{id} pitch {Flight.pitchOf(c.cf)}`)
				run(c, 38, hold(0, 0, 0))
				expect.truthy(c.cf.Position.Y < 200, `{id} height {c.cf.Position.Y}`)
			end
		end,
		["a plane can be landed and braked to a stop"] = function()
			for _, id in planes do
				local take = Vehicles[id].air.takeoff
				local c = craft(id, Vector3.new(0, 60, 0), take * 1.3, 0.35)
				run(c, 14, function(now: any): any
					local high = now.cf.Position.Y
					local _, lift = Flight.steer(now.cf, 0, if high > 14 then -0.2 else 0.02)
					if high < 0.1 then
						return { throttle = -1, turn = 0, lift = 0 }
					end
					return { throttle = -0.1, turn = 0, lift = lift }
				end)
				expect.truthy(c.cf.Position.Y < 0.1)
				expect.truthy(c.worst < Flight.SCRATCH)
				expect.truthy(c.v.Magnitude < 15)
			end
		end,
		["nothing climbs far above the ceiling"] = function()
			for _, id in { "HaldenHeron", "ValmontAzur", "HaldenWasp" } do
				local c = craft(id, Vector3.new(0, Flight.CEILING - 250, 0), Vehicles[id].topSpeed * 0.9, 1)
				run(c, 25, hold(0, 0, 1))
				expect.truthy(c.cf.Position.Y < Flight.CEILING + 180, `{id} height {c.cf.Position.Y}`)
			end
		end,
		["out at sea the stick turns home, within bounds it is left alone"] = function()
			expect.eq(Flight.home(CFrame.new(Flight.CENTER)), nil)
			local out = Flight.CENTER + Vector3.new(0, 300, -Flight.BORDER - 50)
			local c = craft("HaldenWasp", out, 400, 1)
			run(c, 12, function(now: any): any
				return { throttle = 0, turn = Flight.home(now.cf) or 0, lift = 0 }
			end)
			expect.eq(Flight.home(c.cf), nil)
			expect.truthy((c.cf.Position - Flight.CENTER).Magnitude < Flight.BORDER + 50)
		end,
		["turning and braking are no crash, a wall is"] = function()
			local v = Vector3.new(0, 0, -300)
			expect.eq(Flight.lost(v, Vector3.new(300, 0, 0), 0.1), 0)
			expect.eq(Flight.lost(v, v * 0.97, 0.1), 0)
			expect.eq(Flight.damage(Flight.lost(v, Vector3.new(0, 0, 10), 0.1)), 1)
			expect.eq(Flight.damage(Flight.SCRATCH), 0)
			expect.truthy(Flight.damage(70) > 0.3)
			expect.truthy(Flight.damage(70) < 0.6)
		end,
	}
end

return makeTests()
