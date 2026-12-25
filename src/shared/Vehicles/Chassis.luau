--!strict
-- Applies VehicleMath to one car each physics step (GAME_PROMPT 7.1).
-- Classic networking: the driver's client steps its own car (VehicleController);
-- the server steps every car nobody is driving (VehicleService), with AI or zero input.

local Workspace = game:GetService("Workspace")

local Vehicles = require("../Config/Vehicles")
local Flight = require("../Logic/Flight")
local VehicleMath = require("../Logic/VehicleMath")
local Aircraft = require("./Aircraft")
local Graybox = require("./Graybox")

local STEER_RATE = 3.5 -- steering units per second toward the input
local STEER_RETURN_RATE = 6 -- per second back to center
local ROLLING = 0.012 -- rolling resistance, fraction of wheel load
local IDLE_HOLD_SPEED = 1.5 -- below this with no pedal input, the brakes hold the car
local FRONT_BRAKE_SHARE = 0.3 -- per front wheel (60/40 split)
local REAR_BRAKE_SHARE = 0.2
local HANDBRAKE_SHARE = 0.3 -- per rear wheel
-- Easy handling: tires that hold on, brakes to match, and a helping hand that keeps the nose where it is steered.
local GRIP = 1.95 -- times the spec's
local BRAKES = 1.45
local GRAVITY = 196.2
local STEADY = 7 -- per second: how fast a slide is caught
local STEADY_HANDBRAKE = 1.2 -- the handbrake lets the tail out, but not all the way round
local SLIDE, SLIDE_BIKE, SLIDE_HANDBRAKE = 0.16, 0.35, 0.5 -- radians the tail may hang out before the nose is pulled back
local REBOUND = 1.7 -- the dampers work harder letting the car back up, so it settles instead of bouncing
local ROLL_FROM = { 0.45, 0.8 } -- where a tire feels ahead of its axle, in wheel radii
local AIR_LEVEL = 3.5 -- in the air the car stays the right way up

-- fly: what the pilot of an aircraft does; nil with nobody at the stick.
export type Input = { throttle: number, steer: number, handbrake: boolean, fly: Flight.Input? }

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
	power: number, -- aircraft: rotor speed or throttle, 0..1
	params: RaycastParams,
}

local Chassis = {}

function Chassis.new(model: Model, spec: Vehicles.VehicleSpec): Chassis
	local root = model.PrimaryPart :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true
	params.RespectCanCollide = true -- a wheel stands on what is solid, not on what is only drawn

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
		power = 0,
		params = params,
	}
end

-- The most that tires, brakes and air can change this car's speed, in studs/s per second.
function Chassis.hold(spec: Vehicles.VehicleSpec, speed: number): number
	local weight = GRAVITY + VehicleMath.downforceAccel(speed, spec.aero.downforce)
	return math.max(spec.grip.front, spec.grip.rear) * GRIP * weight + VehicleMath.dragAccel(speed, spec.aero.drag)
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

-- The ground under one wheel: straight below the axle, and where the round front of the tire would meet it first.
-- Returns what is below the axle (or what the tire leans on) and how far down the axle can come.
function Chassis.ground(
	origin: Vector3,
	up: Vector3,
	along: Vector3, -- the way it rolls
	wheelRadius: number,
	reach: number,
	params: RaycastParams
): (RaycastResult?, number)
	local down = up * -reach
	local hit = Workspace:Raycast(origin, down, params)
	local best = if hit then hit.Distance else reach
	for _, share in ROLL_FROM do
		local ahead = share * wheelRadius
		local touch = Workspace:Raycast(origin + along * ahead, down, params)
		if touch then
			local far = touch.Distance + VehicleMath.tireRise(ahead, wheelRadius)
			if far < best then
				best = far
				hit = hit or touch
			end
		end
	end
	return hit, best
end

-- A bike balances the way its rider would: roll is steered back to upright, and in the air the nose levels out.
local function balance(root: BasePart, cf: CFrame, airborne: boolean, dt: number)
	local spin = root.AssemblyAngularVelocity
	local look, right = cf.LookVector, cf.RightVector
	local roll = math.atan2(right.Y, cf.UpVector.Y)
	local pull = math.min(1, dt * 14)
	spin += look * ((math.clamp(roll * 9, -8, 8) - spin:Dot(look)) * pull)
	if airborne then
		spin += right * ((math.clamp(-look.Y * 4, -3, 3) - spin:Dot(right)) * pull)
		spin -= cf.UpVector * (spin:Dot(cf.UpVector) * pull)
	end
	root.AssemblyAngularVelocity = spin
end

