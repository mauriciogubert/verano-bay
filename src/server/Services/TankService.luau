--!strict
-- The tank's gun, for whoever drives it. The turret's angles are attributes on the car (TurretYaw, TurretPitch: radians
-- from the hull); TankController turns the mesh. A shell is a ray and a delay: it bursts where it lands (BlastService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Graybox = require(Shared.Vehicles.Graybox)
local Net = require(Shared.Net.Net)
local BlastService = require(script.Parent.BlastService)

local RELOAD = 3.2
local SPEED = 480
local RANGE = 900
local RADIUS, DAMAGE = 24, 190
local PIVOT = Vector3.new(0, 6.4, 1) -- above the ground, where the barrel's line crosses the turret's axis
local BARREL = 20

local TankService = {}
local firedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()

local function tankOf(player: Player): Model?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local car = if seat and seat.Name == "DriverSeat" then seat.Parent else nil
	local spec = car and Vehicles[(car:GetAttribute("VehicleId") :: string?) or ""]
	return if car and car:IsA("Model") and spec and spec.tracks then car else nil
end

local function shoot(car: Model, by: Player?)
	local root = car.PrimaryPart
	if root == nil or car:GetAttribute("Wreck") == true then
		return
	end
	local now = os.clock()
	if now - (firedAt[car] or -99) < RELOAD then
		return
	end
	firedAt[car] = now
	local spec = Vehicles[car:GetAttribute("VehicleId") :: string]
	local yaw = car:GetAttribute("TurretYaw") :: number? or 0
	local pitch = car:GetAttribute("TurretPitch") :: number? or 0
	local pivot = root.CFrame * CFrame.new(PIVOT - Vector3.new(0, Graybox.rideHeight(spec), 0))
	local aim = pivot * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	local from = aim * Vector3.new(0, 0, -BARREL)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car }
	local hit = Workspace:Raycast(from, aim.LookVector * RANGE, params)
	local to = if hit then hit.Position else from + aim.LookVector * RANGE
	local seconds = (to - from).Magnitude / SPEED
	car:SetAttribute("FiredAt", Workspace:GetServerTimeNow())
	if not root.Anchored then
		root.AssemblyLinearVelocity -= aim.LookVector * Vector3.new(9, 0, 9)
	end
	for _, player in Players:GetPlayers() do
		Net.fireClient("ShellFx", player, from, to, seconds)
	end
	if hit then
		task.delay(seconds, function()
			BlastService:Explode(to + hit.Normal * 1.5, RADIUS, DAMAGE, by, car)
		end)
	end
end

-- The army's gunner: turns the turret, and fires once it is round.
function TankService:AimAt(car: Model, pos: Vector3, vel: Vector3)
	local root = car.PrimaryPart
	if root == nil then
		return
	end
	local rel =
		root.CFrame:PointToObjectSpace(pos + vel * 0.35 + Vector3.new(rng:NextNumber(-7, 7), -2, rng:NextNumber(-7, 7)))
	local spec = Vehicles[car:GetAttribute("VehicleId") :: string]
	rel -= PIVOT - Vector3.new(0, Graybox.rideHeight(spec), 0)
	car:SetAttribute("TurretYaw", math.atan2(-rel.X, -rel.Z))
	car:SetAttribute("TurretPitch", math.clamp(math.atan2(rel.Y, math.sqrt(rel.X ^ 2 + rel.Z ^ 2)), -0.2, 0.6))
	task.delay(1.3, function()
		if car.Parent then
			shoot(car, nil)
		end
	end)
end

function TankService:Start()
	Net.onServerEvent("TankAim", function(player: Player, yaw: number, pitch: number)
		local car = tankOf(player)
		if car then
			car:SetAttribute("TurretYaw", math.round(yaw * 100) / 100)
			car:SetAttribute("TurretPitch", math.round(math.clamp(pitch, -0.2, 0.6) * 100) / 100)
		end
	end)
	Net.onServerEvent("TankFire", function(player: Player)
		local car = tankOf(player)
		if car and player:GetAttribute("Passive") ~= true and player:GetAttribute("Jailed") ~= true then
			shoot(car, player)
		end
	end)
end

return TankService
