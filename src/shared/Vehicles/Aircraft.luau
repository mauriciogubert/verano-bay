--!strict
-- Puts Logic/Flight on the parts: the landing gear's springs, the pilot's input, and the push and turn that come out of
-- it. Chassis.step hands every aircraft over to this, on the pilot's machine or, with nobody aboard, on the server.

local Workspace = game:GetService("Workspace")

local Vehicles = require("../Config/Vehicles")
local Flight = require("../Logic/Flight")
local VehicleMath = require("../Logic/VehicleMath")

local LOOK_DOWN = 90 -- studs: how far below a helicopter feels the ground
local IDLE = 0.6 -- studs/s: standing, with nobody aboard

type Gear = { offset: Vector3, grounded: boolean, compression: number }
-- The parts of a Chassis this needs (Chassis requires this module, not the other way round).
export type Body = {
	model: Model,
	root: BasePart,
	spec: Vehicles.VehicleSpec,
	wheels: { any },
	steerAngle: number,
	rpm: number,
	throttle: number,
	braking: boolean,
	forwardSpeed: number,
	groundedCount: number,
	power: number,
	params: RaycastParams,
}

local Aircraft = {}

-- How many of the four stand on something, and how fast that moves (a train's deck).
local function springs(self: Body, dt: number): (number, Vector3)
	local root, s = self.root, self.spec.suspension
	local cf = root.CFrame
	local up = cf.UpVector
	local share = root.AssemblyMass / 4
	-- As in Chassis: never more than half of a corner's correction in one step.
	local stiffness = math.min(s.stiffness, 0.6 * share / (dt * dt))
	local damping = math.min(s.damping * 1.6, 0.5 * share / dt)
	local reach = s.restLength + self.spec.wheelRadius
	local grounded, deck = 0, Vector3.zero
	for _, each in self.wheels do
		local gear = each :: Gear
		local origin = cf:PointToWorldSpace(gear.offset)
		local hit = Workspace:Raycast(origin, up * -reach, self.params)
		gear.grounded = hit ~= nil
		gear.compression = if hit then reach - hit.Distance else 0
		if hit then
			grounded += 1
			if not hit.Instance:IsA("Terrain") and not hit.Instance.Anchored then
				deck = hit.Instance:GetVelocityAtPosition(hit.Position)
			end
			local closing = -root:GetVelocityAtPosition(origin):Dot(up)
			local force = VehicleMath.suspensionForce(gear.compression, closing, stiffness, damping)
			root:ApplyImpulseAtPosition(hit.Normal * (force * dt), origin)
		end
	end
	return grounded, deck
end

-- How far the lowest corner of a helicopter is from standing on something.
local function heightOf(self: Body): number
	local cf = self.root.CFrame
	local least = math.huge
	for _, each in self.wheels do
		local from = cf:PointToWorldSpace((each :: Gear).offset)
		local below = Workspace:Raycast(from, Vector3.new(0, -LOOK_DOWN, 0), self.params)
		if below then
			least = math.min(least, below.Distance)
		end
	end
	return math.max(0, least - self.spec.wheelRadius - self.spec.suspension.restLength)
end

function Aircraft.step(self: Body, air: Flight.Air, input: Flight.Input?, dt: number)
	local root, spec = self.root, self.spec
	local health = self.model:GetAttribute("Health")
	local alive = not (type(health) == "number" and health <= 0)
	local grounded, deck = springs(self, dt)
	local cf = root.CFrame
	self.groundedCount = grounded
	self.power = Flight.power(air, self.power, input, alive, dt)
	self.forwardSpeed = root.AssemblyLinearVelocity:Dot(cf.LookVector)
	self.rpm = spec.idleRpm
		+ (spec.redline - spec.idleRpm) * Flight.revs(air, self.power, self.forwardSpeed / spec.topSpeed)
	self.throttle = self.power
	self.braking = input ~= nil and input.throttle < 0
	self.steerAngle = if input then input.turn * 16 else 0

	local height = if grounded > 0 then 0 elseif air.kind == "heli" then heightOf(self) else math.huge
	local stick = input
	if stick then
		local home = Flight.home(cf)
		if home then
			stick = { throttle = math.max(stick.throttle, 0.6), turn = home, lift = stick.lift }
		end
	end
	local state: Flight.State = {
		cframe = cf,
		velocity = root.AssemblyLinearVelocity - deck,
		spin = root.AssemblyAngularVelocity,
		power = self.power,
		grounded = grounded >= 2,
		height = height,
		alive = alive,
	}
	if input == nil and self.power <= 0 and grounded >= 3 and state.velocity.Magnitude < IDLE then
		-- Parked: nothing else would hold it, it has no tires.
		root:ApplyImpulse(state.velocity * Vector3.new(-1, 0, -1) * root.AssemblyMass)
		root.AssemblyAngularVelocity *= Vector3.new(1, 0, 1)
		return
	end
	local push, spin = Flight.step(air, spec.topSpeed, state, stick, dt)
	root:ApplyImpulse(push * root.AssemblyMass)
	root.AssemblyAngularVelocity = spin
end

return Aircraft
