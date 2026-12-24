--!strict
-- CrumpleController: bends every nearby car from the "Crumple" attribute the server keeps on the car Model (see
-- Shared/Vehicles/Crumple and VehicleService:Crumple). All meshes of a car hang in one grid of bones (Vehicles/BodyRig),
-- so paint, trim, lamps and glass bend as one piece, the wheels go where their arches go, and the server's hull has the
-- same shape. Parts without skin weights (number plates, spoilers, bought neon) move with the spot they sit on.
-- Bones are only made for a car that has a dent. Anchored proxies (distant traffic) never crumple.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Vehicles = require(Shared:WaitForChild("Config"):WaitForChild("Vehicles") :: ModuleScript)
local BodyRig = require(Shared:WaitForChild("Vehicles"):WaitForChild("BodyRig") :: ModuleScript)
local Crumple = require(Shared:WaitForChild("Vehicles"):WaitForChild("Crumple") :: ModuleScript)
local Graybox = require(Shared:WaitForChild("Vehicles"):WaitForChild("Graybox") :: ModuleScript)
local Sfx = require(Shared:WaitForChild("Util"):WaitForChild("Sfx") :: ModuleScript)
local SoundConfig = Shared:WaitForChild("Config"):WaitForChild("Sounds")
local Engines = require(SoundConfig:WaitForChild("Engines") :: ModuleScript)

local RANGE = 350 -- studs: cars farther from the camera are not re-posed
local EASE_RATE = 11 -- per second: a crash reads as a quick crunch
local RETRY_SECONDS = 0.5 -- how often a car that is not ready yet is checked again
local GLASS_BREAK = 0.72 -- level of any side at which the windows burst
local FALL_LEVEL = 0.85 -- level at which a bumper comes off
local WHEEL_OFF = 0.9 -- a wheel in a corner hit harder than this may come off
local MAX_DEBRIS = 60
local DEBRIS_SECONDS = 8
local SHARDS = 14
local CHAR_COLOR = Color3.fromRGB(24, 22, 22)
local SCUFF_COLOR = Color3.fromRGB(45, 45, 48)

type PartRec = {
	part: BasePart,
	weld: Weld,
	restC0: CFrame,
	centre: Vector3, -- car space (ground at y = 0)
	transparency: number,
	color: Color3,
	isPaint: boolean,
	isGlass: boolean,
	section: string?, -- the zone of a loose piece
	skinned: boolean,
	bones: BodyRig.Bones?,
	gone: boolean, -- it has come off, or burst
}

type CarRec = {
	root: BasePart,
	rig: Vector3,
	ground: number, -- the ground below the root
	parts: { PartRec },
	target: Crumple.State,
	shown: Crumple.State,
	wreck: boolean,
	dirty: boolean,
	primed: boolean, -- the car has been in range at least once; before that its state is not a live crash
	connections: { RBXScriptConnection },
}

type Entry = {
	model: Model,
	connections: { RBXScriptConnection },
	rec: CarRec?,
	nextTry: number,
}

local CrumpleController = {}
local entries: { [Model]: Entry } = {}
local debrisAlive = 0

local OUTWARD = {
	Front = Vector3.new(0, 0, -1),
	Rear = Vector3.new(0, 0, 1),
	Left = Vector3.new(-1, 0, 0),
	Right = Vector3.new(1, 0, 0),
	Top = Vector3.new(0, 1, 0),
}

local function level(state: Crumple.State, zone: string): number
	return (state :: any)[zone]
end

local function peakLevel(state: Crumple.State): number
	local peak = 0
	for _, zone in Crumple.ZONES do
		peak = math.max(peak, level(state, zone))
	end
	return peak
end

local function debrisFolder(): Folder
	local found = Workspace:FindFirstChild("ClientVehicleFx")
	if found ~= nil and found:IsA("Folder") then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientVehicleFx"
	folder.Parent = Workspace
	return folder
end

local function toss(part: BasePart, velocity: Vector3)
	part.Anchored = false
	part.CanCollide = false -- on after a moment, so it does not shove the car it came off
	part.CanQuery = false
	part.Massless = false
	part.Parent = debrisFolder()
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
	debrisAlive += 1
	task.delay(0.25, function()
		part.CanCollide = true
	end)
	task.delay(DEBRIS_SECONDS, function()
		debrisAlive -= 1
		part:Destroy()
	end)
