--!strict
-- Blood.burst(position, normal, shotDir?): chunky red cubes thrown along the shot, flat red
-- squares on the floor under the hit, and squares on a wall behind the target. Only runs on
-- the client and only when Config.Fx.bloodEnabled is true. Numbers live in Config.Fx.blood.
--
-- No physics and no collision groups: every part is anchored and non-colliding. One
-- RenderStepped loop moves every cube on a hand-computed arc (position = start + v*t + g*t^2/2)
-- for blood.life seconds, then removes it. Puddles and wall squares are flat parts that live
-- blood.puddleLife seconds and fade over the last two; at most blood.maxPuddles exist at once
-- (the oldest goes first). Floor and wall casts skip the Fx folder, player characters and any
-- Humanoid model (pedestrian, police NPC) by re-casting past it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require("../Config/Fx")

local FOLDER_NAME = "Fx"
local CUBE_COLOR = Color3.fromRGB(170, 20, 25)
local PUDDLE_COLOR = Color3.fromRGB(140, 15, 20)
local MIN_SPEED = 14
local MAX_SPEED = 26
local CONE_HALF_ANGLE = math.rad(25) -- a 50 degree cone around the shot direction
local UP_MIX = 0.35 -- how much of the world up is mixed into each cube direction
local GRAVITY = 90 -- studs/s^2
local MAX_SPIN = 12 -- radians/s
local FLOOR_RAY = 12
local PUDDLE_SPREAD = 2.5
local PUDDLE_THICKNESS = 0.05
local PUDDLE_LIFT = 0.02 -- studs off the surface, so it does not z-fight
local PUDDLE_FADE_SECONDS = 2
local MIN_FLOOR_NORMAL_Y = 0.5
local PARAMS_REFRESH_SECONDS = 0.5
local MAX_RECASTS = 3 -- re-casts past Humanoid models (NPCs) before giving up

type Cube = { part: Part, origin: Vector3, velocity: Vector3, spin: Vector3, rotation: CFrame, age: number }
type Puddle = { part: Part, age: number }

local Blood = {}

local cubes: { Cube } = {}
local puddles: { Puddle } = {}
local connection: RBXScriptConnection? = nil
local rng = Random.new()
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local paramsAge = math.huge

local function getFolder(): Folder
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

-- Rebuilds the raycast filter: the Fx folder and every player's character.
local function refreshParams()
	local exclude: { Instance } = { getFolder() }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	paramsAge = 0
end

-- Walks up from an instance to the nearest ancestor Model that holds a Humanoid (pedestrian,
-- police NPC, or any character), skipping plain nested models on the way.
local function findHumanoidModel(instance: Instance): Model?
	local model = instance:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

-- Raycast against world geometry only. A hit on a Humanoid model adds that model to a per-cast
-- exclusion list and re-casts from the hit point (at most MAX_RECASTS times), so blood never
-- lands on NPC bodies. Gives up (nil) if the budget runs out while still hitting a character.
local function castWorld(origin: Vector3, direction: Vector3): RaycastResult?
	local castParams = params
	local filter: { Instance }? = nil
	local start = origin
	local remaining = direction
	for attempt = 0, MAX_RECASTS do
		local result = Workspace:Raycast(start, remaining, castParams)
		if result == nil then
			return nil
		end
		local npc = findHumanoidModel(result.Instance)
		if npc == nil then
			return result
		end
		if attempt == MAX_RECASTS then
			return nil
		end
		if filter == nil then
			filter = table.clone(params.FilterDescendantsInstances)
			castParams = RaycastParams.new()
			castParams.FilterType = params.FilterType
			castParams.RespectCanCollide = params.RespectCanCollide
		end
		table.insert(filter, npc)
		castParams.FilterDescendantsInstances = filter
		remaining -= result.Position - start
		start = result.Position
	end
	return nil
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	return part
end

local function stopLoopIfIdle()
	if #cubes == 0 and #puddles == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function step(dt: number)
	paramsAge += dt
	if paramsAge >= PARAMS_REFRESH_SECONDS then
		refreshParams()
	end
	local life = Config.blood.life
	for i = #cubes, 1, -1 do
		local cube = cubes[i]
		cube.age += dt
		if cube.age >= life or cube.part.Parent == nil then
			cube.part:Destroy()
			table.remove(cubes, i)
		else
			local t = cube.age
			local position = cube.origin + cube.velocity * t + Vector3.new(0, -0.5 * GRAVITY * t * t, 0)
			local spin = cube.spin * t
			cube.part.CFrame = CFrame.new(position) * CFrame.Angles(spin.X, spin.Y, spin.Z) * cube.rotation
		end
	end
	local puddleLife = Config.blood.puddleLife
	for i = #puddles, 1, -1 do
		local puddle = puddles[i]
		puddle.age += dt
		if puddle.age >= puddleLife or puddle.part.Parent == nil then
			puddle.part:Destroy()
			table.remove(puddles, i)
		else
			local left = puddleLife - puddle.age
			if left < PUDDLE_FADE_SECONDS then
				puddle.part.Transparency = 1 - left / PUDDLE_FADE_SECONDS
			end
		end
	end
	stopLoopIfIdle()
