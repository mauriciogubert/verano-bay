--!strict
-- Police dogs. From three stars a cruiser's crew lets one out: it runs the suspect down, bites the legs and pulls them
-- over. Nobody has to kill a dog: the first bullet that finds it (WeaponService target "Dog") sends it running, away from
-- whoever shot, and it is gone once nobody can see it. HeliController moves its legs.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local WeaponService = require(script.Parent.WeaponService)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local SPEED = 27
local REACH = 5
local BITE = 13
local BITE_EVERY = 2.6
local FLEE_SPEED = 34
local FLEE_LOOK = 45 -- studs it looks ahead for a way out
local FLEE_TURN = 0.5 -- seconds between looks
local FLEE_STUCK = 5 -- studs: having come less far than this since the last look, something is in the way
local FLEE_LEAST = 1.5 -- seconds it runs before it may vanish
local FLEE_MOST = 60 -- and at the latest, watched or not
local SIGHT = 250
local REST = 45 -- seconds before another dog comes for somebody who just chased one off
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
	biteAt: number,
	lostAt: number?,
	fledAt: number?, -- shot: running away since
	from: Vector3, -- what it runs from
	turnAt: number, -- when it looks for a way again
	was: Vector3?, -- where it was then
}

local DogService = {}
local dogs: { [Model]: Dog } = {}
local restUntil: { [Player]: number } = {}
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
	if n >= most or os.clock() < (restUntil[target] or 0) then
		return
	end
	local model, root, humanoid = build(at + Vector3.new(0, 2.5, 0))
	dogs[model] = {
		model = model,
		root = root,
		humanoid = humanoid,
		target = target,
		biteAt = 0,
		lostAt = nil,
		fledAt = nil,
		from = at,
		turnAt = 0,
		was = nil,
	}
end

local function remove(d: Dog)
	dogs[d.model] = nil
	d.model:Destroy()
end

-- Away from `from`, whichever way is open the farthest.
local function wayOut(d: Dog): Vector3
	local pos = d.root.Position
	local away = (pos - d.from) * Vector3.new(1, 0, 1)
	local ahead = if away.Magnitude > 0.1 then away.Unit else -d.root.CFrame.LookVector
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	params.RespectCanCollide = true
	local best, most = ahead, -math.huge
	for _, degrees in { 0, 30, -30, 60, -60, 90, -90, 130, -130, 180 } do
		local dir = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(ahead)
		local hit = Workspace:Spherecast(pos, 1.3, dir * FLEE_LOOK, params)
		local score = (if hit then hit.Distance else FLEE_LOOK) - math.abs(degrees) * 0.2
		if score > most then
			best, most = dir, score
		end
	end
	return best
end

local function flee(d: Dog, now: number)
	local since = now - (d.fledAt :: number)
	if since > FLEE_MOST or (since > FLEE_LEAST and not PlayerPositions.canAnyoneSee(d.root.Position, SIGHT)) then
		remove(d)
	elseif now >= d.turnAt then
		local pos = d.root.Position
		if d.was and (pos - d.was).Magnitude < FLEE_STUCK then
			-- Snagged on something the look ahead missed: over it, or else back and around.
			d.humanoid.Jump = true
			d.from = pos + d.root.CFrame.LookVector * 10 + d.root.CFrame.RightVector * math.random(-8, 8)
		end
		d.turnAt, d.was = now + FLEE_TURN, pos
		d.humanoid:MoveTo(pos + wayOut(d) * FLEE_LOOK)
	end
end

local function think(d: Dog, now: number)
	if d.root.Parent == nil or d.root.Position.Y < -60 then
		return remove(d)
	elseif d.fledAt then
		return flee(d, now)
	end
	local s = PoliceAIService:SuspectOf(d.target)
	if s == nil or s.heat == 0 or s.car ~= nil then
		d.lostAt = d.lostAt or now
		d.humanoid:MoveTo(d.root.Position)
		if now - (d.lostAt :: number) > 12 and not PlayerPositions.canAnyoneSee(d.root.Position, SIGHT) then
			remove(d)
		end
		return
	end
	d.lostAt = nil
	d.humanoid:MoveTo(s.pos + s.vel * 0.25)
	local rel = s.pos - d.root.Position
	if rel.Magnitude < REACH and now >= d.biteAt and not PlayerPositions.walled(d.root.Position, s.pos) then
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
	WeaponService:OnTarget("Dog", function(model, player)
		local d = dogs[model]
		if d == nil then
			return nil
		end
		local character = player.Character
		d.from = if character then character:GetPivot().Position else d.root.Position + d.root.CFrame.LookVector
		d.turnAt, d.was = 0, nil
		if d.fledAt == nil then
			d.fledAt = os.clock()
			d.humanoid.WalkSpeed = FLEE_SPEED
			restUntil[d.target] = os.clock() + REST
			HeatService:Crime(player, "AttackPolice", d.root.Position)
		end
		return "npc"
	end)
	Players.PlayerRemoving:Connect(function(player)
		restUntil[player] = nil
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