end

-- A bumper that has come off tumbles away.
local function dropPiece(rec: CarRec, p: PartRec, zone: string)
	if debrisAlive >= MAX_DEBRIS then
		return
	end
	local copy = p.part:Clone()
	copy:ClearAllChildren()
	copy.Transparency = p.transparency
	local push = rec.root.CFrame:VectorToWorldSpace(OUTWARD[zone])
	toss(copy, rec.root.AssemblyLinearVelocity * 0.6 + push * 10 + Vector3.new(0, 12, 0))
	Sfx.play(Engines.panel, rec.root.Position)
end

local function burstGlass(rec: CarRec, _p: PartRec)
	Sfx.play(Engines.glass, rec.root.Position)
	for _ = 1, SHARDS do
		if debrisAlive >= MAX_DEBRIS then
			return
		end
		local shard = Instance.new("Part")
		local side = 0.1 + math.random() * 0.2
		shard.Size = Vector3.new(side, 0.05, side)
		shard.Color = Color3.fromRGB(190, 215, 225)
		shard.Material = Enum.Material.Glass
		shard.Transparency = 0.25
		shard.CastShadow = false
		local at = Vector3.new(
			(math.random() * 2 - 1) * rec.rig.X * 0.75,
			rec.ground + rec.rig.Y * (0.65 + 0.25 * math.random()),
			(math.random() - 0.4) * rec.rig.Z
		)
		shard.CFrame = rec.root.CFrame * CFrame.new(at)
		local away = rec.root.CFrame:VectorToWorldSpace(Vector3.new(at.X, 0, at.Z).Unit)
		toss(shard, rec.root.AssemblyLinearVelocity * 0.5 + away * (6 + 10 * math.random()) + Vector3.new(0, 10, 0))
	end
end

-- Property writes on welded parts are costly, so only changed values are assigned.
local function write(p: PartRec, c0: CFrame, transparency: number, color: Color3)
	if p.weld.C0 ~= c0 then
		p.weld.C0 = c0
	end
	if p.part.Transparency ~= transparency then
		p.part.Transparency = transparency
	end
	if p.part.Color ~= color then
		p.part.Color = color
	end
end

-- How the metal around a point has turned.
local function turnAt(rec: CarRec, s: Crumple.State, p: Vector3): CFrame
	local e = 0.4
	local right = BodyRig.point(s, rec.rig, p + Vector3.xAxis * e) - BodyRig.point(s, rec.rig, p - Vector3.xAxis * e)
	local back = BodyRig.point(s, rec.rig, p + Vector3.zAxis * e) - BodyRig.point(s, rec.rig, p - Vector3.zAxis * e)
	right = right.Unit
	local up = back:Cross(right).Unit
	return CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
end

-- quiet: the car was already wrecked when first seen, so nothing falls off in front of the player.
local function poseCar(rec: CarRec, quiet: boolean)
	local s = rec.shown
	local peak = peakLevel(s)
	local field = if peak > 0 then BodyRig.field(s, rec.rig) else nil
	for _, p in rec.parts do
		if p.skinned then
			if field and p.bones == nil then
				p.bones = BodyRig.bones(p.part :: MeshPart, p.centre, rec.rig)
			end
			if p.bones then
				if field then
					BodyRig.pose(p.bones, field)
				else
					for _, bone in p.bones do
						bone.Transform = CFrame.identity
					end
				end
			end
		end
		local c0 = p.restC0
		if field and not p.skinned then
			local to = BodyRig.point(s, rec.rig, p.centre)
			c0 = CFrame.new(to + Vector3.new(0, rec.ground, 0)) * turnAt(rec, s, p.centre) * p.restC0.Rotation
		end
		local transparency = p.transparency
		local loose = p.section ~= nil and level(s, p.section) >= FALL_LEVEL
		if loose or (p.isGlass and peak >= GLASS_BREAK) then
			transparency = 1
			if not p.gone then
				p.gone = true
				if not quiet then
					if loose then
						dropPiece(rec, p, p.section :: string)
					else
						burstGlass(rec, p)
					end
				end
			end
		else
			p.gone = false
		end
		local color = p.color
		if p.isPaint then
			color = color:Lerp(SCUFF_COLOR, 0.24 * peak)
		end
		if rec.wreck then
			color = color:Lerp(CHAR_COLOR, 0.86)
		end
		write(p, c0, transparency, color)
	end