function Chassis.step(self: Chassis, input: Input, dt: number)
	local spec = self.spec
	local root = self.root
	if dt <= 0 or root.Anchored then
		return
	end
	if spec.air then
		Aircraft.step(self, spec.air, input.fly, dt)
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
	local sideways = (spec.grip.front + spec.grip.rear) / 2 * GRIP * tire * GRAVITY
	self.steerAngle = VehicleMath.usefulSteer(self.steerAngle, forwardSpeed, spec.wheelbase, sideways)
	local steerCf = CFrame.Angles(0, -math.rad(self.steerAngle), 0)

	local s = spec.suspension
	-- On a long step (a server frame of 50 ms) a full-strength spring and damper push a corner past its rest point
	-- and throw the car over, so neither may do more than half of that corner's correction in one step.
	local stiffness = math.min(s.stiffness, 0.6 * massShare / (dt * dt))
	local damping = math.min(s.damping, 0.5 * massShare / dt)
	local rebound = math.min(s.damping * REBOUND, 0.6 * massShare / dt)
	local rayLength = s.restLength + spec.wheelRadius
	-- Which way it rolls, and how far past that bumper to feel for a bump. Standing still with no pedal it does not feel.
	local ahead = if math.abs(forwardSpeed) > 1 then math.sign(forwardSpeed) else math.sign(drive)
	local along = cf.LookVector * (if ahead == 0 then 1 else ahead)
	local feel = (spec.size.Z - spec.wheelbase) / 2 + VehicleMath.feeler(forwardSpeed)
	local climb = VehicleMath.climb(spec.wheelRadius)
	local drivenCount = 2
	local grounded = 0
	local maxSlip = 0

	for _, wheel in self.wheels do
		local origin = cf:PointToWorldSpace(wheel.offset)
		local hit, distance = Chassis.ground(origin, up, along, spec.wheelRadius, rayLength, self.params)
		if hit and not spec.tracks and ahead ~= 0 and wheel.front == (ahead > 0) then
			-- A kerb coming up: the springs lift the nose before the bumper gets there. Only for what stands still, and
			-- only for what the wheels can climb: anything higher is a wall.
			local over = math.max(0, hit.Distance - climb)
			local bump = Workspace:Raycast(origin + along * feel - up * over, up * -climb, self.params)
			if bump and bump.Normal:Dot(up) > 0.6 and (not bump.Instance:IsA("BasePart") or bump.Instance.Anchored) then
				distance = math.min(distance, over + bump.Distance)
			end
		end
		if hit == nil then
			wheel.grounded = false
			wheel.compression = 0
			wheel.slip = 0
			continue
		end
		grounded += 1
		wheel.grounded = true

		-- Suspension: spring-damper along the hit normal, applied at the mount.
		local compression = rayLength - distance
		local pointVelocity = root:GetVelocityAtPosition(origin)
		local compressionSpeed = -pointVelocity:Dot(up)
		local load = VehicleMath.suspensionForce(
			compression,
			compressionSpeed,
			stiffness,
			if compressionSpeed < 0 then rebound else damping
		)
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
		-- Tires grip whatever they stand on: on a moving train deck that is the deck, not the world.
		local contactVelocity = root:GetVelocityAtPosition(hit.Position)
		if hit.Instance:IsA("BasePart") and not hit.Instance:IsA("Terrain") and not hit.Instance.Anchored then
			contactVelocity -= hit.Instance:GetVelocityAtPosition(hit.Position)
		end
		local vf = contactVelocity:Dot(forward)
		local vr = contactVelocity:Dot(right)

		local grip = (if wheel.front then spec.grip.front else spec.grip.rear) * tire * GRIP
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
			* BRAKES
			* (if wheel.front then FRONT_BRAKE_SHARE else REAR_BRAKE_SHARE)
		if not wheel.front and input.handbrake then
			brakeForce = math.max(brakeForce, mass * spec.brakeDecel * HANDBRAKE_SHARE)
			fx = 0
		end
		local resist = brakeForce + ROLLING * load
		local stopping = massShare * math.abs(vf) / dt
		fx -= math.sign(vf) * math.min(resist, stopping)

		-- Cornering comes first: the engine only gets the grip that is left over, so full throttle never spins the car.
		if wheel.driven and engineForce ~= 0 and not input.handbrake then
			local left = math.sqrt(math.max((load * grip) ^ 2 - fy * fy, 0))
			fx = math.clamp(fx, -left, left)
		end
		fx, fy = VehicleMath.frictionCircle(fx, fy, load * grip)
		root:ApplyImpulseAtPosition((forward * fx + right * fy) * dt, origin)
	end

	self.groundedCount = grounded
	self.maxSlip = maxSlip

	if spec.bike and not (type(health) == "number" and health <= 0) then
		balance(root, cf, grounded == 0, dt)
	end

	if not (type(health) == "number" and health <= 0) then
		local spin = root.AssemblyAngularVelocity
		if grounded >= 3 and math.abs(forwardSpeed) > 6 then
			local turning = spin:Dot(up)
			local want = VehicleMath.yawFor(self.steerAngle, forwardSpeed, spec.wheelbase, sideways)
			-- A bike turns by itself: it only gets help once its tail is out.
			local catch = if input.handbrake then STEADY_HANDBRAKE elseif spec.bike then 0 else STEADY
			local free = if input.handbrake then SLIDE_HANDBRAKE elseif spec.bike then SLIDE_BIKE else SLIDE
			if forwardSpeed > 0 then
				local slide = math.atan2(velocity:Dot(cf.RightVector), forwardSpeed)
				local align = VehicleMath.alignYaw(slide, free)
				if align ~= 0 then
					want += align
					catch = math.max(catch, STEADY)
				end
			end
			root.AssemblyAngularVelocity = spin + up * ((want - turning) * math.min(1, dt * catch))
		elseif grounded == 0 and not spec.bike then
			local look, right = cf.LookVector, cf.RightVector
			local pull = math.min(1, dt * AIR_LEVEL)
			local roll = math.clamp(math.atan2(right.Y, up.Y) * 3, -3, 3)
			spin += look * ((roll - spin:Dot(look)) * pull)
			spin += right * ((math.clamp(-look.Y * 2, -2, 2) - spin:Dot(right)) * pull)
			root.AssemblyAngularVelocity = spin
		end
	end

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
