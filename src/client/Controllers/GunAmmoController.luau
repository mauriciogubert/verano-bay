--!strict
-- GunAmmoController: the rounds in a handgun are written on a small plate beside its barrel: a real thing in the world,
-- welded to the gun, so it swings, kicks and dips with it. Other guns keep their numbers in the corner (HudController).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local CLASSES: { [string]: boolean } = { pistol = true, revolver = true }
local SIZE = Vector3.new(1.5, 0.62, 0.05)
local PIXELS = 220 -- a stud
local LOW = Color3.fromRGB(255, 74, 64)

local GunAmmoController = {}

local player = Players.LocalPlayer
local plate: Part? = nil
local mag: TextLabel
local rest: TextLabel
local def: Weapons.WeaponDef? = nil

local function drop()
	if plate then
		plate:Destroy()
		plate = nil
	end
	def = nil
end

local function put(tool: Tool)
	drop()
	local d = Weapons.list[tostring(tool:GetAttribute("WeaponId"))]
	local handle = tool:WaitForChild("Handle", 3)
	if
		d == nil
		or not CLASSES[d.class]
		or handle == nil
		or not handle:IsA("BasePart")
		or tool.Parent ~= player.Character
	then
		return
	end
	local part = Instance.new("Part")
	part.Name = "AmmoPlate"
	part.Size = SIZE
	part.Transparency = 1
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Massless = true
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- towards the shooter
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.Parent = part
	mag = HudText.new("Mag", gui, 116, HudText.NUMBERS, 116)
	mag.Size = UDim2.fromScale(0.6, 1)
	mag.TextXAlignment = Enum.TextXAlignment.Right
	rest = HudText.new("Reserve", gui, 58, HudText.NUMBERS, 58)
	rest.Position = UDim2.fromScale(0.63, 0)
	rest.Size = UDim2.fromScale(0.37, 0.82)
	rest.TextXAlignment = Enum.TextXAlignment.Left
	rest.TextYAlignment = Enum.TextYAlignment.Bottom
	rest.TextColor3 = Color3.fromRGB(196, 200, 208)
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = part
	-- Over the barrel's front end, turned in a little towards the eye.
	weld.C0 = CFrame.new(-0.42, handle.Size.Y / 2 + 0.36, -handle.Size.Z * 0.4) * CFrame.Angles(0, math.rad(-10), 0)
	weld.Parent = part
	part.Parent = tool
	plate, def = part, d
end

local function draw()
	local d = def
	if plate == nil or d == nil then
		return
	end
	local n = (player:GetAttribute("HudMag") :: number?) or 0
	local reserve = player:GetAttribute("HudReserve")
	local reloading = player:GetAttribute("HudReloading") == true
	mag.Text = tostring(n)
	mag.TextColor3 = if n <= math.ceil(d.mag * 0.25) then LOW else Color3.new(1, 1, 1)
	mag.TextTransparency = if reloading then 0.35 + 0.35 * math.sin(os.clock() * 14) else 0
	rest.Text = if d.stun or reserve == nil then "" else tostring(reserve)
end

local function watch(character: Model)
	drop()
	character.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Tool") then
			put(child)
		end
	end)
	character.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Tool") and plate and plate.Parent == child then
			drop()
		end
	end)
	local tool = character:FindFirstChildOfClass("Tool")
	if tool then
		put(tool)
	end
end

function GunAmmoController:Start()
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	RunService.PreRender:Connect(draw)
end

return GunAmmoController
