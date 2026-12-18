--!strict
-- One physics step for a raycast car. Used by both modes:
-- Server Authority calls it inside RunService:BindToSimulation; classic calls it in PreSimulation.
-- Touches only the chassis CFrame/velocities, a raycast and impulses (no instance tree queries).

local Config = require(script.Parent.Config)

local CarPhysics = {}

type Wheel = { x: number, z: number, front: boolean }
local WHEELS: { Wheel } = {
	{ x = -1, z = -1, front = true },
	{ x = 1, z = -1, front = true },
	{ x = -1, z = 1, front = false },
	{ x = 1, z = 1, front = false },
}

local function flatten(v: Vector3, normal: Vector3): Vector3?
	local p = v - normal * v:Dot(normal)
	if p.Magnitude < 1e-3 then
		return nil
	end
	return p.Unit
end

function CarPhysics.step(chassis: BasePart, throttle: number, steer: number, dt: number, params: RaycastParams)
	local cf = chassis.CFrame
	local up = cf.UpVector
	local corner = chassis.AssemblyMass / 4
	local com = chassis.AssemblyCenterOfMass
	local linV = chassis.AssemblyLinearVelocity
	local angV = chassis.AssemblyAngularVelocity
	local half = Config.chassisSize / 2
	local rayLength = Config.restLength + Config.wheelRadius
	local steerAngle = math.rad(Config.maxSteerDeg) * math.clamp(steer, -1, 1)
	throttle = math.clamp(throttle, -1, 1)

	for _, wheel in WHEELS do
		local mount = cf:PointToWorldSpace(
			Vector3.new(wheel.x * (half.X - Config.wheelInset.X), -half.Y, wheel.z * (half.Z - Config.wheelInset.Z))
		)
		local hit = workspace:Raycast(mount, -up * rayLength, params)
		if hit then
			local compression = rayLength - hit.Distance
			local v = linV + angV:Cross(mount - com)
			local compressionRate = -v:Dot(up)
			-- Spring-damper along the hit normal: F = k*x + c*dx/dt (never pulls).
			local load = math.max(0, Config.springK * compression + Config.damperC * compressionRate)
			local normal = hit.Normal
			local impulse = normal * load

			local wheelCF = if wheel.front then cf * CFrame.Angles(0, -steerAngle, 0) else cf
			local forward = flatten(wheelCF.LookVector, normal)
			local right = flatten(wheelCF.RightVector, normal)
			local maxGrip = load * Config.gripMu
			if right then
				local lateral = -v:Dot(right) * corner * Config.gripGain / dt
				impulse += right * math.clamp(lateral, -maxGrip, maxGrip)
			end
			if forward then
				local longitudinal = -v:Dot(forward) * corner * Config.rollingResistance
				if not wheel.front then
					longitudinal += throttle * Config.driveForcePerWheel
				end
				impulse += forward * math.clamp(longitudinal, -maxGrip, maxGrip)
			end

			chassis:ApplyImpulseAtPosition(impulse * dt, mount)
		end
	end

	chassis:ApplyImpulse(-linV * linV.Magnitude * Config.dragCoefficient * dt)
end

return CarPhysics
