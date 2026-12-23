--!strict
-- PrisonController: the two searchlights of Verano Bay Prison. Where they point is a function of the server's clock
-- (Logic/Prison.spot), so every client draws the same spots and the server judges by the same ones without sending
-- anything. Only drawn at night and near the prison.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Prison = require(ReplicatedStorage.Shared.Logic.Prison)

local RANGE = 520
local LIGHT = Color3.fromRGB(255, 244, 205)

type Lamp = { head: BasePart, pool: Part, beam: Beam, ground: Attachment }

local PrisonController = {}
local lamps: { [Instance]: Lamp } = {}

local function add(head: Instance)
	if not head:IsA("BasePart") or lamps[head] then
		return
	end
	local pool = Instance.new("Part")
	pool.Name = "SearchPool"
	pool.Shape = Enum.PartType.Cylinder
	pool.Size = Vector3.new(0.12, Prison.SPOT_RADIUS * 2, Prison.SPOT_RADIUS * 2)
	pool.Anchored, pool.CanCollide, pool.CanQuery, pool.CanTouch, pool.CastShadow = true, false, false, false, false
	pool.Material, pool.Color, pool.Transparency = Enum.Material.Neon, LIGHT, 0.78
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Color, glow.Shadows = 24, 2.2, LIGHT, false
	glow.Parent = pool
	local from, ground = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent = head
	ground.Parent = pool
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, ground
	beam.Width0, beam.Width1 = 2, Prison.SPOT_RADIUS * 2
	beam.Color = ColorSequence.new(LIGHT)
	beam.LightEmission, beam.LightInfluence, beam.FaceCamera, beam.Segments = 1, 0, true, 1
	beam.Transparency = NumberSequence.new(0.55, 0.88)
	beam.Parent = pool
	lamps[head] = { head = head, pool = pool, beam = beam, ground = ground }
	head.Destroying:Once(function()
		lamps[head] = nil
		pool:Destroy()
	end)
end

local function frame()
	local map = Workspace:FindFirstChild("Map")
	local lockup = map and map:FindFirstChild("Lockup")
	local yard = lockup and lockup:FindFirstChild("Yard") :: BasePart?
	local camera = Workspace.CurrentCamera
	if yard == nil or camera == nil then
		return
	end
	local t = Workspace:GetServerTimeNow()
	local on = (camera.CFrame.Position - yard.Position).Magnitude < RANGE and Prison.night(Prison.clock(t))
	for _, lamp in lamps do
		if on and lamp.head.Parent then
			local at = yard.CFrame
				* (Prison.spot(lamp.head:GetAttribute("Index") :: number, t) + Vector3.new(0, 0.2, 0))
			lamp.pool.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
			lamp.head.CFrame = CFrame.lookAt(lamp.head.Position, at) * CFrame.Angles(0, math.pi, 0)
			local lens = lamp.head:FindFirstChild("Lens")
			if lens and lens:IsA("BasePart") then
				lens.CFrame = lamp.head.CFrame * CFrame.new(0, 0, 1.5)
			end
			lamp.pool.Parent = Workspace
		elseif lamp.pool.Parent then
			lamp.pool.Parent = nil
		end
	end
end

function PrisonController:Start()
	CollectionService:GetInstanceAddedSignal("PrisonLight"):Connect(add)
	for _, head in CollectionService:GetTagged("PrisonLight") do
		add(head)
	end
	RunService.RenderStepped:Connect(frame)
end

return PrisonController
