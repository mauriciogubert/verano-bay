--!strict
-- DriverController: makes whoever sits at the wheel look like they are driving, players and NPCs alike. Hands stay on the
-- rim while the steering wheel turns with the front wheels, the head looks into the bend, the body sways, a hand drops
-- to the gear lever on the straight, and at a standstill the driver looks around.
-- The poses come from Shared.Vehicles.Cabin and are written to the Motor6D transforms after the stock animations. The
-- server seats NPC drivers in the same resting pose, so nothing jumps where this controller stops (RANGE).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Cabin = require(Shared.Vehicles.Cabin)
local VehicleController = require(script.Parent.VehicleController)

local RANGE = 140 -- studs from the camera
local HALF_RATE = 70 -- beyond this a driver is posed every other frame
local WHEEL_RANGE = 80 -- a steering wheel is drawn within this
local WHEEL_RATIO = 3.6 -- steering wheel turn for each degree of the front wheels
local WHEEL_MAX = math.rad(150)
local JOINTS = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }

type Driver = {
	model: Model,
	root: BasePart,
	seat: Seat?,
	spec: Vehicles.VehicleSpec,
	rig: Model?,
	joints: { [string]: Motor6D },
	npc: boolean,
	seed: number,
	angle: number,
	sway: number,
	rest: number,
	straight: number,
	look: number,
	blend: number, -- 0..1 from the pose on entering to the driving pose
	start: { [string]: CFrame },
	wheel: MeshPart?,
	dist: number,
	owed: number,
	riders: { Rider },
}
-- Somebody in another seat than the driver's.
type Rider = { seat: Seat, place: Cabin.Place, rig: Model?, joints: { [string]: Motor6D }, seed: number }

local DriverController = {}
local drivers: { [Model]: Driver } = {}
local folder: Folder
local frame = 0

local function track(model: Model): Driver?
	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	local root = model.PrimaryPart
	if spec == nil or root == nil then
		return nil
	end
	local traffic: any = model:GetAttribute("TrafficId")
	local riders: { Rider } = {}
	for i, place in Cabin.places(spec) do
		local seat = model:FindFirstChild(place.seat)
		if i > 1 and seat and seat:IsA("Seat") then
			table.insert(riders, { seat = seat, place = place, rig = nil, joints = {}, seed = i })
		end
	end
	return {
		model = model,
		root = root,
		seat = model:FindFirstChild("DriverSeat") :: Seat?,
		spec = spec,
		rig = nil,
		joints = {},
		npc = false,
		seed = if type(traffic) == "number" then traffic else 0,
		angle = 0,
		sway = 0,
		rest = 0,
		straight = 0,
		look = 0,
		blend = 1,
		start = {},
		wheel = nil,
		dist = 0,
		owed = 0,
		riders = riders,
	}
end

local function untrack(d: Driver)
	if d.wheel then
		d.wheel:Destroy()
	end
	drivers[d.model] = nil
end

-- Who is at the wheel now; finds the joints when that changes.
local function findRig(d: Driver)
	local occupant = d.seat and d.seat.Occupant
	local rig: Instance? = if occupant then occupant.Parent else d.model:FindFirstChild("NpcDriver")
	if rig ~= d.rig then
		d.rig = nil
		table.clear(d.joints)
		if rig == nil or not rig:IsA("Model") then
			return
		end
		for _, name in JOINTS do
			local joint = rig:FindFirstChild(name, true)
			if joint == nil or not joint:IsA("Motor6D") then
				table.clear(d.joints)
				return -- not streamed in yet, or not R6
			end
			d.joints[name] = joint
		end
		d.rig = rig
		d.npc = occupant == nil
		d.blend = if d.npc then 1 else 0
		for name, joint in d.joints do
			d.start[name] = joint.C0 * joint.Transform * joint.C1:Inverse()
		end
	end
end

local function steerOf(d: Driver): number
	local active, chassis = VehicleController:GetActive()
	if chassis and active == d.model then
		return chassis.steerAngle
	end
	local cf = d.root.CFrame
	local speed = d.root.AssemblyLinearVelocity:Dot(cf.LookVector)
	if math.abs(speed) < 1.5 then
		return math.deg(d.angle) / WHEEL_RATIO -- standing still: the wheels stay as they are
	end
	local yaw = d.root.AssemblyAngularVelocity:Dot(cf.UpVector)
	return math.clamp(-math.deg(math.atan(d.spec.wheelbase * yaw / speed)), -d.spec.maxSteer, d.spec.maxSteer)
end

