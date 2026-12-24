--!strict
-- Tanks: turns every tank's turret mesh to its attributes (TurretYaw), and, for whoever drives one, follows the camera
-- with the barrel, shows where it points, and fires. Shells in flight (ShellFx).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Graybox = require(Shared.Vehicles.Graybox)
local Explosion = require(Shared.Fx.Explosion)
local Guns = require(Shared.Config.Sounds.Guns)
local Sfx = require(Shared.Util.Sfx)
local Voxel = require(Shared.Fx.Voxel)
local Net = require(Shared.Net.Net)

local PIVOT = Vector3.new(0, 6.4, 1) -- the same as TankService
local TURN = math.rad(70) -- a second
local SEND_EVERY = 0.12
local BREECH_DELAY = 1.2 -- seconds from this player's shot to the next shell going in
local OWN_MUZZLE = 35 -- studs: a shell starting this close to the turret is this tank's

type Tank = {
	root: BasePart,
	spec: Vehicles.VehicleSpec,
	parts: { { weld: Weld, rest: CFrame } },
	yaw: number,
	pitch: number,
}

local TankController = {}
local tanks: { [Model]: Tank } = {}
local shells: { { part: BasePart, from: Vector3, to: Vector3, at: number, seconds: number } } = {}
local ring: Frame
local gui: ScreenGui
local context: InputContext
local sentAt = 0
local turret: Sfx.Handle? = nil -- the whine of the turret this player turns
local turretRoot: BasePart? = nil
local turning = false

local function track(model: Model)
	local spec = Vehicles[(model:GetAttribute("VehicleId") :: string?) or ""]
	local root = model.PrimaryPart
	local skin = model:FindFirstChild("Skin")
	if spec == nil or not spec.tracks or root == nil or skin == nil then
		return
	end
	local parts = {}
	for _, part in skin:GetDescendants() do
		local weld = part:GetAttribute("Turret") == true and part:FindFirstChild("SkinWeld")
		if weld and weld:IsA("Weld") then
			table.insert(parts, { weld = weld, rest = weld.C0 })
		end
	end
	tanks[model] = { root = root, spec = spec, parts = parts, yaw = 0, pitch = 0 }
end

local function mine(): (Model?, Tank?)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local car = if seat and seat.Name == "DriverSeat" then seat.Parent else nil
	if car and car:IsA("Model") and tanks[car] then
		return car, tanks[car]
	end
	return nil, nil
end

local function toward(from: number, to: number, step: number): number
	local d = (to - from + math.pi) % (math.pi * 2) - math.pi
	return from + math.clamp(d, -step, step)
end

local function pivotOf(t: Tank): CFrame
	return t.root.CFrame * CFrame.new(PIVOT - Vector3.new(0, Graybox.rideHeight(t.spec), 0))
end

local function quietTurret()
	if turret then
		turret:stop(0.1)
		turret, turretRoot, turning = nil, nil, false
	end
end

local function turretSound(root: BasePart, on: boolean)
	if turretRoot ~= root then
		quietTurret()
		turret, turretRoot = Sfx.loop(Guns.turret, root, 0), root
	end
	if turret and turning ~= on then
		turning = on
		turret:volume(if on then 1 else 0, 0.15)
	end
end

