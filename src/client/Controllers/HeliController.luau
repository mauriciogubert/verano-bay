--!strict
-- Police helicopters and dogs, drawn: turning rotors, the searchlight on whoever it is after, the sound, smoke and fire
-- when it is hit; the dogs' legs. The rotor is heard near by and, thinner, from far off; a hit one sounds its warning.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Engines = require(ReplicatedStorage.Shared.Config.Sounds.Engines)
local Voxel = require(ReplicatedStorage.Shared.Fx.Voxel)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local SOUND = "rbxassetid://9113417759" -- Bell Huey Helicopter Rises For Takeoff 2
local STEADY = NumberRange.new(1.4, 6) -- seconds of it in which the rotor turns evenly

type Heli = {
	root: BasePart,
	main: { { weld: Weld, rest: CFrame } },
	tail: { { weld: Weld, rest: CFrame } },
	lamp: Attachment,
	spot: BasePart,
	light: SpotLight,
	beam: Beam,
	far: Attachment,
	burn: string,
	stops: { () -> () },
	aim: Vector3,
	sound: AudioPlayer,
	warning: Sfx.Handle?,
}

type Dog = { root: BasePart, legs: { { weld: Weld, rest: CFrame } }, stride: number }

local HeliController = {}
local helis: { [Instance]: Heli } = {}
local dogs: { [Instance]: Dog } = {}

local function mounts(model: Instance, name: string): { { weld: Weld, rest: CFrame } }
	local list = {}
	for _, part in model:GetChildren() do
		local weld = part.Name == name and part:FindFirstChild("Mount")
		if weld and weld:IsA("Weld") then
			table.insert(list, { weld = weld, rest = weld.C0 })
		end
	end
	return list
end

local function addHeli(model: Instance)
	local root = model:WaitForChild("Hull", 10)
	local lamp = root and root:WaitForChild("Searchlight", 5)
	if root == nil or not root:IsA("BasePart") or lamp == nil or not lamp:IsA("Attachment") then
		return
	end
	task.wait(0.3)
	local spot = Instance.new("Part")
	spot.Name = "HeliLight"
	spot.Size = Vector3.new(1.6, 1.6, 0.6)
	spot.Shape = Enum.PartType.Ball
	spot.Material = Enum.Material.Neon
	spot.Color = Color3.fromRGB(255, 250, 235)
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = true, false, false, false, false
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = 24
	light.Range = 60
	light.Brightness = 12
	light.Parent = spot
	local near = Instance.new("Attachment")
	near.Parent = spot
	local far = Instance.new("Attachment")
	far.Name = "HeliSpot"
	far.Parent = Workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = near, far
	beam.Width0, beam.Width1 = 1.4, 17
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 248, 226))
	beam.Transparency = NumberSequence.new(0.72, 0.94)
	beam.Parent = spot
	spot.Parent = Workspace.CurrentCamera

	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "Rotor"
	emitter:SetDistanceAttenuation({ [0] = 1, [60] = 0.8, [200] = 0.35, [600] = 0.06, [900] = 0 })
	emitter.Parent = root
	local sound = Instance.new("AudioPlayer")
	sound.Asset = SOUND
	sound.Looping = true
	sound.Volume = 0.9
	sound.PlaybackRegion = STEADY
	sound.TimePosition = STEADY.Min
	sound.Parent = emitter
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance, wire.Parent = sound, emitter, sound
	sound:Play()
	-- From far off only the thump of the blades carries: the same rotor without its highs, fading in with distance.
	local thump = Instance.new("AudioEqualizer")
	thump.LowGain, thump.MidGain, thump.HighGain = 4, -8, -30
	thump.Parent = emitter
	local distant = Instance.new("AudioEmitter")
	distant.Name = "RotorFar"
	distant:SetDistanceAttenuation({ [0] = 0, [200] = 0, [500] = 0.3, [1000] = 0.14, [1800] = 0 })
	distant.Parent = root
	local into = Instance.new("Wire")
	into.SourceInstance, into.TargetInstance, into.Parent = sound, thump, thump
	local out = Instance.new("Wire")
	out.SourceInstance, out.TargetInstance, out.Parent = thump, distant, thump

	helis[model] = {
		root = root,
		main = mounts(model, "MainRotor"),
		tail = mounts(model, "TailRotor"),
		lamp = lamp,
		spot = spot,
		light = light,
		beam = beam,
		far = far,
		burn = "",
		stops = {},
		aim = root.Position - Vector3.new(0, 60, 0),
		sound = sound,
		warning = nil,
	}
