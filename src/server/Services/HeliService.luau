--!strict
-- Police helicopters. Three stars and up (Config.Heat.response.helis): they lift off the nearest station's roof, circle
-- the suspect with a searchlight and tell everybody below where the suspect is, unless a roof hides them. At four stars
-- the gunner shoots and SWAT officers slide down ropes; at five there are two. They can be shot down (WeaponService
-- target "Heli"): the machine spins in and blows up. HeliController draws the rotors, the light and the sound.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local HeatConfig = require(Shared.Config.Heat)
local Police = require(Shared.Config.Police)
local HeatLogic = require(Shared.Logic.Heat)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local NpcShot = require(script.Parent.Parent.Util.NpcShot)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local BlastService = require(script.Parent.BlastService)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local VehicleService = require(script.Parent.VehicleService)
local WeaponService = require(script.Parent.WeaponService)

type Heli = {
	model: Model,
	root: BasePart,
	move: AlignPosition,
	turn: AlignOrientation,
	target: Player?,
	state: string, -- "rise" | "chase" | "leave" | "falling"
	pad: BasePart?,
	parked: Model?, -- the one that stood on the pad, away while this flies
	parkedIn: Instance?,
	health: number,
	angle: number,
	roof: number, -- the highest thing under where it is going
	lastReveal: number,
	nextShot: number,
	rappelAt: number,
	busyUntil: number, -- hovers while ropes are out
	crew: number,
	bornAt: number,
	fallAt: number,
	by: Player?,
}

local HeliService = {}

local helis: { [Model]: Heli } = {}
local lost: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()
local folder: Folder

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function piece(kit: string, root: BasePart, at: CFrame, model: Model, name: string?)
	local source = ReplicatedStorage.Assets.Police:FindFirstChild(kit) :: Model
	local tint = string.match(source:GetAttribute("Tints") :: string? or "", "#%x+")
	for _, part in source:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local copy = part:Clone()
		if part.Name == "paint" and tint then
			copy.Color = Color3.fromHex(tint)
		end
		copy.Anchored = false
		copy.CanCollide = false
		copy.CanTouch = false
		copy.CanQuery = part.Name == "paint"
		copy.Massless = true
		copy.CFrame = root.CFrame * at * part.CFrame
		if name then
			copy.Name = name
		end
		local weld = Instance.new("Weld")
		weld.Name = "Mount"
		weld.Part0 = root
		weld.Part1 = copy
		weld.C0 = at * part.CFrame
		weld.Parent = copy
		copy.Parent = model
	end
end

local function build(at: CFrame): (Model, BasePart, AlignPosition, AlignOrientation)
	local model = Instance.new("Model")
	model.Name = "PoliceHelicopter"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute("Target", "Heli")
	model:SetAttribute("Health", 1)
	local root = Instance.new("Part")
	root.Name = "Hull"
	root.Size = Vector3.new(7, 7, 14)
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0)
	root.CFrame = at
	root.Parent = model
	model.PrimaryPart = root
	-- The kit stands on its skids at y = 0; the hull's middle is 4.5 up.
	local ground = CFrame.new(0, -4.5, 0)
	piece("PD_Heli", root, ground, model)
	piece("PD_Rotor", root, ground * CFrame.new(0, 10.5, -0.4), model, "MainRotor")
	piece("PD_TailRotor", root, ground * CFrame.new(0.6, 8.6, 18.6), model, "TailRotor")
	local mid = Instance.new("Attachment")
	mid.Name = "Mid"
	mid.Parent = root
	local lamp = Instance.new("Attachment")
	lamp.Name = "Searchlight"
	lamp.Position = Vector3.new(0, -4, -6)
	lamp.Parent = root
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = mid
	move.MaxForce = 1e7
	move.MaxVelocity = Police.heliSpeed
	move.Responsiveness = 6
	move.Position = at.Position
	move.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = mid
	turn.MaxTorque = 1e8
	turn.Responsiveness = 5
	turn.CFrame = at.Rotation
	turn.Parent = root
	model.Parent = folder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "PoliceHeli")
	return model, root, move, turn
end

local function padFor(pos: Vector3): BasePart?
	local best: BasePart?, near = nil, math.huge
	for _, inst in CollectionService:GetTagged("PoliceHelipad") do
		local pad = inst :: BasePart
		local free = true
		for _, h in helis do
			if h.pad == pad then
				free = false
			end
		end
		local d = flat(pad.Position - pos).Magnitude
		if free and d < near then
			best, near = pad, d
		end
	end
	return best
