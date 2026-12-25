--!strict
-- Pure maths for the on-foot camera feel: damping, springs, roll, field of view, zoom distance and shot kick.
-- Numbers only (no Roblox datatypes), so Lune can test it. Yaw rate is positive when the camera turns left.

local Config = require("../Config/Camera")

-- The roll numbers. The shipped ones (Config/Camera) are all 0; tests and tuning pass their own.
export type RollTuning = {
	rollPerYawRate: number,
	rollStrafe: number,
	strafeCap: number,
	rollSlide: number,
	rollDrop: number,
	rollDive: number,
	rollRoll: number,
	rollMax: number,
	climbFallSpeed: number,
}

local SHIPPED_ROLL: RollTuning = {
	rollPerYawRate = Config.rollPerYawRate,
	rollStrafe = Config.rollStrafe,
	strafeCap = Config.strafeCap,
	rollSlide = Config.rollSlide,
	rollDrop = Config.rollDrop,
	rollDive = Config.rollDive,
	rollRoll = Config.rollRoll,
	rollMax = Config.rollMax,
	climbFallSpeed = Config.climbFallSpeed,
}

local CameraFeel = {}

-- Exponential approach to `target`; a time constant of zero or less jumps straight there.
function CameraFeel.damp(current: number, target: number, dt: number, tau: number): number
	if tau <= 0 then
		return target
	end
	return target + (current - target) * math.exp(-dt / tau)
end

-- Roll in degrees; positive leans the view into a right turn. `strafe` is the sideways speed in camera space over
-- Config.strafeSpeed (positive = moving right). `side` is the camera shoulder (1 right, -1 left): the state leans
-- go toward the strafe, or toward the shoulder when there is no strafe.
function CameraFeel.rollTarget(
	yawRateDeg: number,
	strafe: number,
	state: string,
	verticalSpeed: number,
	side: number,
	tuning: RollTuning?
): number
	local c: RollTuning = tuning or SHIPPED_ROLL
	local strafeTerm = math.clamp(strafe, -c.strafeCap, c.strafeCap) * c.rollStrafe
	local lean = if strafeTerm > 0 then 1 elseif strafeTerm < 0 then -1 elseif side < 0 then -1 else 1
	local roll = -yawRateDeg * c.rollPerYawRate + strafeTerm
	if state == "Slide" then
		roll += c.rollSlide * (if side < 0 then -1 else 1)
	end
	if state == "Dive" then
		roll += c.rollDive * lean
	elseif state == "Roll" then
		roll += c.rollRoll * lean
		if verticalSpeed < -c.climbFallSpeed then
			roll += c.rollDrop * lean
		end
	elseif state == "Vault" or verticalSpeed < -c.climbFallSpeed then
		roll += c.rollDrop * lean
	end
	return math.clamp(roll, -c.rollMax, c.rollMax)
end

