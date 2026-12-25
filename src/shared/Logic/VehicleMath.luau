--!strict
-- Pure car math (GAME_PROMPT 7.1). No engine calls: numbers in, numbers out.
-- Units: studs, seconds, Roblox mass units. Forces are mass * studs/s^2.

local VehicleMath = {}

export type TorquePoint = { rpm: number, torque: number }

export type DriveState = {
	gear: number, -- 1..#gearRatios; ignored while reverse
	reverse: boolean,
	brakeHold: number, -- seconds the brake has been held at a standstill
}

VehicleMath.GRIP_PEAK_DEG = 8
VehicleMath.GRIP_FALL_DEG = 20
VehicleMath.GRIP_TAIL = 0.7
VehicleMath.SHIFT_UP_RPM = 6200
VehicleMath.SHIFT_DOWN_RPM = 2800
VehicleMath.REVERSE_HOLD_SECONDS = 0.3
VehicleMath.STANDSTILL_SPEED = 1 -- studs/s
VehicleMath.MPH_PER_STUD_PER_SECOND = 0.626

-- Spring-damper force along the hit normal: F = k*x + c*dx/dt.
-- compression: studs the spring is shorter than rest (0 when the ray misses).
-- compressionSpeed: dx/dt, positive while compressing.
-- Never negative: a suspension can push the car up but not pull it down.
function VehicleMath.suspensionForce(
	compression: number,
	compressionSpeed: number,
	stiffness: number,
	damping: number
): number
	if compression <= 0 then
		return 0
	end
	return math.max(0, stiffness * compression + damping * compressionSpeed)
end

-- A wheel is round: ground that is `along` studs from the point under the axle only meets the tire once it is this much
-- higher than the ground right under it.
function VehicleMath.tireRise(along: number, wheelRadius: number): number
	local a = math.min(math.abs(along), wheelRadius)
	return wheelRadius - math.sqrt(wheelRadius * wheelRadius - a * a)
end

-- How high a kerb or a bump a car can climb: about as high as its wheels are.
VehicleMath.CLIMB = 1.45 -- wheel radii
function VehicleMath.climb(wheelRadius: number): number
	return wheelRadius * VehicleMath.CLIMB
end

-- How far past the bumper the front springs feel for the next bump, in studs: far enough to be up when it comes.
function VehicleMath.feeler(speed: number): number
	return math.clamp(math.abs(speed) * 0.1, 0.8, 10)
end

-- Grip factor (0..1) for a slip angle in degrees: rises to 1 at 8 deg, falls linearly
-- to 0.7 at 20 deg, then stays at 0.7.
function VehicleMath.gripCurve(slipDeg: number): number
	local a = math.abs(slipDeg)
	local peak = VehicleMath.GRIP_PEAK_DEG
	local fall = VehicleMath.GRIP_FALL_DEG
	if a <= peak then
		return math.sin(a / peak * math.pi / 2)
	elseif a <= fall then
		return 1 - (1 - VehicleMath.GRIP_TAIL) * (a - peak) / (fall - peak)
	end
	return VehicleMath.GRIP_TAIL
end

-- Slip angle in degrees between the contact patch velocity and the wheel's heading.
-- Below 1 stud/s of forward speed it is measured against 1 stud/s so a parked car
-- doesn't read 90 degrees of slip from a tiny sideways drift.
function VehicleMath.slipAngle(forwardSpeed: number, sidewaysSpeed: number): number
	return math.deg(math.atan2(math.abs(sidewaysSpeed), math.max(math.abs(forwardSpeed), 1)))
end

-- Sideways tire force for one wheel. It opposes the sideways slip, follows the grip curve,
-- and never exceeds the force that would stop the sideways motion this step
-- (massShare * |sidewaysSpeed| / dt), so it can't overshoot and wobble.
function VehicleMath.lateralForce(
	forwardSpeed: number,
	sidewaysSpeed: number,
	load: number,
	grip: number,
	massShare: number,
	dt: number
): number
	if load <= 0 or sidewaysSpeed == 0 then
		return 0
	end
	local slip = VehicleMath.slipAngle(forwardSpeed, sidewaysSpeed)
	local magnitude = VehicleMath.gripCurve(slip) * load * grip
	local stopping = massShare * math.abs(sidewaysSpeed) / dt
	return -math.sign(sidewaysSpeed) * math.min(magnitude, stopping)
end

-- Friction circle: scales (forward, sideways) down so its length is at most maxForce.
function VehicleMath.frictionCircle(forward: number, sideways: number, maxForce: number): (number, number)
	local length = math.sqrt(forward * forward + sideways * sideways)
	if length <= maxForce or length == 0 then
		return forward, sideways
	end
	local scale = math.max(maxForce, 0) / length
	return forward * scale, sideways * scale
end

