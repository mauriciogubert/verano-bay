--!strict
-- How aircraft fly, pure: from where one is and what the pilot does to what its speed and its turning should become.
-- Vehicles/Aircraft puts it on the parts. Easy handling on purpose: a helicopter stops by itself when nothing is
-- pressed, and a plane flies where its nose points as long as it is fast enough.
-- Units: studs, studs/s, radians. The nose is the look vector.

export type Air = {
	kind: "heli" | "plane",
	accel: number, -- studs/s^2
	climb: number, -- helicopter: studs/s straight up
	takeoff: number, -- plane: the speed at which the wings carry it
	turn: number, -- radians/s at full deflection
	pitch: number, -- plane: radians/s at full deflection
	bank: number, -- radians it leans in a full turn
	span: number, -- wing tip to wing tip, or across the rotor
	wing: { number }?, -- plane: height above the ground, middle (z) and depth of the wing
}

-- throttle: helicopter forward and back, plane more and less power. turn: + right. lift: + up (a plane's nose).
export type Input = { throttle: number, turn: number, lift: number }

export type State = {
	cframe: CFrame,
	velocity: Vector3, -- on the ground: against what it stands on
	spin: Vector3,
	power: number, -- 0..1: rotor speed, or the plane's throttle
	grounded: boolean,
	height: number, -- of the landing gear above whatever is below, math.huge when far
	alive: boolean, -- the engine works
}

local Flight = {}

Flight.GRAVITY = 196.2
Flight.CEILING = 1300 -- studs above the sea: from here on it climbs less and less
Flight.CEILING_SOFT = 200
Flight.HOVER = 0.85 -- rotor speed at which a helicopter leaves the ground
Flight.CENTER = Vector3.new(1800, 0, 0) -- the middle of the island
Flight.BORDER = 8200 -- studs from there: aircraft are turned back

local SPOOL_UP, SPOOL_DOWN = 0.4, 0.3 -- rotor, per second
local THROTTLE = 0.55 -- plane, per second
local UP = Vector3.new(0, 1, 0)
local MAX_PITCH = 1.15
local GROUND_BRAKE = 55
local GLIDE = 38 -- studs/s^2 a steep dive adds to the speed

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function toward(from: number, to: number, most: number): number
	return from + math.clamp(to - from, -most, most)
end

function Flight.pitchOf(cf: CFrame): number
	return math.asin(math.clamp(cf.LookVector.Y, -1, 1))
end

-- + when the right wing is the higher one.
function Flight.rollOf(cf: CFrame): number
	return math.atan2(cf.RightVector.Y, cf.UpVector.Y)
end

function Flight.headingOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

function Flight.wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- What to do with the stick so that the nose comes round to a heading and a pitch: turn and lift, -1..1.
function Flight.steer(cf: CFrame, heading: number, pitch: number): (number, number)
	local off = Flight.wrap(Flight.headingOf(cf.LookVector) - heading)
	return math.clamp(off * 2.4, -1, 1), math.clamp((pitch - Flight.pitchOf(cf)) * 3, -1, 1)
end

-- Rotor or throttle after dt. Without a pilot (input nil) or with a dead engine it runs down.
function Flight.power(air: Air, power: number, input: Input?, alive: boolean, dt: number): number
	if input == nil or not alive then
		return math.max(0, power - SPOOL_DOWN * dt)
	elseif air.kind == "heli" then
		return math.min(1, power + SPOOL_UP * dt)
	end
	return math.clamp(power + input.throttle * THROTTLE * dt, 0, 1)
end

-- 1 down low, 0 where it can climb no higher.
function Flight.thin(y: number): number
	return math.clamp((Flight.CEILING - y) / Flight.CEILING_SOFT, 0, 1)
end

-- Turning that brings the body to a pitch and a roll while it yaws at `yaw` (+ right).
local function attitude(cf: CFrame, pitchRate: number, roll: number, yaw: number): Vector3
	local look = cf.LookVector
	local flat = level(look)
	local side = if flat.Magnitude > 1e-3 then flat.Unit:Cross(UP) else cf.RightVector
	return UP * -yaw + side * pitchRate + look * math.clamp((Flight.rollOf(cf) - roll) * 4, -3, 3)
end

local function heli(air: Air, top: number, s: State, input: Input?, dt: number): (Vector3, Vector3)
	local cf, v = s.cframe, s.velocity
	if s.power < Flight.HOVER or not s.alive or input == nil then
		if s.grounded then
			return -level(v) * math.min(1, dt * 3), s.spin * Vector3.new(1, math.max(0, 1 - dt * 4), 1)
		end
		-- Coming down without power: the rotor still brakes the fall, and the body slowly spins.
		local fall = math.max(0, -v.Y - 70)
		local dv = Vector3.new(0, math.min(Flight.GRAVITY * 0.55 + fall * 3, Flight.GRAVITY * 1.5) * dt, 0)
		local spin = attitude(cf, math.clamp((-0.12 - Flight.pitchOf(cf)) * 2, -1, 1), 0.15, 2.4)
		return dv - level(v) * math.min(1, dt * 0.25), s.spin:Lerp(spin, math.min(1, dt * 2))
	end
	local lift = input.lift
	if s.grounded and lift <= 0 then
		return -level(v) * math.min(1, dt * 3), s.spin * Vector3.new(1, math.max(0, 1 - dt * 4), 1)
	end
	local flat = level(cf.LookVector)
	local nose = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local ahead = input.throttle * top * (if input.throttle < 0 then 0.4 else 1)
	local up = lift * air.climb * (if lift > 0 then Flight.thin(cf.Position.Y) else 1)
	-- Settles onto the ground instead of dropping on it.
	up = math.max(up, -(6 + math.max(0, s.height) * 1.1))
	local miss = nose * ahead - level(v)
	local push = if miss.Magnitude > air.accel * dt then miss.Unit * air.accel * dt else miss
	local rise = toward(v.Y, up, air.accel * 1.6 * dt) - v.Y
	local dv = Vector3.new(push.X, Flight.GRAVITY * dt + rise, push.Z)
	local fast = level(v):Dot(nose) / top
	local tilt = -0.2 * fast - 0.22 * math.clamp(miss:Dot(nose) / (top * 0.5), -1, 1)
	local roll = -input.turn * air.bank * (0.25 + 0.75 * math.abs(fast))
	local pitchRate = math.clamp((tilt - Flight.pitchOf(cf)) * 3, -1.5, 1.5)
	return dv, s.spin:Lerp(attitude(cf, pitchRate, roll, input.turn * air.turn), math.min(1, dt * 6))
end

local function plane(air: Air, top: number, s: State, input: Input?, dt: number): (Vector3, Vector3)
	local cf, v = s.cframe, s.velocity
	local look = cf.LookVector
	local speed = v:Dot(look)
	local grip = math.clamp(speed / air.takeoff, 0, 1) -- how much the rudders do
	local carry = grip * grip -- how much of the weight the wings hold
	local stick: Input = input or { throttle = 0, turn = 0, lift = 0 }

	-- Along the nose: the engine, the air, and going up or down hill.
	local want = top * s.power
	local along
	if speed < want then
		along = math.min(air.accel * math.min(1, (want - speed) / (top * 0.12)), (want - speed) / dt)
	else
		along = -math.min(air.accel * 0.45, (speed - want) * 0.35)
	end
	if s.grounded then
		if s.power <= 0.01 then
			if stick.throttle < 0 and speed < 4 then
				along = toward(speed, -12, 20 * dt) / dt - speed / dt -- backs away from a wall
			else
				along = toward(speed, 0, (5 - math.min(stick.throttle, 0) * GROUND_BRAKE) * dt) / dt - speed / dt
			end
		end
	else
		along -= look.Y * GLIDE
	end
	local dv = look * (along * dt)

	if s.grounded and (speed < air.takeoff * 0.8 or stick.lift <= 0.12) then
		-- Rolling: the wheels keep it from sliding sideways, the nose wheel steers.
		local side = level(cf.RightVector)
		side = if side.Magnitude > 1e-3 then side.Unit else Vector3.new(1, 0, 0)
		dv -= side * (v:Dot(side) * math.min(1, dt * 9))
		dv += Vector3.new(0, Flight.GRAVITY * 0.5 * carry * dt, 0)
		local yaw = stick.turn * 1.1 * math.clamp(math.abs(speed) / 14, 0, 1) * (1 - 0.6 * grip)
		if speed < -1 then
			yaw = -yaw
		end
		local spin = s.spin
		return dv, spin + UP * ((-yaw - spin.Y) * math.min(1, dt * 8))
	end

	-- Flying: it goes where the nose points, as far as the wings hold.
	local all = v.Magnitude
	if all > 1 then
		local way = (v / all):Lerp(look, math.min(1, dt * 3.5 * grip))
		dv += way.Unit * all - v
	end
	dv += Vector3.new(0, Flight.GRAVITY * carry * dt, 0)
	local pitch = Flight.pitchOf(cf)
	local rate = stick.lift * air.pitch * grip
	rate -= (1 - carry) * 0.9 -- too slow: the nose drops until it is fast again
	-- Thin air: it can't be held nose up. A fast one feels it sooner.
	local thin = Flight.thin(cf.Position.Y + math.max(0, v.Y) * 0.8)
	if pitch > 0 then
		rate = math.min(rate, rate * thin - (1 - thin) * math.min(1.4, pitch * 3))
	end
	rate = math.min(rate, (MAX_PITCH - pitch) * 3)
	rate = math.max(rate, (-MAX_PITCH - pitch) * 3)
	local spin = attitude(cf, rate, -stick.turn * air.bank * grip, stick.turn * air.turn * grip)
	return dv, s.spin:Lerp(spin, math.min(1, dt * 7))
end

-- What to add to the speed this step (the lift that holds it up included), and how it should turn.
function Flight.step(air: Air, top: number, s: State, input: Input?, dt: number): (Vector3, Vector3)
	if air.kind == "heli" then
		return heli(air, top, s, input, dt)
	end
	return plane(air, top, s, input, dt)
end

-- Out over the open sea: the stick turns it home. nil within bounds.
function Flight.home(cf: CFrame): number?
	local out = level(cf.Position - Flight.CENTER)
	if out.Magnitude < Flight.BORDER then
		return nil
	end
	local turn = Flight.steer(cf, Flight.headingOf(-out), 0)
	return turn
end

-- Speed lost in a moment that no brake or climb explains, in studs/s. Turning does not count.
function Flight.lost(before: Vector3, after: Vector3, seconds: number): number
	return math.max(0, before.Magnitude - after.Magnitude - 110 * seconds)
end

Flight.SCRATCH = 32 -- studs/s lost without harm: a firm landing
Flight.TOTAL = 115 -- studs/s: nothing is left of it

-- Share of the whole health such a jolt takes, 0 to 1.
function Flight.damage(lost: number): number
	return math.clamp((lost - Flight.SCRATCH) / (Flight.TOTAL - Flight.SCRATCH), 0, 1)
end

-- How fast the engine sounds, 0 to 1.
function Flight.revs(air: Air, power: number, speedShare: number): number
	if air.kind == "heli" then
		return power * (0.72 + 0.28 * math.clamp(speedShare, 0, 1))
	end
	return math.clamp(0.18 + 0.82 * math.max(power, speedShare * 0.6), 0, 1)
end

return Flight
