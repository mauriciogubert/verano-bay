--!strict
-- Muzzle.flash(attachment, at): a short flash part with a PointLight, at the attachment's
-- world position when it is given and still in the world, otherwise at `at`. Lasts
-- Config.Fx.muzzleSeconds. Client only. The part is anchored and non-colliding.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require("../Config/Fx")

local FOLDER_NAME = "Fx"
local MAX_ACTIVE = 40
local COLOR = Color3.fromRGB(255, 200, 120)

type Flash = { part: Part, age: number }

local Muzzle = {}

local flashes: { Flash } = {}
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
	for i = #flashes, 1, -1 do
		local flash = flashes[i]
		flash.age += dt
		if flash.age >= Config.muzzleSeconds or flash.part.Parent == nil then
			flash.part:Destroy()
			table.remove(flashes, i)
		end
	end
	if #flashes == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

function Muzzle.flash(attachment: Attachment?, at: Vector3)
	if not RunService:IsClient() then
		return
	end
	local cframe = CFrame.new(at)
	if attachment and attachment.Parent and attachment:IsDescendantOf(Workspace) then
		cframe = attachment.WorldCFrame
	end
	while #flashes >= MAX_ACTIVE do
		flashes[1].part:Destroy()
		table.remove(flashes, 1)
	end
	local part = Instance.new("Part")
	part.Name = "MuzzleFlash"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Size = Vector3.new(0.35, 0.35, 0.5)
	part.CFrame = cframe
	local light = Instance.new("PointLight")
	light.Color = COLOR
	light.Range = 10
	light.Brightness = 4
	light.Parent = part
	part.Parent = getFolder()
	table.insert(flashes, { part = part, age = 0 })
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

return Muzzle