-- Engine torque at an rpm, interpolated linearly between curve points and held flat
-- outside them.
function VehicleMath.torqueAt(curve: { TorquePoint }, rpm: number): number
	local first = curve[1]
	if rpm <= first.rpm then
		return first.torque
	end
	for i = 2, #curve do
		local a, b = curve[i - 1], curve[i]
		if rpm <= b.rpm then
			return a.torque + (b.torque - a.torque) * (rpm - a.rpm) / (b.rpm - a.rpm)
		end
	end
	return curve[#curve].torque
end

-- Engine rpm from road speed through a gear (no clutch slip), never below idle.
function VehicleMath.engineRpm(
	speed: number,
	wheelRadius: number,
	gearRatio: number,
	finalDrive: number,
	idleRpm: number
): number
	local wheelRpm = math.abs(speed) / wheelRadius * 60 / (2 * math.pi)
	return math.max(idleRpm, wheelRpm * gearRatio * finalDrive)
end

-- Automatic gearbox: one gear up above 6,200 rpm, one down below 2,800 rpm.
function VehicleMath.autoShift(gear: number, rpm: number, gearCount: number): number
	if rpm > VehicleMath.SHIFT_UP_RPM and gear < gearCount then
		return gear + 1
	elseif rpm < VehicleMath.SHIFT_DOWN_RPM and gear > 1 then
		return gear - 1
	end
	return gear
end

-- Force at the driven wheels (all of them together) for a throttle 0..1.
-- No torque at or above the redline.
function VehicleMath.driveForce(
	throttle: number,
	rpm: number,
	redline: number,
	curve: { TorquePoint },
	gearRatio: number,
	finalDrive: number,
	wheelRadius: number
): number
	if throttle <= 0 or rpm >= redline then
		return 0
	end
	return throttle * VehicleMath.torqueAt(curve, rpm) * gearRatio * finalDrive / wheelRadius
end

function VehicleMath.newDriveState(): DriveState
	return { gear = 1, reverse = false, brakeHold = 0 }
end

-- Turns the pedal axis (W = +1, S = -1, analog in between) into engine demand and brake.
-- Returns drive (-1..1, negative = reverse) and brake (0..1).
-- Forward: S brakes; held for 0.3 s at a standstill it engages reverse.
-- Reverse: S drives backwards; W brakes, and at a standstill W leaves reverse.
-- Mutates state.
function VehicleMath.pedals(state: DriveState, axis: number, forwardSpeed: number, dt: number): (number, number)
	local still = math.abs(forwardSpeed) < VehicleMath.STANDSTILL_SPEED
	if not state.reverse then
		if axis > 0 then
			state.brakeHold = 0
			return axis, 0
		elseif axis < 0 then
			if still then
				state.brakeHold += dt
				if state.brakeHold >= VehicleMath.REVERSE_HOLD_SECONDS then
					state.reverse = true
					state.brakeHold = 0
					return axis, 0
				end
			else
				state.brakeHold = 0
			end
			return 0, -axis
		end
		state.brakeHold = 0
		return 0, 0
	end
	if axis < 0 then
		return axis, 0
	elseif axis > 0 then
		if forwardSpeed < -VehicleMath.STANDSTILL_SPEED then
			return 0, axis
		end
		state.reverse = false
		state.gear = 1
		return axis, 0
	end
	return 0, 0
end

-- Steering angle in degrees. Full lock is maxSteer at a standstill and shrinks to 35%
-- of it at topSpeed, so keyboard steering stays drivable at speed.
function VehicleMath.steerAngle(input: number, speed: number, maxSteer: number, topSpeed: number): number
	local t = math.clamp(math.abs(speed) / topSpeed, 0, 1)
	return math.clamp(input, -1, 1) * maxSteer * (1 - 0.65 * t)
end

-- The same, but never more than the tires can use: past the angle that takes all the grip a car only ploughs on or
-- spins. sideways: what the tires can do, studs/s^2. The spare degrees let the front tires reach their peak.
VehicleMath.STEER_SPARE_DEG = 5
function VehicleMath.usefulSteer(angle: number, speed: number, wheelbase: number, sideways: number): number
	local v = math.abs(speed)
	if v < 12 then
		return angle
	end
	local most = math.deg(math.atan(sideways * wheelbase / (v * v))) + VehicleMath.STEER_SPARE_DEG
	return math.clamp(angle, -most, most)
end

-- How fast the car should turn (radians/s, positive = to the left) for this steering angle, within its grip.
function VehicleMath.yawFor(angle: number, forwardSpeed: number, wheelbase: number, sideways: number): number
	local yaw = -forwardSpeed * math.tan(math.rad(angle)) / wheelbase
	local most = sideways / math.max(math.abs(forwardSpeed), 6)
	return math.clamp(yaw, -most, most)
end

-- Extra turning (radians/s, positive = to the left) that brings the nose back to where the car is going. slide: the
-- angle from the nose to the way it moves (radians, positive = moving to the right of the nose). Nothing below
-- `free`: that much slide belongs to the driver.
VehicleMath.ALIGN = 6
function VehicleMath.alignYaw(slide: number, free: number): number
	local over = math.clamp(math.abs(slide) - free, 0, 0.9)
	return -math.sign(slide) * over * VehicleMath.ALIGN
end

-- Aerodynamics as accelerations (studs/s^2) for a speed in studs/s.
function VehicleMath.downforceAccel(speed: number, coefficient: number): number
	return coefficient * speed * speed
end

function VehicleMath.dragAccel(speed: number, coefficient: number): number
	return coefficient * speed * speed
end

function VehicleMath.toMph(studsPerSecond: number): number
	return studsPerSecond * VehicleMath.MPH_PER_STUD_PER_SECOND
end

-- Collision damage (7.1): max(0, relativeSpeed - 25) * clamp(otherMass / ownMass, 0.5, 2) * 1.2.
-- otherMass = math.huge for the world (anchored parts), which clamps to 2.
function VehicleMath.collisionDamage(relativeSpeed: number, ownMass: number, otherMass: number): number
	local ratio = math.clamp(otherMass / ownMass, 0.5, 2)
	return math.max(0, relativeSpeed - 25) * ratio * 1.2
end

return VehicleMath