end

local function launch(player: Player, pos: Vector3)
	local pad = padFor(pos)
	if pad == nil then
		return
	end
	local parked: Model? = nil
	local stations = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Police")
	for _, station in if stations then stations:GetChildren() else {} do
		local inst = station:FindFirstChild("ParkedHeli")
		if inst and inst:IsA("Model") and inst:GetAttribute("Station") == pad:GetAttribute("Station") then
			parked = inst
		end
	end
	local at = if parked then parked:GetPivot() * CFrame.new(0, 4.7, 0) else pad.CFrame * CFrame.new(0, 5, 0)
	local parkedIn = if parked then parked.Parent else nil
	if parked then
		parked.Parent = nil
	end
	local model, root, move, turn = build(at)
	helis[model] = {
		model = model,
		root = root,
		move = move,
		turn = turn,
		target = player,
		state = "rise",
		pad = pad,
		parked = parked,
		parkedIn = parkedIn,
		health = Police.heliHealth,
		angle = rng:NextNumber(0, math.pi * 2),
		roof = 0,
		lastReveal = 0,
		nextShot = 0,
		rappelAt = os.clock() + 8,
		busyUntil = 0,
		crew = 4,
		bornAt = os.clock(),
		fallAt = 0,
		by = nil,
	}
	model:SetAttribute("TargetUserId", player.UserId)
	print(`[Police] helicopter from {pad:GetAttribute("Station")} for {player.Name}`)
end

local function remove(h: Heli)
	helis[h.model] = nil
	h.model:Destroy()
	local parked = h.parked
	if parked and h.parkedIn then
		-- The station has another one ready once nobody would see it appear.
		task.spawn(function()
			task.wait(if h.state == "falling" then 60 else 0)
			local pos = parked:GetPivot().Position
			local tries = 0
			while h.state == "falling" and tries < 40 and PlayerPositions.nearestDistance(pos) < 250 do
				tries += 1
				task.wait(5)
			end
			parked.Parent = h.parkedIn
		end)
	end
end

-- Ropes --------------------------------------------------------------------------------------------

local function rappel(h: Heli, player: Player, side: number)
	local rig = PoliceAIService:BuildOfficer("swat")
	if rig == nil then
		return
	end
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or helis[h.model] == nil or h.state ~= "chase" or player.Parent ~= Players then
		rig:Destroy()
		return
	end
	local door = h.root.CFrame:PointToWorldSpace(Vector3.new(side * 4.6, -1, 0))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, rig }
	local hit = Workspace:Raycast(door, Vector3.new(0, -170, 0), params)
	if hit == nil then
		rig:Destroy()
		return
	end
	root.Anchored = true
	NpcRig.setAnim(rig, "handsUp") -- both hands on the rope
	local facing = h.root.CFrame.Rotation
	rig:PivotTo(CFrame.new(door) * facing)
	rig.Parent = folder
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(side * 4.6, 2, 0)
	top.Parent = h.root
	local foot = Instance.new("Attachment")
	foot.WorldPosition = hit.Position + Vector3.new(0, 0.2, 0)
	foot.Parent = Workspace.Terrain
	foot.WorldPosition = hit.Position + Vector3.new(0, 0.2, 0)
	local rope = Instance.new("Beam")
	rope.Name = "Rope"
	rope.Attachment0, rope.Attachment1 = top, foot
	rope.Width0, rope.Width1 = 0.22, 0.22
	rope.FaceCamera = true
	rope.Color = ColorSequence.new(Color3.fromRGB(24, 24, 26))
	rope.Transparency = NumberSequence.new(0)
	rope.LightInfluence = 1
	rope.Parent = h.root
	local seconds = math.clamp(hit.Distance / 32, 0.8, 4)
	local down = TweenService:Create(root, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
		CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0)) * facing,
	})
	down:Play()
	task.wait(seconds)
	NpcRig.setAnim(rig, "")
	top:Destroy()
	foot:Destroy()
	rope:Destroy()
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if rig.Parent and humanoid and humanoid.Health > 0 then
		PoliceAIService:AddOfficer(rig, player, "swat")
	else
		root.Anchored = false
		NpcRig.knockDown(rig)
	end
end

-- Flying ----------------------------------------------------------------------------------------------

