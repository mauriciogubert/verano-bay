--!strict
-- Pure aim maths for the client: a damped spring for the barrel direction, hand sway,
-- recoil, the crosshair ring and shot cone, and body facing. Numbers only (no Roblox
-- datatypes), so Lune can test it.
-- Directions are (yaw, pitch) in radians with the Roblox convention: the look vector of
-- CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) is
-- (-sin(yaw) cos(pitch), sin(pitch), -cos(yaw) cos(pitch)).

local Config = require("../Config/Weapons")

export type Spring = { yaw: number, pitch: number, vYaw: number, vPitch: number }
export type Recoil = { yaw: number, pitch: number } -- degrees

local MAX_STEP = 1 / 120 -- spring sub-step, seconds
local MAX_DT = 0.1 -- a long frame is treated as this long
local MAX_PITCH = 1.5 -- radians, keeps the barrel off the poles
local CROSS_FULL_SPEED = 16 -- studs/s: the hip ring reaches its move size at walk speed
local SIDESTEP_EXTRA = 20 -- reference pixels added to the ring during a sidestep
local STILL_SPEED = 1 -- studs/s: below this a hideStill ring is hidden
local BACKPEDAL_DEG = 110 -- travel further than this from the camera forward faces the camera instead

local Aim = {}

-- Shortest signed angle from `from` to `to`, in (-pi, pi].
function Aim.angleDiff(from: number, to: number): number
	local d = (to - from) % (2 * math.pi)
	if d > math.pi then
		d -= 2 * math.pi
	end
	return d
end

function Aim.dirToAngles(x: number, y: number, z: number): (number, number)
	local len = math.sqrt(x * x + y * y + z * z)
	if len < 1e-9 then
		return 0, 0
	end
	return math.atan2(-x, -z), math.asin(math.clamp(y / len, -1, 1))
end

function Aim.anglesToDir(yaw: number, pitch: number): (number, number, number)
	local c = math.cos(pitch)
	return -math.sin(yaw) * c, math.sin(pitch), -math.cos(yaw) * c
end

function Aim.newSpring(yaw: number, pitch: number): Spring
	return { yaw = yaw, pitch = pitch, vYaw = 0, vPitch = 0 }
end

-- Moves the spring toward the target angles (damped spring, natural frequency
-- `stiffness` rad/s, damping ratio `damping`). Mutates and returns the spring.
function Aim.step(spring: Spring, targetYaw: number, targetPitch: number, dt: number): Spring
	local omega = Config.aim.stiffness
	local zeta = Config.aim.damping
	local remaining = math.clamp(dt, 0, MAX_DT)
	while remaining > 1e-9 do
		local h = math.min(remaining, MAX_STEP)
		remaining -= h
		local errYaw = Aim.angleDiff(spring.yaw, targetYaw)
		local errPitch = targetPitch - spring.pitch
		spring.vYaw += (omega * omega * errYaw - 2 * zeta * omega * spring.vYaw) * h
		spring.vPitch += (omega * omega * errPitch - 2 * zeta * omega * spring.vPitch) * h
		spring.yaw += spring.vYaw * h
		spring.pitch += spring.vPitch * h
	end
	spring.yaw = Aim.angleDiff(0, spring.yaw)
	return spring
end

-- Sway amplitude in degrees from the movement state and the horizontal speed.
function Aim.swayAmplitude(moveState: string, speed: number): number
	local a = Config.aim
	if speed < a.swayMinSpeed then
		return 0
	end
	if moveState == "Sprint" then
		return a.swaySprint
	elseif moveState == "Prone" then
		return a.swayProne
	end
	return a.swayWalk
end

-- Hand sway at time t (seconds): (yaw, pitch) in degrees, each within +-amplitude.
function Aim.sway(t: number, amplitude: number): (number, number)
	return amplitude * math.sin(t * 1.9), amplitude * math.sin(t * 3.1 + 1.3)
end

function Aim.newRecoil(): Recoil
	return { yaw = 0, pitch = 0 }
end

-- Adds one shot's kick: pitch up by recoilDeg, yaw random within +-recoilYawFraction of it.
-- `rand` returns a number in [0, 1). Mutates and returns the recoil (degrees).
function Aim.kick(recoil: Recoil, recoilDeg: number, rand: () -> number): Recoil
	recoil.pitch += recoilDeg
	recoil.yaw += recoilDeg * Config.aim.recoilYawFraction * (rand() * 2 - 1)
	return recoil
end

-- Exponential decay toward zero. Mutates and returns the recoil.
function Aim.decay(recoil: Recoil, dt: number): Recoil
	local k = math.exp(-Config.aim.recoilDecay * math.max(dt, 0))
	recoil.yaw *= k
	recoil.pitch *= k
	return recoil
end

-- The barrel angles in radians: the spring plus sway and recoil (both degrees).
function Aim.compose(spring: Spring, swayYaw: number, swayPitch: number, recoil: Recoil): (number, number)
	local yaw = spring.yaw + math.rad(swayYaw + recoil.yaw)
	local pitch = spring.pitch + math.rad(swayPitch + recoil.pitch)
	return yaw, math.clamp(pitch, -MAX_PITCH, MAX_PITCH)
