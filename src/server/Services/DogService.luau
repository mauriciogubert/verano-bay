--!strict
-- Police dogs. From three stars a cruiser's crew lets one out: it runs the suspect down, bites the legs and pulls them
-- over. It can be shot (WeaponService target "Dog"). DogController moves its legs.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local WeaponService = require(script.Parent.WeaponService)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local HEALTH = 45
local SPEED = 27
local REACH = 5
local BITE = 13
local BITE_EVERY = 2.6
local HIP = 1.4 -- legs, below the body box
local LEGS = {
	Vector3.new(-0.42, 1.75, -1.35),
	Vector3.new(0.42, 1.75, -1.35),
	Vector3.new(-0.42, 1.75, 1.3),
	Vector3.new(0.42, 1.75, 1.3),
}

type Dog = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	target: Player,
	health: number,
	biteAt: number,
	lostAt: number?,
}

local DogService = {}
local dogs: { [Model]: Dog } = {}
local folder: Folder

local function build(at: Vector3): (Model, BasePart, Humanoid)
	local kit = ReplicatedStorage.Assets.Police
	local model = Instance.new("Model")
	model.Name = "PoliceDog"
	model:SetAttribute("Target", "Dog")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.4, 1.6, 4.4)
	root.Transparency = 1
	root.CanTouch = false
	root.CFrame = CFrame.new(at)
	root.Parent = model
	model.PrimaryPart = root
	local ground = CFrame.new(0, -(HIP + root.Size.Y / 2), 0)
	local function mount(source: Instance, offset: CFrame, name: string)
		for _, part in source:GetChildren() do
			if part:IsA("BasePart") then
				local copy = part:Clone()
				copy.Name = name
				copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.Massless =
					false, false, false, false, true
				local weld = Instance.new("Weld")
				weld.Name = "Mount"
				weld.Part0, weld.Part1 = root, copy
				weld.C0 = offset
				weld.C1 = part.CFrame:Inverse()
				weld.Parent = copy
				copy.Parent = model
			end
		end
	end
	mount(kit.PD_Dog, ground, "Body")
	for i, p in LEGS do
		mount(kit.PD_DogLeg, ground * CFrame.new(p), "Leg" .. i)
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.HipHeight = HIP
	humanoid.WalkSpeed = SPEED
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	for _, state in
		{ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing }
	do
		humanoid:SetStateEnabled(state, false)
	end
	humanoid.Parent = model
	model.Parent = folder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "PoliceDog")
	return model, root, humanoid
end

-- most: how many this suspect may have on them at once.
function DogService:Release(target: Player, at: Vector3, most: number)
	local n = 0
	for _, d in dogs do
		if d.target == target then
			n += 1
		end
	end
	if n >= most then
		return
	end
	local model, root, humanoid = build(at + Vector3.new(0, 2.5, 0))
	dogs[model] =
		{ model = model, root = root, humanoid = humanoid, target = target, health = HEALTH, biteAt = 0, lostAt = nil }
end

local function die(d: Dog)
	dogs[d.model] = nil
	d.model:SetAttribute("Down", true)
	d.humanoid.PlatformStand = true
	d.root.AssemblyAngularVelocity = d.root.CFrame.LookVector * 5
	task.delay(15, function()
		d.model:Destroy()
	end)
end

local function think(d: Dog, now: number)
	local s = PoliceAIService:SuspectOf(d.target)
	if d.root.Parent == nil or d.root.Position.Y < -60 then
		dogs[d.model] = nil
		d.model:Destroy()
		return
	end
	if s == nil or s.heat == 0 or s.car ~= nil then
		d.lostAt = d.lostAt or now
		d.humanoid:MoveTo(d.root.Position)
		if now - (d.lostAt :: number) > 12 and not PlayerPositions.canAnyoneSee(d.root.Position, 250) then
			dogs[d.model] = nil
			d.model:Destroy()
		end
		return
	end
	d.lostAt = nil
	d.humanoid:MoveTo(s.pos + s.vel * 0.25)
	local rel = s.pos - d.root.Position
	if rel.Magnitude < REACH and now >= d.biteAt then
		d.biteAt = now + BITE_EVERY
		d.model:SetAttribute("BiteAt", Workspace:GetServerTimeNow())
		HealthService:Damage(d.target, BITE, "police", nil, nil, if math.random() < 0.5 then "LeftLeg" else "RightLeg")
		HealthService:Tumble(d.target, d.root.CFrame.LookVector * 16 + Vector3.new(0, 14, 0), 5, 1.1)
	end
end

function DogService:Init()
	folder = Instance.new("Folder")
	folder.Name = "PoliceDogs"
	folder.Parent = Workspace
end

function DogService:Start()
	WeaponService:OnTarget("Dog", function(model, player, damage)
		local d = dogs[model]
		if d == nil then
			return nil
		end
		d.health -= damage
		HeatService:Crime(player, "AttackPolice", d.root.Position)
		if d.health <= 0 then
			die(d)
		end
		return "npc"
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			local now = os.clock()
			for _, d in dogs do
				local ok, err = pcall(think, d, now)
				if not ok then
					warn(`[Dog] {tostring(err)}`)
				end
			end
		end
	end)
end

return DogService
