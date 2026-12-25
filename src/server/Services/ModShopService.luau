--!strict
-- ModShopService: the working garages. Every "ModShop" part (Tools.BuildGarages) is a bay inside, behind a shutter that
-- opens by itself (GarageDoorService): drive in and stop, the shutter comes down and the mechanic goes to work. The
-- client opens the menu (ModShopController) and previews on its own screen; money and changes happen here. Your own
-- cars keep what was done to them; a stolen one keeps it as long as it lasts, or for good once it is registered.
-- Trackers come out here and nowhere else.
-- Car attribute InShop: the user id it is being worked on for. Bay attribute Busy: somebody is in there.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Garage = require(ReplicatedStorage.Shared.Logic.Garage)
local Graybox = require(ReplicatedStorage.Shared.Vehicles.Graybox)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local EconomyService = require(script.Parent.EconomyService)
local GarageService = require(script.Parent.GarageService)
local HeatService = require(script.Parent.HeatService)
local VehicleService = require(script.Parent.VehicleService)
local GarageCars = require(script.Parent.Parent.Util.GarageCars)
local Notify = require(script.Parent.Parent.Util.Notify)

local MAX_SPEED = 8
local REFUSED = { Police = true, Military = true, Traffic = true, Aircraft = true } :: { [string]: boolean }

local ModShopService = {}

type Visit = { car: Model, bay: BasePart }
local visits: { [Player]: Visit } = {}

local function bayOf(pos: Vector3): BasePart?
	for _, inst in CollectionService:GetTagged("ModShop") do
		local bay = inst :: BasePart
		if Garage.inBay(bay.CFrame:PointToObjectSpace(pos), bay.Size) then
			return bay
		end
	end
	return nil
end

local function specOf(model: Model): Vehicles.VehicleSpec
	return Vehicles[model:GetAttribute("VehicleId") :: string]
end

local function condition(car: Model): number
	return ((car:GetAttribute("Health") :: number?) or 1) / math.max(1, (car:GetAttribute("MaxHealth") :: number?) or 1)
end

local function leave(player: Player)
	local visit = visits[player]
	visits[player] = nil
	if visit then
		visit.bay:SetAttribute("Busy", nil)
	end
	if visit and visit.car.Parent then
		visit.car:SetAttribute("InShop", nil)
		VehicleService:Hold(visit.car, nil)
	end
end

local function open(player: Player)
	local car = VehicleService:DrivenBy(player)
	local root = car and car.PrimaryPart
	if car == nil or root == nil or visits[player] or GarageCars.speed(root) > MAX_SPEED then
		return
	end
	local bay = bayOf(root.Position)
	if bay == nil then
		return
	end
	for _, visit in visits do
		if visit.bay == bay then
			Notify.send(player, "This bay is taken", "bad")
			return
		end
	end
	local spec = specOf(car)
	if REFUSED[spec.class] or spec.bike or car:GetAttribute("HeistCar") ~= nil then
		Notify.send(player, "We don't touch those", "bad")
		return
	end
	if HeatService:IsSeen(player) then -- wanted is fine (a tracker is what one comes here for), watched is not
		Notify.send(player, "Not while the cops are looking", "bad")
		return
	end
	visits[player] = { car = car, bay = bay }
	bay:SetAttribute("Busy", true)
	-- Straight into the bay, nose to the door.
	local floor = bay.CFrame * CFrame.new(0, -bay.Size.Y / 2 + Graybox.rideHeight(spec), 0)
	VehicleService:Hold(car, floor)
	car:SetAttribute("InShop", player.UserId)
end

local function pay(player: Player, price: number, reason: string): boolean
	if EconomyService:Spend(player, price, reason) then
		return true
	end
	Notify.send(player, `Needs ${price}`, "bad")
	return false
end

local function buy(player: Player, kind: string, value: string)
	local visit = visits[player]
	if visit == nil or visit.car.Parent == nil or VehicleService:DrivenBy(player) ~= visit.car then
		return
	end
	local car = visit.car
	local spec = specOf(car)
	if kind == "repair" then
		local missing = 1 - condition(car)
		if
			(missing > 0.005 or car:GetAttribute("Crumple") ~= nil)
			and pay(player, CarMods.repairPrice(spec, missing), "repair")
		then
			VehicleService:Repair(car)
			Notify.send(player, "Good as new", "good")
		end
		return
	end
	if kind == "tracker" then
		if car:GetAttribute("Tracker") == true and pay(player, CarMods.trackerPrice(spec), "tracker") then
			car:SetAttribute("Tracker", nil)
			Notify.send(player, "The tracker is out. Nobody is following this one.", "good")
		end
		return
	end
	if kind == "register" then
		if car:GetAttribute("Tracker") == true then
			Notify.send(player, "Not with a tracker in it", "bad")
			return
		end
		local ok, why = GarageService:Register(player, car)
		Notify.send(
			player,
			if ok then `The {spec.displayName} is yours. It's in your phone's Garage.` else (why or "Can't do that"),
			if ok then "good" else "bad"
		)
		return
	end
	if condition(car) < 0.995 or car:GetAttribute("Crumple") ~= nil then
		Notify.send(player, "It needs fixing first", "bad")
		return
	end
	local now: any = CarMods.decode(car:GetAttribute("Mods"))
	local wanted: any = CarMods.with(now, kind, if CarMods.levels[kind] then tonumber(value) else value)
	if wanted == nil or wanted[kind] == now[kind] then
		return
	end
	if CarMods.levels[kind] and wanted[kind] ~= now[kind] + 1 then
		return -- one level after the other
	end
	if pay(player, CarMods.price(spec, kind, wanted[kind]), "mods") then
		VehicleService:SetMods(car, wanted)
		VehicleService:Hold(car, car:GetPivot()) -- the new chassis stands in the bay as well
		GarageService:SaveMods(player, car, wanted)
	end
end

function ModShopService:Init()
	Net.onServerEvent("ModOpen", open)
	Net.onServerEvent("ModBuy", buy)
	Net.onServerEvent("ModClose", leave)
	Players.PlayerRemoving:Connect(leave)
end

function ModShopService:Start()
	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, visit in visits do
				if visit.car.Parent == nil or VehicleService:DrivenBy(player) ~= visit.car then
					leave(player)
				end
			end
		end
	end)
end

return ModShopService
