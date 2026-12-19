--!strict
-- GarageService (GAME_PROMPT 7.1, 7.8): owned cars, the Bayview Motors dealership and
-- duffel bag tiers.
--   * Garage: the player attribute Garage is a JSON list of {guid, modelId}, set on
--     load and after every change; the phone's Garage tab reads it. SpawnCar(guid)
--     puts that car on the nearest road within 400 studs (one personal car at a time,
--     10 s apart, not while jailed, downed or on duty). Only the owner and their crew
--     can drive it.
--   * Dealership: the DealerCounter prompt opens the dealer panel (DealerOpen);
--     BuyCar(id) needs the player within 40 studs of the counter, the rank, the cash
--     and a free garage slot, and only sells each model once.
--   * Bag tiers: an "Upgrade bag" prompt on the gun shop counter (or BuyBagTier near
--     it) buys the next tier at Config/Economy.bagTierPrices.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BagConfig = require(ReplicatedStorage.Shared.Config.Bag)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local BagService = require(script.Parent.BagService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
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
		table.insert(list, { guid = guid, modelId = car.modelId })
	end
	table.sort(list, function(a, b)
		return a.modelId < b.modelId
	end)
	player:SetAttribute("Garage", HttpService:JSONEncode(list))
end

local function despawn(player: Player)
	local model = active[player]
	active[player] = nil
	if model and model.Parent then
		VehicleService:Despawn(model)
	end
end

-- Owner and crew drive; everyone else finds it locked.
local function canDrive(model: Model, player: Player): boolean
	local owner = Players:GetPlayerByUserId((model:GetAttribute("OwnerUserId") :: number?) or 0)
	if owner == nil or owner == player then
		return true
	end
	local crew = owner:GetAttribute("Crew")
	return type(crew) == "string" and crew ~= "" and player:GetAttribute("Crew") == crew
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
	despawn(player)
	lastSpawn[player] = os.clock()
	local model = VehicleService:Spawn(car.modelId, cf, nil, {
		attributes = { OwnerUserId = player.UserId, CarGuid = guid, PersonalCar = true },
		promptText = "Drive",
		onPrompt = function(who: Player)
			local m = active[player]
			if m == nil then
				return
			end
			if canDrive(m, who) then
				VehicleService:Sit(m, who)
			else
				Notify.send(who, "It's locked", "bad")
			end
		end,
	})
	active[player] = model
	model.Destroying:Connect(function()
		if active[player] == model then
			active[player] = nil
		end
	end)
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
	if ProgressionService:GetRank(player) < spec.rank then
		return false, `Needs rank {spec.rank}`
	end
	local count = 0
	for _, car in data.ownedCars do
		count += 1
		if car.modelId == id then
			return false, "You already own one"
		end
	end
	if count >= data.garageSlots then
		return false, "Your garage is full"
	end
	if not EconomyService:Spend(player, spec.price, "car") then
		return false, `Needs ${spec.price}`
	end
	data.ownedCars[HttpService:GenerateGUID(false)] = {
		modelId = id,
		paint = "White",
		wheels = "Stock",
		upgrades = { engine = 0, brakes = 0, tires = 0, armor = 0 },
	}
	publish(player)
	Analytics.count(player, "CarBought", id)
	print(`[Garage] {player.Name} bought {id} for ${spec.price}`)
	return true, nil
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
	BagService:Add(player, 0, 0, false) -- republishes BagCap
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
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Upgrade bag"
		prompt.ObjectText = "Duffel bag"
		prompt.HoldDuration = 1
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.UIOffset = Vector2.new(0, 60) -- below the shop's own prompt
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		prompt.Triggered:Connect(function(player: Player)
			local ok, why = GarageService:BuyBagTier(player)
			report(player, ok, why, "Bigger bag bought")
		end)
		prompt.Parent = counter
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		despawn(player)
		lastSpawn[player] = nil
	end)
end

return GarageService