local function animate(d: Driver, dt: number, now: number)
	local target = math.clamp(math.rad(steerOf(d)) * WHEEL_RATIO, -WHEEL_MAX, WHEEL_MAX)
	d.angle += (target - d.angle) * (1 - math.exp(-dt * 9))
	local rig = d.rig
	if rig == nil or rig:GetAttribute("NpcAnim") == "slump" then
		return
	end
	local cf = d.root.CFrame
	local speed = d.root.AssemblyLinearVelocity.Magnitude
	local side = d.root.AssemblyAngularVelocity:Dot(cf.UpVector) * speed -- sideways acceleration, + to the left
	d.sway += (math.clamp(side / 700, -0.13, 0.13) - d.sway) * (1 - math.exp(-dt * 5))
	d.straight = if math.abs(d.angle) < 0.22 then d.straight + dt else 0
	local rests = not d.npc or d.seed % 3 == 0
	local rest = if rests and speed > 14 and d.straight > 2.2 then 1 else 0
	d.rest += (rest - d.rest) * (1 - math.exp(-dt * (if rest == 1 then 4 else 14)))
	local look = 0
	if speed < 2 then
		-- Left, right, left again, as one does at a junction.
		look = math.sin(now * 0.9 + d.seed) * math.max(0, math.sin(now * 0.37 + d.seed * 1.7)) * 0.75
	else
		look = math.noise(now * 0.35, d.seed * 0.71) * 0.3
	end
	d.look += (look - d.look) * (1 - math.exp(-dt * 6))
	local pose = Cabin.pose(d.spec, {
		angle = d.angle,
		look = d.look,
		nod = math.noise(now * 0.5, d.seed * 1.3) * 0.08,
		sway = d.sway + math.noise(now * 1.4, d.seed) * math.min(speed, 60) / 60 * 0.03,
		rest = d.rest,
		wave = if d.npc and d.seed % 5 == 1 then 1 else 0,
	})
	d.blend = math.min(1, d.blend + dt / 0.45)
	local k = d.blend * d.blend * (3 - 2 * d.blend)
	for name, joint in d.joints do
		local rel = pose[name]
		if k < 1 then
			rel = d.start[name]:Lerp(rel, k)
		end
		joint.Transform = joint.C0:Inverse() * rel * joint.C1
	end
end

local function poseRiders(d: Driver, now: number)
	for _, r in d.riders do
		local occupant = r.seat.Occupant
		local rig = if occupant then occupant.Parent else nil
		if rig ~= r.rig then
			r.rig = nil
			table.clear(r.joints)
			if rig and rig:IsA("Model") then
				for _, name in JOINTS do
					local joint = rig:FindFirstChild(name, true)
					if joint and joint:IsA("Motor6D") then
						r.joints[name] = joint
					end
				end
				if r.joints.RootJoint and r.joints.Neck and r.joints["Left Hip"] and r.joints["Right Hip"] then
					r.rig = rig
				end
			end
		end
		if r.rig then
			local pose = Cabin.ride(d.spec, r.place, math.noise(now * 0.3, r.seed * 3.1) * 0.9)
			for name, joint in r.joints do
				joint.Transform = joint.C0:Inverse() * pose[name] * joint.C1
			end
		end
	end
end

local function step(dt: number)
	frame += 1
	dt = math.min(dt, 0.1)
	local camera = Workspace.CurrentCamera
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if camera == nil or vehicles == nil then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	for _, d in drivers do
		if
			d.model.Parent ~= vehicles
			or d.model.PrimaryPart ~= d.root
			or (d.root.Position - eye).Magnitude > RANGE + 20
		then
			untrack(d)
		end
	end
	if frame % 6 == 0 then
		for _, model in vehicles:GetChildren() do
			if drivers[model :: Model] == nil and model:IsA("Model") and model.PrimaryPart then
				if (model.PrimaryPart.Position - eye).Magnitude < RANGE then
					local d = track(model)
					if d then
						drivers[model] = d
					end
				end
			end
		end
	end
	for _, d in drivers do
		d.dist = (d.root.Position - eye).Magnitude
		findRig(d)
		if d.npc and d.dist > HALF_RATE and d.owed == 0 then
			d.owed = dt
			continue
		end
		local owed = d.owed
		d.owed = 0
		animate(d, dt + owed, now)
		poseRiders(d, now)
	end
end

-- The steering wheels: local parts, placed after the cars have moved.
local function placeWheels()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild("SteeringWheel")
	for _, d in drivers do
		if d.dist < WHEEL_RANGE then
			local cf = Cabin.wheel(d.spec, d.angle)
			if cf and d.wheel == nil and source and source:IsA("MeshPart") then
				local wheel = source:Clone()
				wheel.Parent = folder
				d.wheel = wheel
			end
			if cf and d.wheel then
				d.wheel.CFrame = d.root.CFrame * cf
			end
		elseif d.wheel then
			d.wheel:Destroy()
			d.wheel = nil
		end
	end
end

function DriverController:Count(): number
	local n = 0
	for _, d in drivers do
		if d.rig then
			n += 1
		end
	end
	return n
end

function DriverController:Start()
	folder = Instance.new("Folder")
	folder.Name = "ClientSteeringWheels"
	folder.Parent = Workspace
	-- Connected late, so that it writes after NpcAnimController and AnimController.
	task.delay(1, function()
		RunService.PreSimulation:Connect(step)
		RunService.RenderStepped:Connect(placeWheels)
	end)
end

return DriverController
