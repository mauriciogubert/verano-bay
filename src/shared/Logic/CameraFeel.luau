--!strict
-- Pure maths for the on-foot camera feel: damping, roll, field of view, zoom and shot kick. Numbers only (no
-- Roblox datatypes), so Lune can test it. Yaw rate is positive when the camera turns left.

local Config = require("../Config/Camera")

local CameraFeel = {}

-- Exponential approach to `target`; a time constant of zero or less jumps straight there.
function CameraFeel.damp(current: number, target: number, dt: number, tau: number): number
	if tau <= 0 then
		return target
	end
	return target + (current - target) * math.exp(-dt / tau)
end

local function sign(x: number): number
	return if x < 0 then -1 else 1
end

-- Roll in degrees; positive leans the view into a right turn. `strafe` is the sideways speed in camera space over
-- Config.strafeSpeed (positive = moving right).
function CameraFeel.rollTarget(yawRateDeg: number, strafe: number, state: string, verticalSpeed: number): number
	local c = Config
	local strafeTerm = math.clamp(strafe, -c.strafeCap, c.strafeCap) * c.rollStrafe
	local roll = -yawRateDeg * c.rollPerYawRate + strafeTerm
	if state == "Slide" then
		roll += c.rollSlide
	end
	if state == "Dive" then
		roll += c.rollDive * sign(strafeTerm)
	elseif state == "Roll" then
		roll += c.rollRoll * sign(strafeTerm)
		if verticalSpeed < -c.climbFallSpeed then
			roll += c.rollDrop * sign(strafeTerm)
		end
	elseif state == "Vault" or verticalSpeed < -c.climbFallSpeed then
		roll += c.rollDrop * sign(strafeTerm)
	end
	return math.clamp(roll, -c.rollMax, c.rollMax)
end

function CameraFeel.fovTarget(state: string, speed: number, aiming: boolean, scoped: boolean, scopeFov: number): number
	local c = Config
	if scoped then
		return scopeFov
	end
	if aiming then
		return c.baseFov * c.aimFovScale
	end
	if state == "Sprint" then
		return c.baseFov + (c.sprintFov - c.baseFov) * math.clamp((speed - 16) / 9, 0, 1)
	end
	return c.baseFov
end

function CameraFeel.zoomTarget(state: string, verticalSpeed: number, firing: boolean, aiming: boolean): number
	local c = Config
	if state == "Dive" then
		return c.zoomDive
	end
	if state == "Vault" or verticalSpeed < -c.climbFallSpeed then
		return c.zoomClimb
	end
	if firing or aiming then
		return c.zoomFiring
	end
	if state == "Sprint" or state == "Roll" then
		return c.zoomSprint
	end
	return c.zoomNormal
end

-- Pitch kick in degrees for one shot.
function CameraFeel.kick(recoilDeg: number): number
	return math.min(Config.kickMax, recoilDeg * Config.kickPerRecoilDeg)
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
