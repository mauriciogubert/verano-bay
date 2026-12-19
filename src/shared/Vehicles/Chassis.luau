--!strict
-- Applies VehicleMath to one car each physics step (GAME_PROMPT 7.1).
-- Classic networking: the driver's client steps its own car (VehicleController);
-- the server steps every car nobody is driving (VehicleService), with AI or zero input.

local Workspace = game:GetService("Workspace")

local Vehicles = require("../Config/Vehicles")
local VehicleMath = require("../Logic/VehicleMath")
local Graybox = require("./Graybox")

local STEER_RATE = 3.5 -- steering units per second toward the input
local STEER_RETURN_RATE = 6 -- per second back to center
local ROLLING = 0.012 -- rolling resistance, fraction of wheel load
local IDLE_HOLD_SPEED = 1.5 -- below this with no pedal input, the brakes hold the car
local FRONT_BRAKE_SHARE = 0.3 -- per front wheel (60/40 split)
local REAR_BRAKE_SHARE = 0.2
local HANDBRAKE_SHARE = 0.3 -- per rear wheel

export type Input = { throttle: number, steer: number, handbrake: boolean }

export type Wheel = {
	name: string,
	offset: Vector3,
	front: boolean,
	driven: boolean,
	grounded: boolean,
	compression: number,
	slip: number, -- degrees
}

export type Chassis = {
	model: Model,
	root: BasePart,
	spec: Vehicles.VehicleSpec,
	wheels: { Wheel },
	driveState: VehicleMath.DriveState,
	steer: number, -- smoothed -1..1
	steerAngle: number, -- degrees, front wheels
	rpm: number,
	throttle: number, -- 0..1 engine demand this step
	braking: boolean,
	forwardSpeed: number,
	maxSlip: number,
	groundedCount: number,
	params: RaycastParams,
}

local Chassis = {}

function Chassis.new(model: Model, spec: Vehicles.VehicleSpec): Chassis
	local root = model.PrimaryPart :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true

	local wheels: { Wheel } = {}
	for i, offset in Graybox.mountOffsets(spec) do
		local front = i <= 2
		table.insert(wheels, {
			name = Graybox.MOUNT_NAMES[i],
			offset = offset,
			front = front,
			driven = (spec.drive == "FWD") == front,
			grounded = false,
			compression = 0,
			slip = 0,
		})
	end

	return {
		model = model,
		root = root,
		spec = spec,
		wheels = wheels,
		driveState = VehicleMath.newDriveState(),
		steer = 0,
		steerAngle = 0,
		rpm = spec.idleRpm,
		throttle = 0,
		braking = false,
		forwardSpeed = 0,
		maxSlip = 0,
		groundedCount = 0,
		params = params,
	}
end

-- Also exclude a driver's character from the wheel rays.
function Chassis.setIgnore(self: Chassis, extra: { Instance })
	local list: { Instance } = { self.model }
	for _, inst in extra do
		table.insert(list, inst)
	end
	self.params.FilterDescendantsInstances = list
end

local function approach(value: number, target: number, rate: number): number
	if value < target then
		return math.min(value + rate, target)
	end
	return math.max(value - rate, target)
end