end

-- Where a wheel has got to on a bent car, for VehicleFxController: how its mount has moved (car space), how it leans, and
-- whether it has come off. mount is the wheel's place on the straight car, relative to the root.
function CrumpleController:Wheel(model: Model, mount: Vector3): (Vector3, CFrame, boolean)
	local entry = entries[model]
	local rec = if entry then entry.rec else nil
	if rec == nil then
		return Vector3.zero, CFrame.identity, false
	end
	local s = rec.shown
	local ends, sides = "Front", "Left"
	if mount.Z > 0 then
		ends = "Rear"
	end
	if mount.X > 0 then
		sides = "Right"
	end
	local along, across = level(s, ends), level(s, sides)
	if along < 0.02 and across < 0.02 then
		return Vector3.zero, CFrame.identity, false
	end
	-- The arch around the wheel moves like this; the wheel stays in the middle of it.
	local hub = Vector3.new(mount.X, 0.25 * rec.rig.Y, mount.Z)
	local move = BodyRig.point(s, rec.rig, hub) - hub
	local hit = math.clamp(move.Magnitude / (0.15 * rec.rig.Z), 0, 1)
	local seed = math.floor(mount.X * 31 + mount.Z * 17)
	local out = if mount.X < 0 then -1 else 1
	local lean = math.rad(16 * hit * (0.5 + 0.5 * math.abs(Crumple.jitter(seed, 4))))
	local toe = math.rad(20 * hit * Crumple.jitter(seed, 5))
	-- Only the corner that took the hit loses its wheel.
	local spot = level(s, ends .. "At") * out
	local gone = along >= WHEEL_OFF and spot > 0.3 and Crumple.jitter(seed, 6) > -0.4
	return Vector3.new(move.X, 0, move.Z), CFrame.Angles(0, toe, lean * out), gone
end

local function buildRecord(model: Model, root: BasePart, skin: Model): CarRec?
	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	if spec == nil then
		return nil
	end
	local ground = -Graybox.rideHeight(spec)
	local own = skin:GetAttribute("Rig")
	local rig = if typeof(own) == "Vector3"
		then own * skin:GetScale()
		else Vector3.new(spec.size.X / 2, spec.size.Y, spec.size.Z / 2)
	local parts: { PartRec } = {}
	local function add(inst: Instance): boolean
		if not inst:IsA("BasePart") then
			return true
		end
		local weld = inst:FindFirstChildOfClass("Weld")
		if weld == nil then
			return false -- a part whose weld has not replicated yet: build later, from the whole skin
		end
		local section = inst:GetAttribute("Section")
		table.insert(parts, {
			part = inst,
			weld = weld,
			restC0 = weld.C0,
			centre = weld.C0.Position - Vector3.new(0, ground, 0),
			transparency = inst.Transparency,
			color = inst.Color,
			isPaint = inst:GetAttribute("Paint") == true,
			isGlass = inst.Name == "Glass",
			section = if type(section) == "string" then Crumple.SECTION_ZONE[section] else nil,
			skinned = typeof(own) == "Vector3" and inst:IsA("MeshPart") and inst.HasSkinnedMesh,
			bones = nil,
			gone = false,
		})
		return true
	end
	for _, inst in skin:GetDescendants() do
		if not add(inst) then
			return nil
		end
	end
	if #parts == 0 then
		return nil
	end
	local bought = model:FindFirstChild("ModParts")
	if bought then
		for _, inst in bought:GetDescendants() do
			add(inst)
		end
	end
	return {
		root = root,
		rig = rig,
		ground = ground,
		parts = parts,
		target = Crumple.decode(model:GetAttribute("Crumple")),
		shown = Crumple.new(),
		wreck = model:GetAttribute("Wreck") == true,
		dirty = true,
		primed = false,
		connections = {},
	}
end

local function dropRecord(entry: Entry)
	local rec = entry.rec
	if rec ~= nil then
		for _, connection in rec.connections do
			connection:Disconnect()
		end
	end
	entry.rec = nil