-- Field of view of the scope step `step` (1-based, clamped to the steps there are), or nil without steps.
function CameraFeel.scopeFov(steps: { number }?, step: number): number?
	if steps == nil or #steps == 0 then
		return nil
	end
	return steps[math.clamp(math.floor(step + 0.5), 1, #steps)]
end

-- `scopeFov` is the scope step's field of view while scoped, nil otherwise.
function CameraFeel.fovTarget(state: string, speed: number, aiming: boolean, scopeFov: number?): number
	local c = Config
	if scopeFov then
		return scopeFov
	end
	if aiming then
		return c.baseFov * c.aimFovScale
	end
	if state == "Sprint" then
		local t = math.clamp((speed - c.sprintFovFrom) / (c.sprintFovTo - c.sprintFovFrom), 0, 1)
		return c.baseFov + (c.sprintFov - c.baseFov) * t
	end
	return c.baseFov
end

-- Which camera distance applies (a key of Config.zoom). Hip fire does not change it. `previousKey` is the distance
-- in use: a roll keeps it, so a roll from a walk stays close and one out of a sprint does not pump in and out.
-- `backward` is true while the body travels against the camera's look: a backward sprint keeps the normal distance.
-- `handgun` is true with a pistol or revolver in hand: its sprint keeps the normal distance (the reference
-- handgun run stays near the idle size). Dive and Vault use Normal (the reference does not pull back for them).
function CameraFeel.zoomKey(
	state: string,
	verticalSpeed: number,
	aiming: boolean,
	previousKey: string?,
	backward: boolean?,
	handgun: boolean?
): string
	if state == "WallRun" then
		return "WallRun"
	end
	if verticalSpeed < -Config.climbFallSpeed then
		return "Climb"
	end
	if aiming then
		return "Aim"
	end
	if state == "Roll" then
		return previousKey or "Normal"
	end
	if state == "Crouch" then
		return "Crouch"
	end
	if state == "Sprint" and backward ~= true and handgun ~= true then
		return "Sprint"
	end
	return "Normal"
end

function CameraFeel.zoomDistance(key: string, out: number?): number
	local stop = Config.zoom[key] or Config.zoom.Normal
	return stop.distance + (if key == "Aim" then 0 else out or 0)
end

-- How far out the player has the camera (studs past the normal distance) after zooming: `factor` > 1 goes out, < 1
-- comes in. 0 is the closest there is.
function CameraFeel.zoomOut(out: number, factor: number): number
	local near = Config.zoom.Normal.distance
	return math.clamp((near + out) * factor, near, Config.zoomFarthest) - near
end

-- Seconds the change from distance `fromKey` to distance `toKey` takes (95% of the way): the enter time of the new
-- distance, or the leave time of the old one when going back to normal. 0 when neither has one.
function CameraFeel.zoomSettle(fromKey: string, toKey: string): number
	local to = Config.zoom[toKey]
	local enter = if to then to.enter else nil
	if enter then
		return enter
	end
	local from = Config.zoom[fromKey]
	local leave = if from then from.leave else nil
	return leave or 0
end

-- The same change as a first-order time constant (zoomSettle / Config.zoomSettle).
function CameraFeel.zoomTau(fromKey: string, toKey: string): number
	return CameraFeel.zoomSettle(fromKey, toKey) / Config.zoomSettle
end

-- A critically damped spring covers 95% of a step at omega * t = 4.74.
local SPRING_95 = 4.74

-- One step of a critically damped spring from `x` (moving at `v` per second) toward `target`. It covers 95% of a
-- step change in `settle` seconds, never overshoots a step and, unlike `damp`, starts from the current velocity, so
-- a change of target never jumps. Returns the new position and velocity; a settle of 0 or less jumps there.
function CameraFeel.spring(x: number, v: number, target: number, dt: number, settle: number): (number, number)
	if settle <= 0 then
		return target, 0
	end
	local omega = SPRING_95 / settle
	local e = x - target
	local j = v + e * omega
	local decay = math.exp(-omega * dt)
	return target + (e + j * dt) * decay, (v - j * omega * dt) * decay
end

-- Pitch kick in degrees for one shot.
function CameraFeel.kick(recoilDeg: number): number
	return math.min(Config.kickMax, recoilDeg * Config.kickPerRecoilDeg)
end

-- The lag gap (x, z: world) with its part across the view scaled by `side`; (aheadX, aheadZ) is the unit flat
-- look. The part along the view is kept whole (a forward sprint still trails; a side run slides with the body,
-- r5a_043 52.52-52.82).
function CameraFeel.lagAlongView(x: number, z: number, aheadX: number, aheadZ: number, side: number): (number, number)
	local along = x * aheadX + z * aheadZ
	local ax, az = aheadX * along, aheadZ * along
	return ax + (x - ax) * side, az + (z - az) * side
end

-- Scales (x, y, z) down so its length is at most `max`.
function CameraFeel.clampMagnitude(x: number, y: number, z: number, max: number): (number, number, number)
	local len = math.sqrt(x * x + y * y + z * z)
	if len <= max or len < 1e-9 then
		return x, y, z
	end
	local k = max / len
	return x * k, y * k, z * k
end

return CameraFeel