end

-- Crosshair ring and shot cone. Sizes are ring diameters in reference pixels (Config.Crosshair); the ring is
-- always at the screen centre and a bullet leaves anywhere inside it.

-- Moves the aim-in blend t (0 hip, 1 aimed) toward `on` linearly, all the way in `seconds`.
function Aim.aimEase(t: number, on: boolean, dt: number, seconds: number): number
	local stepBy = if seconds > 0 then math.max(dt, 0) / seconds else 1
	return if on then math.min(1, t + stepBy) else math.max(0, t - stepBy)
end

-- Ring diameter without bloom: rest at a standstill to move at walk speed (16) or faster at the hip, eased toward
-- aim by the aim-in blend t (smoothstep).
function Aim.crosshairBase(cross: Config.Crosshair, speed: number, aimT: number): number
	local hip = cross.rest + (cross.move - cross.rest) * math.clamp(speed / CROSS_FULL_SPEED, 0, 1)
	local t = math.clamp(aimT, 0, 1)
	t = t * t * (3 - 2 * t)
	return hip + (cross.aim - hip) * t
end

-- The bloom `since` seconds after the last shot, from `peak` (the bloom right after it): falls linearly to zero
-- over `recover` seconds.
function Aim.bloomAt(peak: number, since: number, recover: number): number
	if recover <= 0 then
		return 0
	end
	return peak * math.clamp(1 - since / recover, 0, 1)
end

-- The bloom right after one more shot: the bloom now plus perShot, capped so the ring stays within max.
function Aim.bloomKick(cross: Config.Crosshair, bloomNow: number, base: number): number
	return math.min(math.max(bloomNow, 0) + cross.perShot, math.max(0, cross.max - base))
end

-- Ring diameter in reference pixels: the base, plus the bloom (capped at max minus the base), plus a flat extra
-- during a sidestep.
function Aim.crosshairSize(
	cross: Config.Crosshair,
	speed: number,
	aimT: number,
	bloom: number,
	sidestep: boolean
): number
	local base = Aim.crosshairBase(cross, speed, aimT)
	local extra = math.clamp(bloom, 0, math.max(0, cross.max - base))
	return base + extra + (if sidestep then SIDESTEP_EXTRA else 0)
end

-- False while the ring is hidden: a hideStill weapon (sniper) standing still with no bloom. The cone stays.
function Aim.crosshairShown(cross: Config.Crosshair, speed: number, bloom: number): boolean
	return not (cross.hideStill == true and speed < STILL_SPEED and bloom <= 0)
end

-- Reference pixels to screen pixels for a viewport this wide.
function Aim.refScale(viewportWidth: number): number
	return viewportWidth / Config.aim.crosshairRefWidth
end

-- The cone half-angle in degrees of a ring `diameterPx` screen pixels wide. Pixels per degree is the viewport
-- height over the vertical field of view.
function Aim.coneDegrees(diameterPx: number, viewportHeight: number, fieldOfView: number): number
	if viewportHeight <= 0 or fieldOfView <= 0 then
		return 0
	end
	return (math.max(diameterPx, 0) / 2) / (viewportHeight / fieldOfView)
end

-- A random point inside a disc of this radius, uniform by area. `rand` returns a number in [0, 1).
function Aim.randomInDisc(radius: number, rand: () -> number): (number, number)
	local r = radius * math.sqrt(rand())
	local a = 2 * math.pi * rand()
	return r * math.cos(a), r * math.sin(a)
end

-- Turns a direction by yawDeg (positive left) and pitchDeg (positive up), both as true angles off the
-- direction. Returns a unit direction.
function Aim.offsetDir(x: number, y: number, z: number, yawDeg: number, pitchDeg: number): (number, number, number)
	local yaw, pitch = Aim.dirToAngles(x, y, z)
	local c = math.max(math.cos(pitch), 0.2) -- a yaw step shrinks by cos(pitch) on the sphere
	return Aim.anglesToDir(yaw + math.rad(yawDeg) / c, math.clamp(pitch + math.rad(pitchDeg), -MAX_PITCH, MAX_PITCH))
end

-- The yaw the body turns to (Roblox yaw, radians). faceCamera (aiming, firing, a grenade in hand, a sidestep)
-- or standing still (travelYaw nil): the camera yaw. Moving: the travel yaw, unless travel is more than
-- BACKPEDAL_DEG from the camera's forward (back-pedalling), which faces the camera.
function Aim.facingYaw(camYaw: number, travelYaw: number?, faceCamera: boolean): number
	if faceCamera or travelYaw == nil then
		return camYaw
	end
	if math.abs(Aim.angleDiff(camYaw, travelYaw)) > math.rad(BACKPEDAL_DEG) then
		return camYaw
	end
	return travelYaw
end

return Aim