local function steer(h: Heli, goal: Vector3, face: Vector3)
	h.move.Position = goal
	local v = h.root.AssemblyLinearVelocity
	local look = flat(face)
	look = if look.Magnitude > 1 then look.Unit else flat(h.root.CFrame.LookVector).Unit
	local rel = CFrame.lookAt(Vector3.zero, look):VectorToObjectSpace(v)
	-- Nose down to go forward, over on its side to go sideways.
	h.turn.CFrame = CFrame.lookAt(Vector3.zero, look)
		* CFrame.Angles(math.rad(math.clamp(rel.Z * 0.16, -16, 12)), 0, math.rad(math.clamp(-rel.X * 0.16, -16, 16)))
end

local function roofUnder(_h: Heli, at: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local hit = Workspace:Raycast(Vector3.new(at.X, 620, at.Z), Vector3.new(0, -640, 0), params)
	return if hit then hit.Position.Y else 0
end

local function fire(h: Heli, s: any, level: number, now: number)
	if now < h.nextShot then
		return
	end
	local from = h.root.CFrame:PointToWorldSpace(Vector3.new(4, -1.5, -2))
	if (s.pos - from).Magnitude > 190 or not PlayerPositions.hasSight(from, s.pos) then
		return
	end
	h.nextShot = now + (if level >= 5 then 0.55 else 1) * rng:NextNumber(0.8, 1.3)
	local moving = flat(s.vel).Magnitude > 20
	local hit = rng:NextNumber() < (if moving then 0.14 else 0.24)
	NpcShot.show(from, s.pos, hit, "heavy")
	if hit and h.target then
		if s.car then
			VehicleService:Damage(s.car, 34, "helicopter")
		else
			HealthService:Damage(h.target, 13, "police", nil)
		end
	end
end

local function think(h: Heli, now: number)
	local player = h.target
	local s = if player then PoliceAIService:SuspectOf(player) else nil
	local response = if s then HeatLogic.response(s.heat) else nil
	if h.state == "rise" then
		local up = (h.pad :: BasePart).Position + Vector3.new(0, 60, 0)
		steer(h, up, if s then s.pos - h.root.Position else h.root.CFrame.LookVector)
		h.move.MaxVelocity = 26
		if h.root.Position.Y > up.Y - 14 then
			h.state = "chase"
			h.move.MaxVelocity = Police.heliSpeed
		end
		return
	end
	if h.state == "chase" then
		if s == nil or response == nil or response.helis == 0 or player == nil then
			h.state = "leave"
			h.model:SetAttribute("TargetUserId", nil)
			return
		end
		if now < h.busyUntil then
			steer(h, h.move.Position, s.pos - h.root.Position)
		else
			h.angle += 0.055
			local ahead = s.pos + flat(s.vel) * 1.1
			local goal = ahead + Vector3.new(math.cos(h.angle), 0, math.sin(h.angle)) * Police.heliOrbit
			h.roof =
				math.max(roofUnder(h, goal), roofUnder(h, h.root.Position + flat(h.root.AssemblyLinearVelocity) * 0.9))
			steer(
				h,
				Vector3.new(goal.X, math.max(s.pos.Y + Police.heliHeight, h.roof + 28), goal.Z),
				s.pos - h.root.Position
			)
		end
		if s.heat >= 4 then
			fire(h, s, s.heat, now)
		end
		-- Ropes: only over open ground on the suspect's own level, and while the suspect is on foot.
		if
			response.rappel
			and s.car == nil
			and h.crew > 0
			and now > h.rappelAt
			and flat(h.root.Position - s.pos).Magnitude < 85
		then
			local below = roofUnder(h, h.root.Position)
			if math.abs(below - (s.pos.Y - 3)) < 14 and h.root.AssemblyLinearVelocity.Magnitude < 40 then
				h.crew -= 2
				h.rappelAt = now + Police.rappelEvery
				h.busyUntil = now + 7
				h.move.Position = Vector3.new(h.root.Position.X, below + 46, h.root.Position.Z)
				for _, side in { -1, 1 } do
					task.delay(1.6 + (side + 1) * 0.3, function()
						rappel(h, player, side)
					end)
				end
			end
		end
		return
	end
	if h.state == "leave" then
		local pad = h.pad :: BasePart
		local over = flat(pad.Position - h.root.Position)
		if over.Magnitude > 12 then
			local high =
				math.max(pad.Position.Y + 60, roofUnder(h, h.root.Position + flat(h.root.AssemblyLinearVelocity)) + 28)
			steer(h, Vector3.new(pad.Position.X, high, pad.Position.Z), over)
		else
			h.move.MaxVelocity = 22
			steer(h, pad.Position + Vector3.new(0, 4.6, 0), pad.CFrame.LookVector)
			if h.root.Position.Y < pad.Position.Y + 6.5 then
				remove(h)
				return
			end
		end
		if now - h.bornAt > 20 and PlayerPositions.nearestDistance(h.root.Position) > 1100 then
			remove(h)
		end
	end
end

-- Shot down -------------------------------------------------------------------------------------------------

local function shootDown(h: Heli, by: Player?)
	if h.state == "falling" then
		return
	end
	h.state = "falling"
	h.fallAt = os.clock()
	h.by = by
	h.model:SetAttribute("Health", 0)
	h.model:SetAttribute("TargetUserId", nil)
	local v = h.root.AssemblyLinearVelocity
	h.move:Destroy()
	h.turn:Destroy()
	h.root.CanCollide = true
	h.root.AssemblyLinearVelocity = v * 0.7 + Vector3.new(0, 12, 0)
	h.root.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-0.6, 0.6), 5.5, rng:NextNumber(-0.6, 0.6))
	local lift = Instance.new("VectorForce") -- it comes down slower than a stone, turning all the way
	lift.Attachment0 = h.root:FindFirstChild("Mid") :: Attachment
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.Force = Vector3.new(0, h.root.AssemblyMass * Workspace.Gravity * 0.72, 0)
	lift.Parent = h.root
	if h.target then
		lost[h.target] = os.clock()
	end
	if by then
		HeatService:Crime(by, "DestroyHelicopter", h.root.Position)
	end
