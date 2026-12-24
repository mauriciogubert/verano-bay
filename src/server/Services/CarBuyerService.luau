--!strict
-- CarBuyerService: the gold garages (parts tagged "GoldGarage", tools/studio/BuildSafeGarages). Stop a stolen car in
-- one and it is sold on the spot; the right one in the right color is Rico's order and pays his price (HustleService).
-- A car of your own is only bought after you got out and held the key: the prompt says for how much.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Garages)
local Garage = require(ReplicatedStorage.Shared.Logic.Garage)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local commas = require(ReplicatedStorage.Shared.Util.Commas)
local EconomyService = require(script.Parent.EconomyService)
local GarageService = require(script.Parent.GarageService)
local HeatService = require(script.Parent.HeatService)
local HustleService = require(script.Parent.HustleService)
local VehicleService = require(script.Parent.VehicleService)
local GarageCars = require(script.Parent.Parent.Util.GarageCars)
local Notify = require(script.Parent.Parent.Util.Notify)

local STEP = 0.25
local REFUSED = {
	law = "Not that one. Get it out of here.",
	story = "Too hot. Somebody else is waiting for that one.",
	owned = "That car is somebody's. No deal.",
	junk = "I don't buy those.",
} :: { [string]: string }

-- A car in a gold garage. told: what its driver has been told already.
type Entry = { since: number, told: { [string]: boolean }, prompt: ProximityPrompt?, price: number }

local CarBuyerService = {}

local entries: { [Model]: Entry } = {}
local sold: { [Model]: boolean } = {}

local function tell(entry: Entry, player: Player, key: string, text: string, kind: Notify.Kind)
	if not entry.told[key] then
		entry.told[key] = true
		Notify.send(player, text, kind)
	end
end

local function forget(model: Model)
	local entry = entries[model]
	entries[model] = nil
	if entry and entry.prompt then
		entry.prompt:Destroy()
	end
end

-- It is paid for: everybody out, then it is gone.
local function takeAway(model: Model)
	sold[model] = true
	forget(model)
	model:SetAttribute("Sold", true)
	VehicleService:MarkOwned(model) -- one from the lot: its place there is filled again
	VehicleService:Eject(model)
	task.delay(0.1, function()
		VehicleService:SetPromptEnabled(model, false) -- getting out has just opened the doors again
	end)
	task.delay(0.7, function()
		if model.Parent then
			VehicleService:Despawn(model)
		end
		sold[model] = nil
	end)
end

local function buyStolen(player: Player, model: Model, spec: Vehicles.VehicleSpec, entry: Entry)
	if HeatService:IsSeen(player) then
		tell(entry, player, "seen", "Not while the cops are looking", "bad")
		return
	end
	local match = HustleService:Match(player, model)
	if match == "job" then
		if HeatService:GetHeat(player) > 0 then
			tell(entry, player, "heat", "That's Rico's car. Lose the police first.", "bad")
		elseif HustleService:Deliver(player, model) then
			takeAway(model)
		end
		return
	end
	local price = Garage.salePrice(spec, GarageCars.condition(model), model:GetAttribute("Tracker") == true)
	if not EconomyService:Grant(player, price, "carSale") then
		return
	end
	takeAway(model)
	local text = `Sold the {spec.displayName} for ${price}`
	if match == "color" then
		text ..= ". Wrong color for Rico, he still wants his."
	end
	Notify.send(player, text, "good")
end

local function ownPrice(player: Player, model: Model, spec: Vehicles.VehicleSpec): number?
	local theirs, paid = GarageService:Paid(player, model)
	return if theirs then Garage.ownPrice(spec, GarageCars.condition(model), paid) else nil
end

local function buyOwn(player: Player, model: Model, spec: Vehicles.VehicleSpec, entry: Entry)
	local root = model.PrimaryPart
	if sold[model] or entries[model] ~= entry or not GarageCars.mayUse(player, model) then
		return
	end
	if root == nil or GarageCars.bayAt("GoldGarage", root.Position) == nil then
		return
	end
	local price = ownPrice(player, model, spec)
	if price == nil then
		return
	end
	if price ~= entry.price then
		return -- it was damaged since: the prompt is about to say the new price
	end
	-- Out of the garage first: whatever happens now, it cannot be sold again.
	if GarageService:Forget(player, model) and EconomyService:Grant(player, price, "carSale") then
		takeAway(model)
		Notify.send(player, `Sold your {spec.displayName} for ${price}`, "good")
	end
end

local function offerOwn(player: Player, model: Model, spec: Vehicles.VehicleSpec, entry: Entry)
	local price = ownPrice(player, model, spec)
	if price == nil then
		return
	end
	if entry.prompt and entry.price == price then
		return
	end
	if entry.prompt then
		entry.prompt:Destroy()
	end
	local action = commas(`Sell for ${price}`)
	local prompt = GarageCars.prompt(model, action, `Your {spec.displayName}`, player.UserId, false)
	prompt.HoldDuration = 1.6
	prompt.Triggered:Connect(function(who: Player)
		if who == player then
			buyOwn(player, model, spec, entry)
		end
	end)
	entry.prompt, entry.price = prompt, price
end

local function step(model: Model, now: number)
	local root = model.PrimaryPart
	local spec = GarageCars.spec(model)
	if root == nil or spec == nil or sold[model] or GarageCars.bayAt("GoldGarage", root.Position) == nil then
		forget(model)
		return
	end
	local entry = entries[model]
	if entry == nil then
		entry = { since = now, told = {}, prompt = nil, price = 0 }
		entries[model] = entry
	end
	if GarageCars.speed(root) > Config.stop then
		entry.since = now
		return
	end
	if now - entry.since < Config.stand then
		return
	end
	local driver: Player? = VehicleService:Riders(model)[1]
	if driver and VehicleService:DrivenBy(driver) ~= model then
		driver = nil -- only a passenger
	end
	local car = GarageCars.read(model, spec)
	local owner = if car.owner then Players:GetPlayerByUserId(car.owner) else nil
	if owner and Garage.kind(car, owner.UserId) == "own" then
		offerOwn(owner, model, spec, entry)
	end
	if driver == nil then
		return
	end
	local kind = Garage.kind(car, driver.UserId)
	if kind == "own" then
		if entry.prompt then
			tell(entry, driver, "own", `Get out to sell it for ${entry.price}`, "info")
		end
	elseif kind ~= "stolen" then
		tell(entry, driver, kind, REFUSED[kind], "bad")
	elseif driver:GetAttribute("Police") == true then
		tell(entry, driver, "police", "Never seen you before, officer.", "bad")
	elseif driver:GetAttribute("Downed") ~= true then
		buyStolen(driver, model, spec, entry)
	end
end

function CarBuyerService:Start()
	task.spawn(function()
		while true do
			task.wait(STEP)
			local now = os.clock()
			for _, model in VehicleService:GetCars() do
				step(model, now)
			end
			for model in table.clone(entries) do
				if model.Parent == nil then
					forget(model)
				end
			end
		end
	end)
end

return CarBuyerService