local function drive(car: Model, t: Tank, dt: number)
	local camera = Workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car, Players.LocalPlayer.Character :: any }
	local look = camera.CFrame
	local hit = Workspace:Raycast(look.Position, look.LookVector * 900, params)
	local aim = if hit then hit.Position else look.Position + look.LookVector * 900
	local pivot = pivotOf(t)
	local rel = pivot:PointToObjectSpace(aim)
	local yawBefore, pitchBefore = t.yaw, t.pitch
	t.yaw = toward(t.yaw, math.atan2(-rel.X, -rel.Z), TURN * dt)
	local pitch = math.clamp(math.atan2(rel.Y, math.sqrt(rel.X ^ 2 + rel.Z ^ 2)), -0.2, 0.6)
	t.pitch += math.clamp(pitch - t.pitch, -TURN * dt, TURN * dt)
	-- Heard while it really swings, not for the small corrections that keep it on target.
	local swung = math.abs((t.yaw - yawBefore + math.pi) % (math.pi * 2) - math.pi) + math.abs(t.pitch - pitchBefore)
	turretSound(t.root, swung > TURN * dt * 0.3)
	if os.clock() - sentAt > SEND_EVERY then
		sentAt = os.clock()
		Net.fireServer("TankAim", (t.yaw + math.pi) % (math.pi * 2) - math.pi, t.pitch)
	end
	-- The ring sits where the shell would land.
	local barrel = pivot * CFrame.Angles(0, t.yaw, 0) * CFrame.Angles(t.pitch, 0, 0)
	local shot = Workspace:Raycast(barrel * Vector3.new(0, 0, -20), barrel.LookVector * 900, params)
	local at, seen =
		camera:WorldToViewportPoint(if shot then shot.Position else barrel.Position + barrel.LookVector * 900)
	ring.Visible = seen
	ring.Position = UDim2.fromOffset(at.X, at.Y)
end

local function drawShells(now: number)
	for i = #shells, 1, -1 do
		local s = shells[i]
		local k = (now - s.at) / math.max(s.seconds, 0.01)
		if k >= 1 then
			s.part:Destroy()
			table.remove(shells, i)
		else
			s.part.CFrame = CFrame.lookAt(s.from:Lerp(s.to, k), s.to)
		end
	end
end

local function fire()
	local car = mine()
	if car then
		Net.fireServer("TankFire")
	end
end

function TankController:Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "TankSight"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Size = UDim2.fromOffset(34, 34)
	ring.BackgroundTransparency = 1
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 1.5
	stroke.Parent = ring
	ring.Parent = gui

	context = Instance.new("InputContext")
	context.Name = "Tank"
	context.Enabled = false
	context.Priority = 2100
	local action = Instance.new("InputAction")
	action.Name = "Shell"
	action.Type = Enum.InputActionType.Bool
	for _, key in { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR1 } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(fire)
	context.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	UserInputService.TouchTap:Connect(function(_at, processed)
		if not processed and context.Enabled then
			fire()
		end
	end)

	Net.onClientEvent("ShellFx", function(from: any, to: any, seconds: any)
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or type(seconds) ~= "number" then
			return
		end
		Explosion.play(from, 7, true)
		Sfx.play(Guns.cannon, from)
		local _, own = mine()
		if own and (pivotOf(own).Position - from).Magnitude < OWN_MUZZLE then
			task.delay(BREECH_DELAY, Sfx.flat, Guns.breech)
		end
		Voxel.puff(from, 5, 8)
		local part = Instance.new("Part")
		part.Name = "Shell"
		part.Size = Vector3.new(0.7, 0.7, 3.4)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 190, 90)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.CFrame = CFrame.lookAt(from, to)
		part.Parent = Workspace.CurrentCamera
		table.insert(shells, { part = part, from = from, to = to, at = os.clock(), seconds = seconds })
	end)

	local vehicles = Workspace:WaitForChild("Vehicles")
	local look = 0
	RunService.RenderStepped:Connect(function(dt)
		look -= dt
		if look <= 0 then
			look = 0.5
			for _, model in vehicles:GetChildren() do
				if model:IsA("Model") and tanks[model] == nil then
					track(model)
				end
			end
		end
		local car, own = mine()
		gui.Enabled = own ~= nil
		context.Enabled = own ~= nil
		if car and own then
			drive(car, own, dt)
		else
			quietTurret()
		end
		for model, t in tanks do
			if model.Parent == nil or t.root.Parent == nil then
				tanks[model] = nil
				continue
			end
			if t ~= own then
				t.yaw = toward(t.yaw, model:GetAttribute("TurretYaw") :: number? or 0, TURN * dt)
			end
			local turn = CFrame.new(0, 0, PIVOT.Z) * CFrame.Angles(0, t.yaw, 0) * CFrame.new(0, 0, -PIVOT.Z)
			for _, p in t.parts do
				local c0 = turn * p.rest
				if p.weld.C0 ~= c0 then
					p.weld.C0 = c0
				end
			end
		end
		drawShells(os.clock())
	end)
end

return TankController