end

local function falling(h: Heli, now: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { h.model }
	local v = h.root.AssemblyLinearVelocity
	local near = Workspace:Raycast(h.root.Position, Vector3.new(0, -7, 0), params)
		or (if flat(v).Magnitude > 4 then Workspace:Raycast(h.root.Position, flat(v).Unit * 10, params) else nil)
	if now - h.fallAt < 0.4 or (near == nil and now - h.fallAt < 9) then
		return
	end
	local pos = h.root.Position
	remove(h)
	BlastService:Explode(pos - Vector3.new(0, 2, 0), 34, 190, h.by)
end

local function count(player: Player): number
	local n = 0
	for _, h in helis do
		if h.target == player and (h.state == "rise" or h.state == "chase") then
			n += 1
		end
	end
	return n
end

function HeliService:Count(): number
	local n = 0
	for _ in helis do
		n += 1
	end
	return n
end

function HeliService:Debug(): { any }
	local list = {}
	for _, h in helis do
		table.insert(list, { state = h.state, pos = h.root.Position, health = h.health, crew = h.crew })
	end
	return list
end

function HeliService:DebugShootDown(by: Player?)
	for _, h in helis do
		shootDown(h, by)
	end
end

function HeliService:Init()
	folder = Instance.new("Folder")
	folder.Name = "PoliceAir"
	folder.Parent = Workspace
end

function HeliService:Start()
	WeaponService:OnTarget("Heli", function(model, player, damage, _pos, hit)
		local h = helis[model]
		if h == nil then
			return nil
		end
		h.health -= damage * (if hit.source == "blast" then 4 else 1)
		HeatService:Crime(player, "AttackPolice", h.root.Position)
		if h.health <= 0 then
			shootDown(h, player)
		else
			model:SetAttribute("Health", h.health / Police.heliHealth)
		end
		return "vehicle"
	end)
	PoliceAIService:AddSight(function(player, pos)
		local now = os.clock()
		for _, h in helis do
			if
				h.target == player
				and h.state == "chase"
				and flat(h.root.Position - pos).Magnitude <= Police.heliSightRadius
			then
				if
					now - h.lastReveal >= HeatConfig.heliRevealSeconds
					and PlayerPositions.hasSight(h.root.Position - Vector3.new(0, 5, 0), pos)
				then
					h.lastReveal = now
					return true
				end
			end
		end
		return false
	end)
	local clock, slow = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		slow += dt
		if clock < 0.1 then
			return
		end
		clock = 0
		local now = os.clock()
		for _, h in helis do
			if h.root.Parent == nil then
				helis[h.model] = nil
			elseif h.state == "falling" then
				falling(h, now)
			else
				think(h, now)
			end
		end
		if slow >= 2 then
			slow = 0
			for _, w in HeatService:GetWanted() do
				local response = HeatLogic.response(w.level)
				local s = PoliceAIService:SuspectOf(w.player)
				if response and s and count(w.player) < response.helis and now - (lost[w.player] or 0) > 25 then
					launch(w.player, s.pos)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, h in helis do
			if h.target == player then
				h.target = nil
			end
		end
	end)
end

return HeliService