end

local function removeHeli(model: Instance)
	local h = helis[model]
	if h == nil then
		return
	end
	helis[model] = nil
	if h.warning then
		h.warning:stop()
	end
	for _, stop in h.stops do
		stop()
	end
	h.spot:Destroy()
	h.far:Destroy()
end

local function burn(h: Heli, kind: string)
	if h.burn == kind then
		return
	end
	h.burn = kind
	for _, stop in h.stops do
		stop()
	end
	table.clear(h.stops)
	local function at(): CFrame?
		return if h.root.Parent then h.root.CFrame * CFrame.new(0, 3.5, 2) else nil
	end
	if kind ~= "" then
		table.insert(h.stops, Voxel.smoke(at, if kind == "fire" then 6 else 3.6, true))
	end
	if kind == "fire" then
		table.insert(h.stops, Voxel.fire(at, 5.5))
	end
end

local function drawHeli(model: Instance, h: Heli, dt: number)
	local health = model:GetAttribute("Health") :: number? or 1
	local t = os.clock()
	local speed = if health <= 0 then 14 else 31
	for _, m in h.main do
		m.weld.C0 = CFrame.new(m.rest.Position) * CFrame.Angles(0, t * speed % (math.pi * 2), 0) * m.rest.Rotation
	end
	for _, m in h.tail do
		m.weld.C0 = CFrame.new(m.rest.Position) * CFrame.Angles(t * 40 % (math.pi * 2), 0, 0) * m.rest.Rotation
	end
	burn(h, if health <= 0 then "fire" elseif health < 0.4 then "smoke" else "")
	-- A hurt one's rotor labours; a dead one's winds down.
	h.sound.PlaybackSpeed = if health <= 0
		then math.max(0.5, h.sound.PlaybackSpeed - dt * 0.2)
		elseif health < 0.4 then 0.93 + math.sin(t * 7) * 0.04
		else 1
	if health > 0 and health < 0.4 then
		h.warning = h.warning or Sfx.loop(Engines.heliWarning, h.root)
	elseif h.warning then
		h.warning:stop(0.2)
		h.warning = nil
	end

	local id = model:GetAttribute("TargetUserId")
	local player = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local target = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = h.lamp.WorldPosition
	local dark = Lighting.ClockTime < 6.6 or Lighting.ClockTime > 17.6
	local on = target ~= nil and health > 0
	h.light.Enabled = on and dark
	h.beam.Enabled = on and dark
	h.spot.Transparency = if on then 0 else 1
	if target then
		h.aim = h.aim:Lerp(target.Position - Vector3.new(0, 2.5, 0), math.min(1, dt * 4))
	end
	local dir = h.aim - from
	if dir.Magnitude > 1 then
		h.spot.CFrame = CFrame.lookAt(from, h.aim)
		h.far.WorldPosition = h.aim
	end
end

local function addDog(model: Instance)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if root == nil or not root:IsA("BasePart") then
		return
	end
	task.wait(0.2)
	local legs = {}
	for i = 1, 4 do
		for _, m in mounts(model, "Leg" .. i) do
			table.insert(legs, m)
		end
	end
	dogs[model] = { root = root, legs = legs, stride = 0 }
end

local function drawDog(d: Dog, dt: number)
	local v = d.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	d.stride += dt * math.min(speed, 30) * 0.75
	local swing = math.min(speed / 16, 1) * 0.95
	for i, leg in d.legs do
		-- A gallop: the front pair together, the back pair half a beat behind.
		local phase = if i <= 2 then (i - 1) * 0.5 else math.pi + (i - 3) * 0.5
		leg.weld.C0 = leg.rest * CFrame.Angles(math.sin(d.stride + phase) * swing, 0, 0)
	end
end

local function track(tag: string, add: (Instance) -> (), remove: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
		task.spawn(add, inst)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, inst in CollectionService:GetTagged(tag) do
		task.spawn(add, inst)
	end
end

function HeliController:Start()
	track("PoliceHeli", addHeli, removeHeli)
	track("PoliceDog", addDog, function(model)
		dogs[model] = nil
	end)
	RunService.RenderStepped:Connect(function(dt)
		for model, h in helis do
			if h.root.Parent then
				drawHeli(model, h, dt)
			end
		end
		for _, d in dogs do
			if d.root.Parent then
				drawDog(d, dt)
			end
		end
	end)
end

return HeliController
