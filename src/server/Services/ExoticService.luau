--!strict
-- The showroom job's car (Config/Robberies Exotic). When a robber takes the prize car, the display model is hidden and
-- a real Lambardi Aventor spawns in its place with the robber at the wheel. Driving it into the CarDelivery part pays by
-- the car's condition. A wrecked or lost car ends the job.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Robberies)
local RobberyService = require(script.Parent.RobberyService)
local VehicleService = require(script.Parent.VehicleService)
local Notify = require(script.Parent.Parent.Util.Notify)
local Zones = require(script.Parent.Parent.Util.Zones)

local CAR = "CorsoVento"
local PAY_MIN, PAY_MAX = Config.defs.Exotic.payout[1], Config.defs.Exotic.payout[2]
local DELIVERY_SPEED = 12 -- studs/s: he has to actually stop in the garage

local ExoticService = {}

local live: { [Model]: Model } = {} -- showroom -> its stolen car

local function showPrize(site: Model, shown: boolean)
	local prize = site:FindFirstChild("PrizeCar")
	if prize == nil then
		return
	end
	for _, d in prize:GetDescendants() do
		if d:IsA("BasePart") then
			local own = d:GetAttribute("ShownTransparency")
			if own == nil then
				own = d.Transparency
				d:SetAttribute("ShownTransparency", own)
			end
			d.Transparency = if shown then own :: number else 1
		end
	end
end

local function take(site: Model, player: Player)
	local prize = site:FindFirstChild("PrizeCar") :: Model?
	if prize == nil or live[site] then
		return
	end
	showPrize(site, false)
	local car = VehicleService:Spawn(CAR, prize:GetPivot(), nil, { attributes = { HeistCar = site.Name } })
	live[site] = car
	task.wait(0.15) -- the seat has to be in the world before anyone sits in it
	VehicleService:Sit(car, player)
end

local function driverOf(car: Model): Player?
	local seat = car:FindFirstChild("DriverSeat") :: Seat?
	local occupant = seat and seat.Occupant
	return if occupant then Players:GetPlayerFromCharacter(occupant.Parent) else nil
end

local function tick(pad: BasePart?)
	for site, car in live do
		local root = car.PrimaryPart
		if site:GetAttribute("State") ~= "IN_PROGRESS" then
			-- Time ran out or the job was abandoned: the car is just a stolen car now.
			live[site] = nil
			if root then
				VehicleService:MarkStolen(car)
			end
			continue
		end
		local health = (car:GetAttribute("Health") :: number?) or 0
		if root == nil or car.Parent == nil or health <= 0 then
			live[site] = nil
			Notify.all("The Lambardi Aventor is wrecked. The buyer walks.", "bad")
			if root then
				VehicleService:MarkStolen(car)
			end
			RobberyService:Abort(site, "car wrecked")
			continue
		end
		local player = driverOf(car)
		if
			pad
			and player
			and Zones.contains(pad, root.Position)
			and root.AssemblyLinearVelocity.Magnitude < DELIVERY_SPEED
		then
			local condition = health / ((car:GetAttribute("MaxHealth") :: number?) or 700)
			local pay = math.floor(PAY_MIN + (PAY_MAX - PAY_MIN) * condition * condition)
			live[site] = nil
			if RobberyService:Complete(site, "deliver", player, pay) then
				Notify.send(player, `Delivered at {math.floor(condition * 100)}% condition`, "good")
				print(`[Exotic] {player.Name} delivered the car: ${pay}`)
			end
			VehicleService:Despawn(car)
		end
	end
end

function ExoticService:Start()
	RobberyService:OnStep(function(model: Model, kind: string, player: Player)
		if kind == "car" then
			take(model, player)
		end
	end)
	for _, site in CollectionService:GetTagged("Robbery") do
		if site:GetAttribute("Kind") == "Exotic" then
			site:GetAttributeChangedSignal("State"):Connect(function()
				if site:GetAttribute("State") == "OPEN" then
					showPrize(site :: Model, true)
				end
			end)
		end
	end
	local pad = CollectionService:GetTagged("CarDelivery")[1] :: BasePart?
	task.spawn(function()
		while true do
			task.wait(0.25)
			tick(pad)
		end
	end)
end

return ExoticService
