--!strict
-- Explosion.play(pos): a grenade blast. Orange sparks thrown out for 0.1 s, then an orange-yellow fireball that
-- swells to about 5 studs and fades over 0.25 s, a flash of light from the first frame, and a short camera shake
-- for the local player within 30 studs. Client only. Every part is anchored, non-colliding and animated by one
-- RenderStepped loop. The shake moves only the camera position, after the camera scripts (the default camera
-- rebuilds its position every frame, so nothing is left behind).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FOLDER_NAME = "Fx"
local MAX_ACTIVE = 12
local SPARKS = 10
local SPARK_TIME = 0.1 -- seconds
local SPARK_SPEED = 45 -- studs/s
local SPARK_SIZE = 0.25
local SPARK_COLOR = Color3.fromRGB(255, 150, 40)
local BALL_START = 0.1 -- seconds: the fireball follows the sparks
local BALL_TIME = 0.25
local BALL_FROM = 2.5 -- studs across
local BALL_TO = 5
local BALL_HOT = Color3.fromRGB(255, 235, 120)
local BALL_COOL = Color3.fromRGB(255, 120, 30)
local LIGHT_COLOR = Color3.fromRGB(255, 190, 110)
local LIGHT_RANGE = 28
local LIGHT_BRIGHTNESS = 6
local SHAKE_RADIUS = 30 -- studs from the local character
local SHAKE_TIME = 0.3 -- seconds
local SHAKE_STUDS = 0.35 -- the largest jolt, right at the blast
local SHAKE_STEP = "ExplosionShake"

type Blast = { sparks: { Part }, dirs: { Vector3 }, ball: Part, light: PointLight, origin: Vector3, age: number }

local Explosion = {}

local blasts: { Blast } = {}
local connection: RBXScriptConnection? = nil
local rng = Random.new()
local shakeUntil = 0
local shakeAmp = 0
local shakeBound = false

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

local function newPart(name: string, color: Color3, size: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = Vector3.new(size, size, size)
	return part
end

local function clearSparks(blast: Blast)
	for _, spark in blast.sparks do
		spark:Destroy()
	end
	table.clear(blast.sparks)
end

local function remove(index: number)
	local blast = blasts[index]
	clearSparks(blast)
	blast.ball:Destroy()
	table.remove(blasts, index)
end

local function step(dt: number)
	local life = BALL_START + BALL_TIME
	for i = #blasts, 1, -1 do
		local blast = blasts[i]
		blast.age += dt
		local age = blast.age
		if age >= life or blast.ball.Parent == nil then
			remove(i)
			continue
		end
		if age >= SPARK_TIME then
			clearSparks(blast)
		else
			for j, spark in blast.sparks do
				spark.Position = blast.origin + blast.dirs[j] * (SPARK_SPEED * age)
				spark.Transparency = age / SPARK_TIME
			end
		end
		if age >= BALL_START then
			local k = (age - BALL_START) / BALL_TIME
			local size = BALL_FROM + (BALL_TO - BALL_FROM) * (1 - (1 - k) * (1 - k))
			blast.ball.Size = Vector3.new(size, size, size)
			blast.ball.Position = blast.origin
			blast.ball.Color = BALL_HOT:Lerp(BALL_COOL, k)
			blast.ball.Transparency = 0.05 + 0.95 * k * k
		end
		blast.light.Brightness = LIGHT_BRIGHTNESS * (1 - age / life)
	end
	if #blasts == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function shakeStep(_dt: number)
	local camera = Workspace.CurrentCamera
	local left = shakeUntil - os.clock()
	if left <= 0 or camera == nil then
		RunService:UnbindFromRenderStep(SHAKE_STEP)
		shakeBound = false
		return
	end
	local a = shakeAmp * left / SHAKE_TIME
	camera.CFrame = camera.CFrame * CFrame.new((rng:NextNumber() * 2 - 1) * a, (rng:NextNumber() * 2 - 1) * a, 0)
end

-- Jolts the camera when the local character is within SHAKE_RADIUS of pos, harder the closer it is.
local function shake(pos: Vector3)
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local distance = (root.Position - pos).Magnitude
	if distance > SHAKE_RADIUS then
		return
	end
	local amp = SHAKE_STUDS * (1 - distance / SHAKE_RADIUS)
	local left = math.max(0, shakeUntil - os.clock())
	if amp < shakeAmp * left / SHAKE_TIME then
		return -- a stronger shake is still running
	end
	shakeAmp = amp
	shakeUntil = os.clock() + SHAKE_TIME
	if not shakeBound then
		shakeBound = true
		RunService:BindToRenderStep(SHAKE_STEP, Enum.RenderPriority.Camera.Value + 3, shakeStep)
	end
end

function Explosion.play(pos: Vector3)
	if not RunService:IsClient() then
		return
	end
	while #blasts >= MAX_ACTIVE do
		remove(1)
	end
	local folder = getFolder()
	local sparks: { Part } = {}
	local dirs: { Vector3 } = {}
	for i = 1, SPARKS do
		local x, z = rng:NextNumber() * 2 - 1, rng:NextNumber() * 2 - 1
		dirs[i] = Vector3.new(x, 0.3 + rng:NextNumber(), z).Unit -- outward and upward
		local spark = newPart("ExplosionSpark", SPARK_COLOR, SPARK_SIZE)
		spark.Position = pos
		spark.Parent = folder
		sparks[i] = spark
	end
	local ball = newPart("ExplosionBall", BALL_HOT, BALL_FROM)
	ball.Shape = Enum.PartType.Ball
	ball.Transparency = 1 -- shows once the sparks are out
	ball.Position = pos
	local light = Instance.new("PointLight")
	light.Color = LIGHT_COLOR
	light.Range = LIGHT_RANGE
	light.Brightness = LIGHT_BRIGHTNESS
	light.Parent = ball
	ball.Parent = folder
	table.insert(blasts, { sparks = sparks, dirs = dirs, ball = ball, light = light, origin = pos, age = 0 })
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
	shake(pos)
end

return Explosion
