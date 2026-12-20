--!strict
-- Tracer.draw(from, to): a thin neon line that fades out over Config.Fx.tracer.time.
-- Client only. Parts live in Workspace.Fx, anchored and non-colliding, and are animated
-- by one RenderStepped loop.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require("../Config/Fx")

local FOLDER_NAME = "Fx"
local MIN_LENGTH = 0.5
local MAX_ACTIVE = 80
local COLOR = Color3.fromRGB(255, 255, 255)

type Line = { part: Part, age: number }

local Tracer = {}

local lines: { Line } = {}
local connection: RBXScriptConnection? = nil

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

local function step(dt: number)
	for i = #lines, 1, -1 do
		local line = lines[i]
		line.age += dt
		if line.age >= Config.tracer.time or line.part.Parent == nil then
			line.part:Destroy()
			table.remove(lines, i)
		else
			line.part.Transparency = line.age / Config.tracer.time
		end
	end
	if #lines == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

function Tracer.draw(from: Vector3, to: Vector3)
	if not RunService:IsClient() then
		return
	end
	local length = (to - from).Magnitude
	if length < MIN_LENGTH then
		return
	end
	while #lines >= MAX_ACTIVE do
		lines[1].part:Destroy()
		table.remove(lines, 1)
	end
	local part = Instance.new("Part")
	part.Name = "Tracer"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Size = Vector3.new(Config.tracer.width, Config.tracer.width, length)
	part.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	part.Parent = getFolder()
	table.insert(lines, { part = part, age = 0 })
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

return Tracer
