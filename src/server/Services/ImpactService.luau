--!strict
-- ImpactService: what speed does to people (numbers in Logic/Impact).
--   Falls: landing hard hurts, landing very hard downs you and the body bounces. Water is soft.
--   Cars: a player on foot who is hit takes damage and goes over the hood; one who is still alive gets back up. The
--     driver answers for it. Guards and officers on foot are hit the same way (PedestrianService does its own people).
--   Crashes hurt nobody who is sitting in the car.
-- The server watches the characters it already sees, so nothing here trusts a client's word.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Body = require(ReplicatedStorage.Shared.Util.Body)
local Impact = require(ReplicatedStorage.Shared.Logic.Impact)
local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local GuardService = require(script.Parent.GuardService)
local VehicleService = require(script.Parent.VehicleService)
local WitnessService = require(script.Parent.WitnessService)

local TICK = 0.05
local HIT_AGAIN = 1.2 -- seconds before the same person can be hit by a car again
local TUMBLE_SECONDS = 2.4

type Track = {
	root: BasePart,
	fall: number, -- fastest downward speed of this fall
	fallAt: number,
	at: Vector3,
	seatedAt: number,
	hitAt: number,
}

local ImpactService = {}

local tracks: { [Player]: Track } = {}
local rigHitAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function inWater(pos: Vector3): boolean
	local corner = Vector3.new(math.floor(pos.X / 4) * 4, math.floor((pos.Y - 3) / 4) * 4, math.floor(pos.Z / 4) * 4)
	local ok, materials = pcall(function()
		return Workspace.Terrain:ReadVoxels(Region3.new(corner, corner + Vector3.new(4, 4, 4)), 4)
	end)
	return ok and (materials :: any)[1][1][1] == Enum.Material.Water
end

-- Hurts, and throws: all the way if it downed them, over and up again if it was hard.
local function strike(
	player: Player,
	damage: number,
	source: string,
	by: Player?,
	velocity: Vector3,
	spin: number,
	tumble: boolean
)
	local character = player.Character
	if character == nil or HealthService:IsDowned(player) then
		return
	end
	local dealt = HealthService:Damage(player, damage, source, by)
	if HealthService:IsDowned(player) then
		Ragdoll.fling(character, velocity, spin)
	elseif tumble and (dealt > 0 or by == nil) then
		HealthService:Tumble(player, velocity, spin, TUMBLE_SECONDS)
	end
end

