--!strict
-- BlastService: every explosion that is not a thrown grenade. Cars that burn out (VehicleService.Burnt), helicopters that
-- come down, tank shells.
--   Explode(pos, radius, damage, by?, skip?): people and cars it can see are hurt with distance falloff and thrown about.
--   With `by` (a player) it goes through WeaponService, so crimes, hit marks and kills are theirs, and it hurts them too.
--   Clients draw it (BlastFx -> BlastController) and their own crowds are caught in it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Grenade = require(Shared.Logic.Grenade)
local Net = require(Shared.Net.Net)
local Body = require(Shared.Util.Body)
local Ragdoll = require(Shared.Util.Ragdoll)
local HealthService = require(script.Parent.HealthService)
local TrafficService = require(script.Parent.TrafficService)
local VehicleService = require(script.Parent.VehicleService)
local WeaponService = require(script.Parent.WeaponService)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)

local SEEN_FROM = 1700 -- studs: clients further away are not told
local FUSE_MIN, FUSE_MAX = 3.5, 6 -- seconds a car burns before it goes
local CAR_RADIUS, CAR_DAMAGE = 34, 520 -- nobody in the open within reach lives
local CAR_SHARE = 0.32 -- other cars take this much of it

local BlastService = {}

local rng = Random.new()

local function clear(pos: Vector3, model: Model, point: Vector3): boolean
	local hit = Workspace:Raycast(pos, point - pos)
	return hit == nil or hit.Instance:IsDescendantOf(model)
end

-- Throws whoever it knocked out, and bowls over whoever it did not.
local function throw(model: Model, pos: Vector3, near: number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	local away = (root.Position - pos) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	local velocity = away * (30 + 75 * near) + Vector3.new(0, 35 + 55 * near, 0)
	local player = Players:GetPlayerFromCharacter(model)
	task.delay(0.04, function()
		if model.Parent == nil then
			return
		end
		if Ragdoll.isLimp(model) then
			Ragdoll.fling(model, velocity, 14 + 20 * near)
		elseif player and near > 0.35 then
			HealthService:Tumble(player, velocity * 0.5, 10, 1.6)
		end
	end)
end

function BlastService:Explode(
	pos: Vector3,
	radius: number,
	damage: number,
	by: Player?,
	skip: Model?,
	carShare: number?
)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude < SEEN_FROM then
			Net.fireClient("BlastFx", player, pos, radius, player == by)
		end
	end
	local owner = if by and by.Parent == Players then by else nil
	local people: { [Model]: boolean } = {}
	local cars: { [Model]: number } = {}
	for _, part in Workspace:GetPartBoundsInRadius(pos, radius) do
		local model = part:FindFirstAncestorWhichIsA("Model")
		while model do
			if model:FindFirstChildOfClass("Humanoid") then
				people[model] = true
				break
			elseif model:GetAttribute("VehicleId") ~= nil then
				if model ~= skip then
					cars[model] = math.min(cars[model] or math.huge, (part.Position - pos).Magnitude)
				end
				break
			end
			model = model:FindFirstAncestorWhichIsA("Model")
		end
	end
	if owner then
		WeaponService:Blast(owner, pos, radius, damage, carShare)
	end
	for model in people do
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if root == nil or humanoid == nil then
			continue
		end
		local distance = (root.Position - pos).Magnitude
		local player = Players:GetPlayerFromCharacter(model)
		local hurt = Grenade.damageAt(damage, math.min(distance, radius), radius)
		if
			(owner == nil or player == owner)
			and hurt > 0
			and humanoid.Health > 0
			and clear(pos, model, root.Position)
		then
			if player then
				HealthService:Damage(player, hurt, "grenade", nil)
			else
				Body.take(model, hurt, { source = "blast" })
				if humanoid.Health <= 0 and not CollectionService:HasTag(model, "PoliceOfficer") then
					NpcRig.knockDown(model)
				end
			end
		end
		throw(model, pos, 1 - math.min(1, distance / radius))
	end
	for car, distance in cars do
		if owner == nil then
			VehicleService:Damage(
				car,
				Grenade.damageAt(damage * (carShare or 1), math.min(distance, radius), radius) * 3.2,
				"explosion",
				nil
			)
		end
		local root = car.PrimaryPart
		if root and not root.Anchored then
			local away = (root.Position - pos) * Vector3.new(1, 0, 1)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local spec = Vehicles[car:GetAttribute("VehicleId") :: string]
			local up, out, spin = Grenade.carThrow(distance, radius, if spec then spec.mass else 420)
			local owned = root:GetNetworkOwner()
			if owned then -- somebody drives it: only their client can throw it
				Net.fireClient("CarThrown", owned, car, away * out + Vector3.new(0, up, 0), spin)
				continue
			end
			root.AssemblyLinearVelocity += away * out + Vector3.new(0, up, 0)
			root.AssemblyAngularVelocity += Vector3.new(
				rng:NextNumber(-1, 1),
				rng:NextNumber(-0.6, 0.6),
				rng:NextNumber(-1, 1)
			) * spin
		end
	end
end

-- A car goes up: everybody aboard first, then the blast, and the burning shell jumps.
function BlastService:Blow(car: Model, by: Player?)
	local root = car.PrimaryPart
	if root == nil or car:GetAttribute("Wreck") == true then
		return
	end
	local aboard: { Player } = {}
	for _, inst in car:GetDescendants() do
		if (inst:IsA("Seat") or inst:IsA("VehicleSeat")) and inst.Occupant then
			local player = Players:GetPlayerFromCharacter(inst.Occupant.Parent)
			if player then
				table.insert(aboard, player)
			end
		end
	end
	for _, rig in car:GetChildren() do
		local humanoid = rig:FindFirstChildOfClass("Humanoid")
		if rig:IsA("Model") and humanoid and humanoid.Health > 0 then
			if
				CollectionService:HasTag(rig, "PoliceOfficer")
				or by == nil
				or not TrafficService:ShootOccupant(rig, by, 999, { source = "blast" })
			then
				Body.take(rig, 999, { source = "blast" })
			end
			if rig.Parent == car and not CollectionService:HasTag(rig, "PoliceOfficer") then
				NpcRig.knockDown(rig)
			end
		end
	end
	VehicleService:Eject(car)
	VehicleService:Wreck(car)
	for _, player in aboard do
		HealthService:Damage(player, 400, "grenade", if by ~= player then by else nil)
	end
	local pos = root.Position + Vector3.new(0, 3.2, 0) -- over the roof, so that the shell itself shields nobody
	root.AssemblyLinearVelocity += Vector3.new(rng:NextNumber(-10, 10), 92, rng:NextNumber(-10, 10))
	root.AssemblyAngularVelocity += Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(-2, 2), rng:NextNumber(-5, 5))
	BlastService:Explode(pos, CAR_RADIUS, CAR_DAMAGE, by, car, CAR_SHARE)
end

function BlastService:Start()
	VehicleService.Burnt:Connect(function(car: Model, by: Player?, now: boolean?)
		task.delay(if now then 0 else rng:NextNumber(FUSE_MIN, FUSE_MAX), function()
			if car.Parent and ((car:GetAttribute("Health") :: number?) or 1) <= 0 then
				BlastService:Blow(car, by)
			end
		end)
	end)
end

return BlastService
