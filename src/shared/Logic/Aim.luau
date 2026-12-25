--!strict
-- Pure aim maths for the client: a damped spring for the barrel direction, hand sway,
-- recoil and body facing. Numbers only (no Roblox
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
function Aim.step(spring: Spring, targetYaw: number, targetPitch: number, dt: number, stiffness: number): Spring
	local omega = stiffness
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
		return a.swayIdle -- nobody holds a gun perfectly still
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

-- What walking does to the barrel: how far a step throws it (degrees) and how far the stride turns in `dt` (radians).
function Aim.stride(moveState: string, speed: number, dt: number): (number, number)
	local a = Config.aim
	if speed < a.swayMinSpeed then
		return 0, 0
	end
	local full = if moveState == "Sprint" then a.stepSprint elseif moveState == "Prone" then a.stepProne else a.stepWalk
	return full * math.min(1, speed / a.stepFull), 2 * math.pi * speed / a.stepLength * dt
end

-- The barrel's (yaw, pitch) in degrees at a point of the stride: side to side once, down with both steps.
function Aim.bob(phase: number, amplitude: number): (number, number)
	return amplitude * math.sin(phase), amplitude * 0.7 * math.sin(2 * phase + 0.6)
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

-- How far shots stray (degrees) after one more shot, and after `dt` seconds with the last shot `idle` seconds ago.
function Aim.bloomKick(bloom: number, recoilDeg: number, aiming: boolean): number
	local a = Config.aim
	return math.min(a.bloomMax, bloom + recoilDeg * a.bloomPerRecoil * (if aiming then a.bloomAiming else 1))
end

function Aim.bloomClose(bloom: number, dt: number, idle: number): number
	return if idle < Config.aim.bloomHold then bloom else bloom * math.exp(-Config.aim.bloomClose * math.max(dt, 0))
end

-- The barrel angles in radians: the spring plus sway and recoil (both degrees).
function Aim.compose(spring: Spring, swayYaw: number, swayPitch: number, recoil: Recoil): (number, number)
	local yaw = spring.yaw + math.rad(swayYaw + recoil.yaw)
	local pitch = spring.pitch + math.rad(swayPitch + recoil.pitch)
	return yaw, math.clamp(pitch, -MAX_PITCH, MAX_PITCH)
end

-- Reference pixels to screen pixels for a viewport this wide.
function Aim.refScale(viewportWidth: number): number
	return viewportWidth / Config.aim.crosshairRefWidth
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
