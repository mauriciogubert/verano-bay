--!strict
-- GarageService (GAME_PROMPT 7.1, 7.8): owned cars, the Bayview Motors dealership and
-- duffel bag tiers.
--   * Garage: the player attribute Garage is a JSON list of {guid, modelId}, set on
--     load and after every change; the phone's Garage tab reads it. SpawnCar(guid)
--     puts that car on the nearest road within 400 studs, with a garage around (one personal car at a time,
--     10 s apart, not while jailed, downed or on duty). Its doors start locked for everybody
--     but the owner and their crew (LockService). A stolen car can be registered at a garage (Register).
--   * Dealership: the DealerCounter prompt opens the dealer panel (DealerOpen);
--     BuyCar(id) needs the player within 40 studs of the counter, the cash
--     and a free garage slot, and only sells each model once.
--   * Bag tiers: BuyBagTier (a row of the gun shop's panel) near its counter buys the next tier at Config/Economy.bagTierPrices.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BagConfig = require(ReplicatedStorage.Shared.Config.Bag)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local PhoneConfig = require(ReplicatedStorage.Shared.Config.Phone)
local PhoneLogic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local BagService = require(script.Parent.BagService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local VehicleService = require(script.Parent.VehicleService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local RoadSpot = require(script.Parent.Parent.Util.RoadSpot)

local SPAWN_RANGE = 400
local COUNTER_RANGE = 40

local GarageService = {}

local active: { [Player]: Model } = {}
local lastSpawn: { [Player]: number } = {}

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearTag(player: Player, tag: string, range: number): boolean
	local root = rootOf(player)
	if root == nil then
		return false
	end
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and (part.Position - root.Position).Magnitude <= range then
			return true
		end
	end
	return false
end

local function publish(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local list = {}
	for guid, car in data.ownedCars do
		local mods = CarMods.clean(car.mods)
		table.insert(list, {
			guid = guid,
			modelId = car.modelId,
			paint = if mods.paint ~= "Stock" then mods.paint else nil,
			impound = if car.impound then true else nil,
		})
	end
	table.sort(list, function(a, b)
		return a.modelId < b.modelId
	end)
	player:SetAttribute("Garage", HttpService:JSONEncode(list))
	player:SetAttribute("GarageRoom", GarageService:Capacity(player))
	local owned = {}
	for id in data.properties do
		table.insert(owned, id)
	end
	player:SetAttribute("Properties", table.concat(owned, ","))
end

-- How many cars fit in what the player has.
function GarageService:Capacity(player: Player): number
	local data = DataService:GetData(player)
	if data == nil then
		return 0
	end
	-- Garages grew with the car list; older saves still hold the small number.
	return PhoneLogic.capacity(math.max(data.garageSlots, Economy.startingGarageSlots), data.properties)
end

function GarageService:Publish(player: Player)
	publish(player)
end

local function despawn(player: Player)
	local model = active[player]
	active[player] = nil
	if model and model.Parent then
		VehicleService:Despawn(model)
	end
end

-- Whether somebody could walk down and bring a car up: any garage, safehouse or dealer close by, or a property.
local function byGarage(player: Player): boolean
	local range = PhoneConfig.freeRange
	if
		nearTag(player, "ModShop", range)
		or nearTag(player, "SafehouseZone", range)
		or nearTag(player, "DealerCounter", range)
	then
		return true
	end
	local data, root = DataService:GetData(player), rootOf(player)
	for id in if data then data.properties else {} do
		local p = PhoneLogic.property(id)
		if p and root and (p.at - root.Position).Magnitude <= PhoneConfig.ownRange then
			return true
		end
	end
	return false
end

-- The car itself, standing (or, with `ai`, being driven) at cf. It is the player's one personal car from now on.
function GarageService:Place(player: Player, guid: string, cf: CFrame, ai: any?): Model?
	local data = DataService:GetData(player)
	local car = data and data.ownedCars[guid]
	if car == nil or Vehicles[car.modelId] == nil then
		return nil
	end
	despawn(player)
	lastSpawn[player] = os.clock()
	local model = VehicleService:Spawn(car.modelId, cf, ai, {
		attributes = { OwnerUserId = player.UserId, CarGuid = guid, PersonalCar = true },
		mods = CarMods.clean(car.mods),
		color = if type(car.color) == "string" then Color3.fromHex(car.color) else nil,
	})
	VehicleService:SetLock(model, "owner", player)
	active[player] = model
	model.Destroying:Connect(function()
		if active[player] == model then
			active[player] = nil
		end
	end)
	return model
end

-- The personal car that is out, if any.
function GarageService:Active(player: Player): Model?
	local model = active[player]
	return if model and model.Parent then model else nil
end

-- The police keep the car that is out (ArrestService). Tow Bros can get it back.
function GarageService:Impound(player: Player)
	local data, model = DataService:GetData(player), GarageService:Active(player)
	local guid = if model then model:GetAttribute("CarGuid") else nil
	local car = if data and type(guid) == "string" then data.ownedCars[guid] else nil
	if car == nil then
		return
	end
	car.impound = true
	despawn(player)
	publish(player)
	Notify.send(player, "Your car went to the police impound. Tow Bros can get it out.", "bad")
end

function GarageService:SpawnCar(player: Player, guid: string): (boolean, string?)
	local data = DataService:GetData(player)
	local car = data and data.ownedCars[guid]
	if data == nil or car == nil then
		return false, "You don't own that car"
	end
	if player:GetAttribute("Jailed") == true or player:GetAttribute("Downed") == true then
		return false, "Not now"
	end
	if player:GetAttribute("Police") == true then
		return false, "On duty: spawn a cruiser instead"
	end
	if car.impound then
		return false, "The police have it. Tow Bros can get it out"
	end
	if not byGarage(player) then
		return false, "No garage around here. Tow Bros can bring it"
	end
	local left = Economy.carSpawnCooldown - (os.clock() - (lastSpawn[player] or -math.huge))
	if left > 0 then
		return false, `Wait {math.ceil(left)} s`
	end
	local root = rootOf(player)
	local cf = root and RoadSpot.near(root.Position, SPAWN_RANGE)
	if cf == nil then
		return false, "Get closer to a road"
	end
	if Vehicles[car.modelId] == nil then
		return false, "Unknown car"
	end
	local model = GarageService:Place(player, guid, cf)
	if model == nil then
		return false, "Unknown car"
	end
	VehicleService:Sit(model, player)
	return true, nil
end

function GarageService:BuyCar(player: Player, id: string): (boolean, string?)
	local spec = Vehicles[id]
	if spec == nil or spec.price <= 0 or spec.class == "Police" or spec.class == "Traffic" then
		return false, "Not for sale"
	end
	if not nearTag(player, "DealerCounter", COUNTER_RANGE) then
		return false, "Visit Bayview Motors"
	end
	local data = DataService:GetData(player)
	if data == nil then
		return false, "Not loaded"
	end
	local count = 0
	for _, car in data.ownedCars do
		count += 1
		if car.modelId == id then
			return false, "You already own one"
		end
	end
	if count >= GarageService:Capacity(player) then
		return false, "Your garages are full. Verano Realty has more"
	end
	if not EconomyService:Spend(player, spec.price, "car") then
		return false, `Needs ${spec.price}`
	end
	data.ownedCars[HttpService:GenerateGUID(false)] = {
		modelId = id,
		paint = "White",
		wheels = "Stock",
		upgrades = { engine = 0, brakes = 0, tires = 0, armor = 0 },
		paid = spec.price,
	}
	publish(player)
	Analytics.count(player, "CarBought", id)
	print(`[Garage] {player.Name} bought {id} for ${spec.price}`)
	return true, nil
end

local function hasRoom(player: Player, data: any): boolean
	local count = 0
	for _ in data.ownedCars do
		count += 1
	end
	return count < GarageService:Capacity(player)
end

-- Papers for a stolen car: from now on it is one of the player's own. The garage takes the money.
function GarageService:Register(player: Player, model: Model): (boolean, string?)
	local data = DataService:GetData(player)
	local id = model:GetAttribute("VehicleId")
	if data == nil or type(id) ~= "string" or Vehicles[id] == nil then
		return false, "Not loaded"
	end
	if model:GetAttribute("PersonalCar") == true or model:GetAttribute("OwnerUserId") ~= nil then
		return false, "This car has an owner"
	end
	if not hasRoom(player, data) then
		return false, "Your garage is full"
	end
	local price = CarMods.registerPrice(Vehicles[id])
	if not EconomyService:Spend(player, price, "register") then
		return false, `Needs ${price}`
	end
	local guid = HttpService:GenerateGUID(false)
	data.ownedCars[guid] = {
		modelId = id,
		paint = "White",
		wheels = "Stock",
		upgrades = { engine = 0, brakes = 0, tires = 0, armor = 0 },
		mods = CarMods.decode(model:GetAttribute("Mods")),
		paid = price,
	}
	local skin = model:FindFirstChild("Skin")
	local paint = skin and skin:FindFirstChild("Paint")
	if paint and paint:IsA("BasePart") then
		data.ownedCars[guid].color = paint.Color:ToHex() -- the colour it came in, for "Factory" paint
	end
	if active[player] and active[player] ~= model then
		despawn(player)
	end
	active[player] = model
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("CarGuid", guid)
	model:SetAttribute("PersonalCar", true)
	model.Destroying:Connect(function()
		if active[player] == model then
			active[player] = nil
		end
	end)
	VehicleService:MarkOwned(model)
	publish(player)
	Analytics.count(player, "CarRegistered", id)
	return true, nil
end

-- What the player once paid for this car of theirs (nil in old saves), and whether it is theirs at all.
function GarageService:Paid(player: Player, model: Model): (boolean, number?)
	local data = DataService:GetData(player)
	local guid = model:GetAttribute("CarGuid")
	local car = if data and type(guid) == "string" then data.ownedCars[guid] else nil
	if car == nil or model:GetAttribute("OwnerUserId") ~= player.UserId then
		return false, nil
	end
	return true, car.paid
end

-- Sold: the car is out of the player's garage for good. The caller pays and takes the model away. False when it is not
-- theirs (any more), so nothing is paid twice.
function GarageService:Forget(player: Player, model: Model): boolean
	local data = DataService:GetData(player)
	if data == nil or not GarageService:Paid(player, model) then
		return false
	end
	data.ownedCars[model:GetAttribute("CarGuid") :: string] = nil
	if active[player] == model then
		active[player] = nil
	end
	model:SetAttribute("CarGuid", nil)
	publish(player)
	return true
end

-- What a garage did to one of the player's cars.
function GarageService:SaveMods(player: Player, model: Model, mods: CarMods.Mods)
	local data = DataService:GetData(player)
	local guid = model:GetAttribute("CarGuid")
	local car = if data and type(guid) == "string" then data.ownedCars[guid] else nil
	if car and model:GetAttribute("OwnerUserId") == player.UserId then
		car.mods = mods
		publish(player)
	end
end

function GarageService:BuyBagTier(player: Player): (boolean, string?)
	if not nearTag(player, "ShopCounter", COUNTER_RANGE) then
		return false, "Visit the gun shop"
	end
	local data = DataService:GetData(player)
	if data == nil then
		return false, "Not loaded"
	end
	local nextTier = data.bagTier + 1
	local price = Economy.bagTierPrices[nextTier]
	if price == nil or BagConfig.caps[nextTier] == nil then
		return false, "Your bag is already the biggest"
	end
	if not EconomyService:Spend(player, price, "bagTier") then
		return false, `Needs ${price}`
	end
	data.bagTier = nextTier
	BagService:Add(player, 0) -- republishes BagCap
	print(`[Garage] {player.Name} bought bag tier {nextTier} for ${price}`)
	return true, nil
end

local function report(player: Player, ok: boolean, why: string?, good: string)
	Notify.send(player, if ok then good else (why or "Can't do that"), if ok then "good" else "bad")
end

function GarageService:Init()
	Net.onServerEvent("SpawnCar", function(player: Player, guid: string)
		local ok, why = GarageService:SpawnCar(player, guid)
		if not ok then
			Notify.send(player, why or "Can't spawn that", "bad")
		end
	end)
	Net.onServerEvent("BuyCar", function(player: Player, id: string)
		local ok, why = GarageService:BuyCar(player, id)
		local spec = Vehicles[id]
		report(player, ok, why, `Bought the {if spec then spec.displayName else id}! It's in your phone's Garage.`)
	end)
	Net.onServerEvent("BuyBagTier", function(player: Player)
		local ok, why = GarageService:BuyBagTier(player)
		report(player, ok, why, "Bigger bag bought")
	end)
	DataService.Loaded:Connect(function(player: Player)
		publish(player)
	end)
end

function GarageService:Start()
	for _, counter in CollectionService:GetTagged("DealerCounter") do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
		prompt.ActionText = "Browse cars"
		prompt.ObjectText = "Bayview Motors"
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(player: Player)
			Net.fireClient("DealerOpen", player)
		end)
		prompt.Parent = counter
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		despawn(player)
		lastSpawn[player] = nil
	end)
end

return GarageService
