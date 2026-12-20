--!strict
-- Blood.burst(position, normal): light blood. 6 to 10 small dark-red cubes thrown along
-- the normal with spread, plus one flat splat on the ground under the hit. Only runs on
-- the client and only when Config.Fx.blood is true.
--
-- No physics and no collision groups: every part is anchored and non-colliding, and one
-- RenderStepped loop moves the cubes on a ballistic arc (gravity from Config). Each cube
-- step raycasts the world (the Fx folder and every player character are excluded, and any
-- Humanoid model hit, such as a pedestrian or police NPC, is skipped by re-casting) and the
-- cube stops where it meets a surface. Cubes fade over Config.Fx.cubeFadeSeconds, splats over
-- Config.Fx.splatFadeSeconds. Maxes are FIFO: the oldest part goes first.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require("../Config/Fx")

local FOLDER_NAME = "Fx"
local COLOR = Color3.fromRGB(110, 8, 8)
local SPLAT_COLOR = Color3.fromRGB(70, 5, 5)
local MIN_CUBES = 6
local MAX_CUBES_PER_BURST = 10
local MIN_CUBE_SIZE = 0.25
local MAX_CUBE_SIZE = 0.45
local SPLAT_MIN_WIDTH = 1.2
local SPLAT_MAX_WIDTH = 2
local SPLAT_THICKNESS = 0.05
local SPLAT_LIFT = 0.04 -- studs off the surface, so it does not z-fight
local SPLAT_RAY_LENGTH = 8
local SPLAT_START_TRANSPARENCY = 0.15
local SPLAT_MIN_NORMAL_Y = 0.5 -- only ground-like surfaces
local PARAMS_REFRESH_SECONDS = 0.5
local MAX_RECASTS = 3 -- re-casts past Humanoid models (NPCs) before giving up

type Cube = { part: Part, velocity: Vector3, age: number, stopped: boolean }
type Splat = { part: Part, age: number }

local Blood = {}

local cubes: { Cube } = {}
local splats: { Splat } = {}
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
	if #cubes == 0 and #splats == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function step(dt: number)
	paramsAge += dt
	if paramsAge >= PARAMS_REFRESH_SECONDS then
		refreshParams()
	end
	local gravity = Vector3.new(0, -Config.gravity, 0)
	for i = #cubes, 1, -1 do
		local cube = cubes[i]
		cube.age += dt
		if cube.age >= Config.cubeFadeSeconds or cube.part.Parent == nil then
			cube.part:Destroy()
			table.remove(cubes, i)
		else
			if not cube.stopped then
				local from = cube.part.Position
				cube.velocity += gravity * dt
				local delta = cube.velocity * dt
				local result = castWorld(from, delta)
				if result then
					cube.part.Position = result.Position + result.Normal * (cube.part.Size.Y / 2)
					cube.stopped = true
					cube.velocity = Vector3.zero
				else
					cube.part.Position = from + delta
				end
			end
			cube.part.Transparency = cube.age / Config.cubeFadeSeconds
		end
	end
	for i = #splats, 1, -1 do
		local splat = splats[i]
		splat.age += dt
		if splat.age >= Config.splatFadeSeconds or splat.part.Parent == nil then
			splat.part:Destroy()
			table.remove(splats, i)
		else
			local t = splat.age / Config.splatFadeSeconds
			splat.part.Transparency = SPLAT_START_TRANSPARENCY + (1 - SPLAT_START_TRANSPARENCY) * t
		end
	end
	stopLoopIfIdle()
end

local function ensureLoop()
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

local function spawnCube(position: Vector3, normal: Vector3, folder: Folder)
	while #cubes >= Config.maxCubes do
		cubes[1].part:Destroy()
		table.remove(cubes, 1)
	end
	local size = rng:NextNumber(MIN_CUBE_SIZE, MAX_CUBE_SIZE)
	local part = newPart("BloodCube")
	part.Color = COLOR
	part.Size = Vector3.new(size, size, size)
	part.CFrame = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
	part.Parent = folder
	local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 1), rng:NextNumber(-1, 1)) * 7
	local velocity = normal * rng:NextNumber(6, 16) + spread + Vector3.new(0, 4, 0)
	table.insert(cubes, { part = part, velocity = velocity, age = 0, stopped = false })
end

local function spawnSplat(position: Vector3, folder: Folder)
	local rayStart = position + Vector3.new(0, 0.5, 0)
	local result = castWorld(rayStart, Vector3.new(0, -SPLAT_RAY_LENGTH, 0))
	if result == nil or result.Normal.Y < SPLAT_MIN_NORMAL_Y then
		return
	end
	while #splats >= Config.maxSplats do
		splats[1].part:Destroy()
		table.remove(splats, 1)
	end
	local normal = result.Normal
	local axis = if math.abs(normal:Dot(Vector3.xAxis)) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local tangent = normal:Cross(axis).Unit
	local width = rng:NextNumber(SPLAT_MIN_WIDTH, SPLAT_MAX_WIDTH)
	local part = newPart("BloodSplat")
	part.Shape = Enum.PartType.Cylinder -- a cylinder's long axis is X: point it along the normal
	part.Color = SPLAT_COLOR
	part.Size = Vector3.new(SPLAT_THICKNESS, width, width)
	local base = CFrame.fromMatrix(result.Position + normal * SPLAT_LIFT, normal, tangent)
	part.CFrame = base * CFrame.Angles(rng:NextNumber(0, 6.28), 0, 0)
	part.Transparency = SPLAT_START_TRANSPARENCY
	part.Parent = folder
	table.insert(splats, { part = part, age = 0 })
end

function Blood.burst(position: Vector3, normal: Vector3)
	if not RunService:IsClient() or not Config.blood then
		return
	end
	local direction = if normal.Magnitude > 0.001 then normal.Unit else Vector3.yAxis
	local folder = getFolder()
	refreshParams()
	local count = rng:NextInteger(MIN_CUBES, MAX_CUBES_PER_BURST)
	for _ = 1, count do
		spawnCube(position, direction, folder)
	end
	spawnSplat(position, folder)
	ensureLoop()
end

return Blood