function Chassis.step(self: Chassis, input: Input, dt: number)
	local spec = self.spec
	local root = self.root
	if dt <= 0 or root.Anchored then
		return
	end
	local cf = root.CFrame
	local up = cf.UpVector
	local mass = root.AssemblyMass
	local massShare = mass / 4
	local velocity = root.AssemblyLinearVelocity
	local forwardSpeed = velocity:Dot(cf.LookVector)
	self.forwardSpeed = forwardSpeed

	-- Pedals, reverse and the engine.
	local state = self.driveState
	local drive, brake = VehicleMath.pedals(state, math.clamp(input.throttle, -1, 1), forwardSpeed, dt)
	local health = self.model:GetAttribute("Health")
	if type(health) == "number" and health <= 0 then
		drive = 0 -- dead engine: no throttle, brakes still work
	end
	local ratio = spec.gearRatios[if state.reverse then 1 else state.gear]
	local rpm = VehicleMath.engineRpm(forwardSpeed, spec.wheelRadius, ratio, spec.finalDrive, spec.idleRpm)
	if not state.reverse then
		state.gear = VehicleMath.autoShift(state.gear, rpm, #spec.gearRatios)
		ratio = spec.gearRatios[state.gear]
		rpm = VehicleMath.engineRpm(forwardSpeed, spec.wheelRadius, ratio, spec.finalDrive, spec.idleRpm)
	end
	local engineForce = VehicleMath.driveForce(
		math.abs(drive),
		rpm,
		spec.redline,
		spec.torqueCurve,
		ratio,
		spec.finalDrive,
		spec.wheelRadius
	)
	-- Shot or spiked tires (the TireGrip attribute, 0..1) cut grip and top speed.
	local tireAttr = self.model:GetAttribute("TireGrip")
	local tire = if type(tireAttr) == "number" then math.clamp(tireAttr, 0.1, 1) else 1
	local topSpeed = spec.topSpeed * (0.35 + 0.65 * tire)
	local atTopSpeed = drive > 0 and forwardSpeed >= topSpeed
	if atTopSpeed or (drive < 0 and -forwardSpeed >= spec.reverseSpeed) then
		engineForce = 0
	end
	engineForce *= math.sign(drive)
	self.rpm = rpm
	self.throttle = math.abs(drive)
	self.braking = brake > 0
	if drive == 0 and brake == 0 and math.abs(forwardSpeed) < IDLE_HOLD_SPEED then
		brake = 1
	end

	-- Steering, smoothed so keyboard input ramps in.
	local steerTarget = math.clamp(input.steer, -1, 1)
	local rate = if math.abs(steerTarget) < math.abs(self.steer) then STEER_RETURN_RATE else STEER_RATE
	self.steer = approach(self.steer, steerTarget, rate * dt)
	self.steerAngle = VehicleMath.steerAngle(self.steer, forwardSpeed, spec.maxSteer, spec.topSpeed)
	local steerCf = CFrame.Angles(0, -math.rad(self.steerAngle), 0)

	local s = spec.suspension
	local rayLength = s.restLength + spec.wheelRadius
	local drivenCount = 2
	local grounded = 0
	local maxSlip = 0

	for _, wheel in self.wheels do
		local origin = cf:PointToWorldSpace(wheel.offset)
		local hit = Workspace:Raycast(origin, up * -rayLength, self.params)
		if hit == nil then
			wheel.grounded = false
			wheel.compression = 0
			wheel.slip = 0
			continue
		end
		grounded += 1
		wheel.grounded = true

		-- Suspension: spring-damper along the hit normal, applied at the mount.
		local compression = rayLength - hit.Distance
		local pointVelocity = root:GetVelocityAtPosition(origin)
		local compressionSpeed = -pointVelocity:Dot(up)
		local load = VehicleMath.suspensionForce(compression, compressionSpeed, s.stiffness, s.damping)
		wheel.compression = compression
		local normal = hit.Normal
		root:ApplyImpulseAtPosition(normal * (load * dt), origin)

		-- Tire frame on the contact plane.
		local heading = if wheel.front then (cf * steerCf).LookVector else cf.LookVector
		local planar = heading - normal * heading:Dot(normal)
		if planar.Magnitude < 1e-3 then
			continue
		end
		local forward = planar.Unit
		local right = forward:Cross(normal)
		local contactVelocity = root:GetVelocityAtPosition(hit.Position)
		local vf = contactVelocity:Dot(forward)
		local vr = contactVelocity:Dot(right)

		local grip = (if wheel.front then spec.grip.front else spec.grip.rear) * tire
		if not wheel.front and input.handbrake then
			grip *= spec.grip.handbrakeRear
		end

		local fy = VehicleMath.lateralForce(vf, vr, load, grip, massShare, dt)
		wheel.slip = VehicleMath.slipAngle(vf, vr)
		if math.abs(vf) + math.abs(vr) > 4 then
			maxSlip = math.max(maxSlip, wheel.slip)
		end

		local fx = if wheel.driven then engineForce / drivenCount else 0
		local brakeForce = brake
			* mass
			* spec.brakeDecel
			* (if wheel.front then FRONT_BRAKE_SHARE else REAR_BRAKE_SHARE)
		if not wheel.front and input.handbrake then
			brakeForce = math.max(brakeForce, mass * spec.brakeDecel * HANDBRAKE_SHARE)
			fx = 0
		end
		local resist = brakeForce + ROLLING * load
		local stopping = massShare * math.abs(vf) / dt
		fx -= math.sign(vf) * math.min(resist, stopping)

		fx, fy = VehicleMath.frictionCircle(fx, fy, load * grip)
		root:ApplyImpulseAtPosition((forward * fx + right * fy) * dt, origin)
	end

	self.groundedCount = grounded
	self.maxSlip = maxSlip

	-- Aerodynamics.
	local speed = velocity.Magnitude
	if speed > 0.1 then
		root:ApplyImpulse(velocity.Unit * -(mass * VehicleMath.dragAccel(speed, spec.aero.drag) * dt))
	end
	if grounded > 0 then
		root:ApplyImpulse(up * -(mass * VehicleMath.downforceAccel(forwardSpeed, spec.aero.downforce) * dt))
	end
end

return Chassis