end

local function ensureLoop()
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

-- A random direction inside the cone around `shotDir`, lifted a little toward world up.
local function coneDirection(shotDir: Vector3): Vector3
	local angle = rng:NextNumber(0, CONE_HALF_ANGLE)
	local roll = rng:NextNumber(0, 2 * math.pi)
	local spread = Vector3.new(math.sin(angle) * math.cos(roll), math.sin(angle) * math.sin(roll), -math.cos(angle))
	local world = CFrame.lookAt(Vector3.zero, shotDir):VectorToWorldSpace(spread)
	return (world + Vector3.new(0, UP_MIX, 0)).Unit
end

local function spawnCube(position: Vector3, shotDir: Vector3, folder: Folder)
	while #cubes >= Config.maxCubes do
		cubes[1].part:Destroy()
		table.remove(cubes, 1)
	end
	local cfg = Config.blood
	local size = rng:NextNumber(cfg.cubeMin, cfg.cubeMax)
	local part = newPart("BloodCube")
	part.Color = CUBE_COLOR
	part.Size = Vector3.new(size, size, size)
	local rotation = CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
	part.CFrame = CFrame.new(position) * rotation
	part.Parent = folder
	table.insert(cubes, {
		part = part,
		origin = position,
		velocity = coneDirection(shotDir) * rng:NextNumber(MIN_SPEED, MAX_SPEED),
		spin = Vector3.new(rng:NextNumber(-MAX_SPIN, MAX_SPIN), rng:NextNumber(-MAX_SPIN, MAX_SPIN), 0),
		rotation = rotation,
		age = 0,
	})
end

-- One flat square lying on a surface at `point` with surface normal `normal`.
local function layPuddle(point: Vector3, normal: Vector3, width: number, folder: Folder)
	while #puddles >= Config.blood.maxPuddles do
		puddles[1].part:Destroy()
		table.remove(puddles, 1)
	end
	local axis = if math.abs(normal:Dot(Vector3.xAxis)) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local tangent = normal:Cross(axis).Unit
	local part = newPart("BloodPuddle")
	part.Color = PUDDLE_COLOR
	part.Size = Vector3.new(width, PUDDLE_THICKNESS, width)
	local base = CFrame.fromMatrix(point + normal * PUDDLE_LIFT, tangent, normal)
	part.CFrame = base * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	part.Parent = folder
	table.insert(puddles, { part = part, age = 0 })
end

local function spawnFloorPuddles(position: Vector3, folder: Folder)
	local result = castWorld(position, Vector3.new(0, -FLOOR_RAY, 0))
	if result == nil or result.Normal.Y < MIN_FLOOR_NORMAL_Y then
		return
	end
	local cfg = Config.blood
	for _ = 1, cfg.puddles do
		local dx = rng:NextNumber(-PUDDLE_SPREAD, PUDDLE_SPREAD)
		local dz = rng:NextNumber(-PUDDLE_SPREAD, PUDDLE_SPREAD)
		local offset = Vector3.new(dx, 0, dz)
		local width = rng:NextNumber(cfg.puddleMin, cfg.puddleMax)
		layPuddle(result.Position + offset, result.Normal, width, folder)
	end
end

local function spawnWallSplatter(position: Vector3, shotDir: Vector3, folder: Folder)
	local cfg = Config.blood
	local result = castWorld(position, shotDir * cfg.wallReach)
	if result == nil then
		return
	end
	local normal = result.Normal
	local axis = if math.abs(normal:Dot(Vector3.xAxis)) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local tangent = normal:Cross(axis).Unit
	local bitangent = normal:Cross(tangent)
	for _ = 1, cfg.wallSquares do
		local width = rng:NextNumber(cfg.puddleMin, cfg.puddleMax) * 0.6
		local offset = tangent * rng:NextNumber(-1.2, 1.2) + bitangent * rng:NextNumber(-1.2, 1.2)
		layPuddle(result.Position + offset, normal, width, folder)
	end
end

function Blood.burst(position: Vector3, normal: Vector3, shotDir: Vector3?)
	if not RunService:IsClient() or not Config.bloodEnabled then
		return
	end
	local direction: Vector3
	if shotDir and shotDir.Magnitude > 0.001 then
		direction = shotDir.Unit
	elseif normal.Magnitude > 0.001 then
		direction = -normal.Unit -- callers pass the normal pointing back toward the shooter
	else
		direction = Vector3.yAxis
	end
	local folder = getFolder()
	refreshParams()
	for _ = 1, Config.blood.cubes do
		spawnCube(position, direction, folder)
	end
	spawnFloorPuddles(position, folder)
	spawnWallSplatter(position, direction, folder)
	ensureLoop()
end

return Blood