local function watchFalls(now: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character == nil or root == nil or humanoid == nil then
			tracks[player] = nil
			continue
		end
		local t = tracks[player]
		if t == nil or t.root ~= root then
			t = { root = root, fall = 0, fallAt = 0, at = root.Position, seatedAt = 0, hitAt = 0 }
			tracks[player] = t
		end
		local pos, v = root.Position, root.AssemblyLinearVelocity
		if humanoid.SeatPart then
			t.seatedAt = now
		end
		if humanoid.SeatPart or root.Anchored or Ragdoll.isLimp(character) or player:GetAttribute("Jailed") == true then
			t.fall = 0
		elseif v.Y < -20 then
			t.fall, t.fallAt = math.max(t.fall, -v.Y), now
		elseif t.fall > 0 then
			-- Stopped falling. Not by being moved somewhere else, and not in the water.
			local speed = t.fall
			t.fall = 0
			local damage = Impact.fall(speed)
			if
				damage > 0
				and now - t.fallAt < 0.5
				and (pos - t.at).Magnitude < speed * TICK * 4 + 12
				and not inWater(pos)
			then
				local along = Vector3.new(v.X, 0, v.Z)
				strike(player, damage, "fall", nil, along + Vector3.new(0, speed * 0.3, 0), speed * 0.12, damage > 55)
				print(`[Impact] {player.Name} landed at {math.round(speed)} studs/s: {math.round(damage)} damage`)
			end
		end
		t.at = pos
	end
end

-- Whether `pos` is inside the car's body (plus a stud) and the car is moving at it.
local function hits(car: Model, root: BasePart, pos: Vector3): boolean
	local hull = car:FindFirstChild("Hull") :: BasePart?
	local size = if hull then hull.Size else car:GetExtentsSize()
	local at = root.CFrame:PointToObjectSpace(pos)
	local rel = pos - root.Position
	return math.abs(at.X) < size.X / 2 + 1.1
		and math.abs(at.Z) < size.Z / 2 + 1.4
		and math.abs(at.Y) < size.Y + 2
		and root.AssemblyLinearVelocity:Dot(Vector3.new(rel.X, 0, rel.Z)) > 0
end

local function driverOf(car: Model): Player?
	local seat = car:FindFirstChild("DriverSeat", true)
	local occupant = seat and (seat:IsA("VehicleSeat") or seat:IsA("Seat")) and seat.Occupant
	return if occupant then Players:GetPlayerFromCharacter(occupant.Parent) else nil
end

local function thrown(root: BasePart): (Vector3, number)
	local v = root.AssemblyLinearVelocity
	local l = Impact.carLaunch(v.Magnitude)
	return v.Unit * l.along + Vector3.new(0, l.up, 0), l.spin
end

local function hitRig(rig: Model, driver: Player, root: BasePart, now: number)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 or now - (rigHitAt[rig] or 0) < HIT_AGAIN then
		return
	end
	rigHitAt[rig] = now
	local damage = Impact.car(root.AssemblyLinearVelocity.Magnitude)
	local velocity, spin = thrown(root)
	if CollectionService:HasTag(rig, "PoliceOfficer") then
		if driver:GetAttribute("Police") == true then
			return
		end
		Body.take(rig, damage, { source = "car" })
		HeatService:Crime(driver, if humanoid.Health <= 0 then "KnockdownPolice" else "AttackPolice", root.Position)
	else
		GuardService:Shoot(rig, driver, damage)
	end
	task.delay(0.04, function()
		if rig.Parent and Ragdoll.isLimp(rig) then
			Ragdoll.fling(rig, velocity, spin)
		end
	end)
end

local function watchCars(now: number)
	local people: { { player: Player, root: BasePart, track: Track } } = {}
	for player, t in tracks do
		local humanoid = t.root.Parent and t.root.Parent:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.SeatPart == nil and now - t.seatedAt > 1.5 and now - t.hitAt > HIT_AGAIN then
			table.insert(people, { player = player, root = t.root, track = t })
		end
	end
	local rigs: { Model }? = nil
	for _, car in VehicleService:GetCars() do
		local root = car.PrimaryPart
		if root == nil or root.AssemblyLinearVelocity.Magnitude < Impact.CAR_MIN then
			continue
		end
		local speed = root.AssemblyLinearVelocity.Magnitude
		local driver = driverOf(car)
		for _, p in people do
			if p.player ~= driver and now - p.track.hitAt > HIT_AGAIN and hits(car, root, p.root.Position) then
				p.track.hitAt = now
				local velocity, spin = thrown(root)
				strike(p.player, Impact.car(speed), "car", driver, velocity, spin, speed > Impact.TUMBLE)
				if driver and driver:GetAttribute("Passive") ~= true then
					WitnessService:Report(driver, "HitPedestrian", p.root.Position)
				end
			end
		end
		if driver and speed > Impact.TUMBLE then
			if rigs == nil then
				rigs = {}
				for _, tag in { "PoliceOfficer", "HeistGuard" } do
					for _, rig in CollectionService:GetTagged(tag) do
						if
							rig:IsA("Model")
							and rig:IsDescendantOf(Workspace)
							and not rig:FindFirstChild("NpcSeatWeld", true)
						then
							table.insert(rigs :: any, rig)
						end
					end
				end
			end
			for _, rig in rigs :: any do
				local at = rig:FindFirstChild("HumanoidRootPart")
				if at and hits(car, root, at.Position) then
					hitRig(rig, driver, root, now)
				end
			end
		end
	end
end

function ImpactService:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < TICK then
			return
		end
		acc = 0
		local now = os.clock()
		watchFalls(now)
		watchCars(now)
	end)
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
end

return ImpactService
