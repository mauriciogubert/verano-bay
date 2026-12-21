--!strict
-- Muzzle.flash(attachment, at, class?): a white glow blob (a neon ball about 0.3 of a torso width,
-- with a faint short-range white PointLight) for one frame, Config.Fx.muzzleSeconds, and a couple
-- of grey smoke puffs, at the attachment's world position when it is given and still in the world,
-- otherwise at `at`. The light stays small so the flash does not wash the shooter and the ground
-- white. `class` is the weapon class (Config.Weapons); without it the class is read from the
-- attachment's Tool (its WeaponId). Classes in Config.Fx.muzzle.noSmoke get no smoke. The smoke
-- lasts Config.Fx.muzzle.smokeTime. Client only. Every part is anchored, non-colliding and
-- animated by one RenderStepped loop.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require("../Config/Fx")
local Weapons = require("../Config/Weapons")

local FOLDER_NAME = "Fx"
local MAX_ACTIVE = 40
local MAX_SMOKE = 60
local FLASH_SIZE = 0.6 -- studs: about 0.3 of a 2-stud torso
local LIGHT_BRIGHTNESS = 0.6
local LIGHT_RANGE = 4 -- studs
local FLASH_TRANSPARENCY = 0.1
local COLOR = Color3.new(1, 1, 1)
local SMOKE_COLOR = Color3.fromRGB(150, 150, 150)
local SMOKE_START_SIZE = 0.5
local SMOKE_END_SIZE = 1.6
local SMOKE_START_TRANSPARENCY = 0.6
local SMOKE_DRIFT = 1.5 -- studs up over the smoke's life

type Flash = { part: Part, age: number }
type Smoke = { part: Part, origin: Vector3, age: number }

local Muzzle = {}

local flashes: { Flash } = {}
local smokes: { Smoke } = {}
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

local function newBall(name: string, material: Enum.Material, color: Color3, size: number): Part
	local ball = Instance.new("Part")
	ball.Name = name
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = material
	ball.Shape = Enum.PartType.Ball
	ball.Color = color
	ball.Size = Vector3.new(size, size, size)
	return ball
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
	local smokeTime = Config.muzzle.smokeTime
	for i = #smokes, 1, -1 do
		local smoke = smokes[i]
		smoke.age += dt
		if smoke.age >= smokeTime or smoke.part.Parent == nil then
			smoke.part:Destroy()
			table.remove(smokes, i)
		else
			local t = smoke.age / smokeTime
			local size = SMOKE_START_SIZE + (SMOKE_END_SIZE - SMOKE_START_SIZE) * t
			smoke.part.Size = Vector3.new(size, size, size)
			smoke.part.Position = smoke.origin + Vector3.new(0, SMOKE_DRIFT * t, 0)
			smoke.part.Transparency = SMOKE_START_TRANSPARENCY + (1 - SMOKE_START_TRANSPARENCY) * t
		end
	end
	if #flashes == 0 and #smokes == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

-- The weapon class of the Tool holding this attachment (Handle.Muzzle), or nil.
local function classOf(attachment: Attachment?): string?
	local tool = if attachment then attachment:FindFirstAncestorOfClass("Tool") else nil
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	local def = if type(id) == "string" then Weapons.list[id] else nil
	return if def then def.class else nil
end

function Muzzle.flash(attachment: Attachment?, at: Vector3, class: string?)
	if not RunService:IsClient() then
		return
	end
	local weaponClass = class or classOf(attachment)
	local smokeCount = if weaponClass and Config.muzzle.noSmoke[weaponClass] then 0 else Config.muzzle.smoke
	local cframe = CFrame.new(at)
	if attachment and attachment.Parent and attachment:IsDescendantOf(Workspace) then
		cframe = attachment.WorldCFrame
	end
	while #flashes >= MAX_ACTIVE do
		flashes[1].part:Destroy()
		table.remove(flashes, 1)
	end
	local folder = getFolder()
	local part = newBall("MuzzleFlash", Enum.Material.Neon, COLOR, FLASH_SIZE)
	part.Transparency = FLASH_TRANSPARENCY
	part.CFrame = cframe
	local light = Instance.new("PointLight")
	light.Color = COLOR
	light.Range = LIGHT_RANGE
	light.Brightness = LIGHT_BRIGHTNESS
	light.Parent = part
	part.Parent = folder
	table.insert(flashes, { part = part, age = 0 })

	for _ = 1, smokeCount do
		while #smokes >= MAX_SMOKE do
			smokes[1].part:Destroy()
			table.remove(smokes, 1)
		end
		local puff = newBall("MuzzleSmoke", Enum.Material.SmoothPlastic, SMOKE_COLOR, SMOKE_START_SIZE)
		puff.Transparency = SMOKE_START_TRANSPARENCY
		puff.Position = cframe.Position
		puff.Parent = folder
		table.insert(smokes, { part = puff, origin = cframe.Position, age = 0 })
	end
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

return Muzzle