end

-- Builds the car's record once it has a root and a skin with its welds.
local function tryReady(entry: Entry)
	if entry.rec ~= nil then
		return
	end
	local model = entry.model
	local root = model.PrimaryPart
	if root == nil or root.Anchored then
		return
	end
	local skin = model:FindFirstChild("Skin")
	if skin == nil or not skin:IsA("Model") then
		return
	end
	local rec = buildRecord(model, root, skin)
	if rec == nil then
		return
	end
	table.insert(
		rec.connections,
		model:GetAttributeChangedSignal("Crumple"):Connect(function()
			rec.target = Crumple.decode(model:GetAttribute("Crumple"))
			rec.dirty = true
		end)
	)
	table.insert(
		rec.connections,
		model:GetAttributeChangedSignal("Wreck"):Connect(function()
			rec.wreck = model:GetAttribute("Wreck") == true
			rec.dirty = true
		end)
	)
	table.insert(
		rec.connections,
		skin.AncestryChanged:Connect(function()
			if skin.Parent ~= model then
				dropRecord(entry)
			end
		end)
	)
	entry.rec = rec
end

-- The straight, clean car again, before its resting looks are read anew.
local function straighten(rec: CarRec)
	rec.shown = Crumple.new()
	for _, p in rec.parts do
		if p.bones then
			for _, bone in p.bones do
				bone.Transform = CFrame.identity
			end
		end
		if p.weld.Parent then
			p.weld.C0 = p.restC0
		end
	end
end

local function track(model: Model)
	if entries[model] ~= nil then
		return
	end
	local entry: Entry = { model = model, connections = {}, rec = nil, nextTry = 0 }
	entries[model] = entry
	-- The skin may arrive after the car.
	table.insert(
		entry.connections,
		model.ChildAdded:Connect(function()
			tryReady(entry)
		end)
	)
	-- New paint: the resting colours are read again (once the garage lets go of the car).
	table.insert(
		entry.connections,
		model:GetAttributeChangedSignal("Mods"):Connect(function()
			if entry.rec then
				straighten(entry.rec)
			end
			dropRecord(entry)
		end)
	)
	tryReady(entry)
end

local function untrack(model: Model)
	local entry = entries[model]
	if entry == nil then
		return
	end
	dropRecord(entry)
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	entries[model] = nil
end

local function watch(folder: Instance)
	folder.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			track(child)
		end
	end)
	folder.ChildRemoved:Connect(function(child)
		if child:IsA("Model") then
			untrack(child)
		end
	end)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			track(child)
		end
	end
end

local function stepCar(rec: CarRec, k: number)
	if not rec.dirty then
		return
	end
	-- The first look at a car in range is quiet and shows it as it is: a wreck seen for the first time sheds nothing.
	local quiet = not rec.primed
	rec.primed = true
	local shown, target = rec.shown :: any, rec.target :: any
	local moving = false
	for name, goal in target do
		local current = shown[name]
		if quiet or goal < current or math.abs(goal - current) < 0.01 then
			current = goal -- repaired, or there: snap
		else
			current += (goal - current) * k
			moving = true
		end
		shown[name] = current
	end
	for _, spot in Crumple.SPOTS do
		shown[spot] = target[spot]
	end
	rec.dirty = moving
	poseCar(rec, quiet)
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	local k = math.min(1, EASE_RATE * dt)
	for _, entry in entries do
		local rec = entry.rec
		if rec == nil then
			if now >= entry.nextTry then
				entry.nextTry = now + RETRY_SECONDS
				tryReady(entry)
			end
			continue
		end
		if not rec.dirty and rec.primed or (rec.root.Position - eye).Magnitude > RANGE then
			continue
		end
		local ok, err = pcall(stepCar, rec, k)
		if not ok then
			warn(`[Crumple] car {entry.model.Name} failed: {err}`)
			rec.dirty = false -- not retried every frame
		end
	end
end

function CrumpleController:Start()
	task.spawn(function()
		watch(Workspace:WaitForChild("Vehicles"))
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(step, dt)
		if not ok then
			warn(`[Crumple] step failed: {err}`)
		end
	end)
end

return CrumpleController
