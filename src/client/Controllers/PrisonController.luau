--!strict
-- PrisonController: the two searchlights of Verano Bay Prison. Where they point is a function of the server's clock
-- (Logic/Prison.spot), so every client draws the same spots and the server judges by the same ones without sending
-- anything. Only drawn at night and near the prison.
-- Also what the prison sounds like: the lockdown klaxon (while the server flashes the JailAlarm lamps), its doors and
-- the wall coming down (the JailMover parts), inmates on the rope, and what the player finds or works off.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Heists = require(ReplicatedStorage.Shared.Config.Sounds.Heists)
local Prison = require(ReplicatedStorage.Shared.Logic.Prison)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local RANGE = 520
local LIGHT = Color3.fromRGB(255, 244, 205)
local SOUND_STEP = 0.5
local FLASH_SECONDS = 1.5 -- the lamps flash every half second while the prison is locked down
local HEARD = 600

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

-- Sounds ----------------------------------------------------------------------------------------------------------

local player = Players.LocalPlayer
local flashedAt = -math.huge
local klaxon: Sfx.Handle? = nil
local klaxonLamp: BasePart? = nil
local movedAt: { [Instance]: number } = {} -- per JailMover, so that a slide or a fall is heard once
local climbedAt: { [Player]: Vector3 } = {}

local function lamp(thing: Instance)
	if thing:IsA("BasePart") then
		thing:GetPropertyChangedSignal("Material"):Connect(function()
			if thing.Material == Enum.Material.Neon then
				flashedAt, klaxonLamp = os.clock(), thing
			end
		end)
	end
end

local function moved(mover: Instance, part: BasePart, falls: boolean)
	local now = os.clock()
	local last = movedAt[mover] or -math.huge
	movedAt[mover] = now
	if now - last > 1 then
		Sfx.play(if falls then Heists.wallFalls else Heists.doorSlide, part.Position)
	end
end

-- The first part of a mover speaks for it: a door slides, a piece of wall (no Move) falls out.
local function watchMover(mover: Instance)
	local part = mover:FindFirstChildWhichIsA("BasePart", true)
	if part == nil then
		return
	end
	if mover:GetAttribute("Move") == nil then
		part:GetPropertyChangedSignal("CanCollide"):Connect(function()
			if not part.CanCollide then
				moved(mover, part, true)
			end
		end)
	else
		part:GetPropertyChangedSignal("CFrame"):Connect(function()
			moved(mover, part, false)
		end)
	end
end

-- The server holds a climber anchored and carries them over the wall.
local function climbers()
	for _, inmate in Players:GetPlayers() do
		local character = inmate.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and root.Anchored and inmate:GetAttribute("Jailed") == true then
			local before = climbedAt[inmate]
			climbedAt[inmate] = root.Position
			if before and (before - root.Position).Magnitude > 0.5 then
				Sfx.play(Heists.climb, root.Position)
			end
		else
			climbedAt[inmate] = nil
		end
	end
end

local function listen()
	local at = klaxonLamp
	local camera = Workspace.CurrentCamera
	local on = at ~= nil
		and at.Parent ~= nil
		and os.clock() - flashedAt < FLASH_SECONDS
		and (camera.CFrame.Position - at.Position).Magnitude < HEARD
	if on and klaxon == nil then
		klaxon = Sfx.loop(Heists.prisonAlarm, at)
	elseif not on and klaxon then
		klaxon:stop(0.5)
		klaxon = nil
	end
	climbers()
end

local function sounds()
	CollectionService:GetInstanceAddedSignal("JailAlarm"):Connect(lamp)
	for _, thing in CollectionService:GetTagged("JailAlarm") do
		lamp(thing)
	end
	CollectionService:GetInstanceAddedSignal("JailMover"):Connect(watchMover)
	for _, thing in CollectionService:GetTagged("JailMover") do
		watchMover(thing)
	end
	for item, found in { Cutters = Heists.found, SheetRope = Heists.sheets } do
		player:GetAttributeChangedSignal(item):Connect(function()
			if player:GetAttribute(item) == true then
				Sfx.flat(found)
			end
		end)
	end
	local ends = 0
	player:GetAttributeChangedSignal("JailUntil"):Connect(function()
		local value = player:GetAttribute("JailUntil")
		local now = if type(value) == "number" then value else 0
		if now > 0 and now < ends then
			Sfx.flat(Heists.jobDone) -- work cut the sentence
		end
		ends = now
	end)
	Players.PlayerRemoving:Connect(function(gone: Player)
		climbedAt[gone] = nil
	end)
	task.spawn(function()
		while true do
			listen()
			task.wait(SOUND_STEP)
		end
	end)
end

function PrisonController:Start()
	sounds()
	CollectionService:GetInstanceAddedSignal("PrisonLight"):Connect(add)
	for _, head in CollectionService:GetTagged("PrisonLight") do
		add(head)
	end
	RunService.RenderStepped:Connect(frame)
end

return PrisonController
