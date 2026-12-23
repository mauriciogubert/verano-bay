--!strict
-- LockService: locked cars and how they open.
--   * Parked cars. Cheap ones (Lock = "hotwire") are broken into and hotwired in a quick-time event; a mistake too many
--     sets the alarm off. Dear ones (Lock = "key") want their own key: the Key Cloner app finds the owner among the
--     people around (KeyScan), copies the key while the phone is held close to them (KeyCopy), and from then on opens the
--     car, at the door or from the phone (KeyUnlock).
--   * Your own car, and any car you drove last: ToggleLock. Lock = "owner" keeps everyone but you and your crew out, and
--     nobody can pull you from behind the wheel.
--   * Trackers (attribute Tracker): whoever drives off in such a car is reported to the police again and again until a
--     garage takes the thing out (ModShopService).
-- Player attributes: Keys ("12,40": lock ids), KeyTarget (the lock id being hunted), KeyProgress 0..1.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.CarMods)
local QteConfig = require(ReplicatedStorage.Shared.Config.Qte)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local HeatService = require(script.Parent.HeatService)
local PedestrianService = require(script.Parent.PedestrianService)
local QteService = require(script.Parent.QteService)
local VehicleService = require(script.Parent.VehicleService)
local WitnessService = require(script.Parent.WitnessService)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local STEP = 0.2
local SCAN_RANGE = 160
local OWN_RANGE = 60
local MAX_KEYS = 12 -- copied keys a player keeps, the newest ones
local KEEP_SECONDS = 180 -- a car whose key was just copied waits this long for the player to walk back to it
local FIRST_PING, PING = 18, 22 -- seconds

local LockService = {}

local nextId = 0
local locked: { [number]: Model } = {} -- lock id -> car
local owners: { [number]: Model } = {}
local copying: { [Player]: boolean } = {}
local keptUntil: { [number]: number } = {}
local tracked: { [Player]: { car: Model, nextAt: number, told: boolean } } = {}

local function specOf(model: Model): Vehicles.VehicleSpec?
	local id = model:GetAttribute("VehicleId")
	return if type(id) == "string" then Vehicles[id] else nil
end

local function nameOf(model: Model): string
	local spec = specOf(model)
	return if spec then spec.displayName else "Car"
end

local function idOf(model: Model): number
	local given = model:GetAttribute("LockId")
	local id: number
	if type(given) == "number" then
		id = given -- a parked car that came back keeps its id, so a copied key still fits
	else
		nextId += 1
		id = nextId
		model:SetAttribute("LockId", id)
	end
	if locked[id] ~= model then
		locked[id] = model
		model.Destroying:Once(function()
			if locked[id] ~= model then
				return
			end
			locked[id] = nil
			keptUntil[id] = nil
			local owner = owners[id]
			owners[id] = nil
			if owner and owner.Parent then
				PedestrianService:Disown(owner)
			end
		end)
	end
	return id
end

local function keysOf(player: Player): { [string]: boolean }
	local set = {}
	for id in string.gmatch((player:GetAttribute("Keys") :: string?) or "", "%d+") do
		set[id] = true
	end
	return set
end

local function hasKey(player: Player, model: Model): boolean
	return keysOf(player)[tostring(idOf(model))] == true
end

local function give(player: Player, id: number)
	local list = {}
	for key in string.gmatch((player:GetAttribute("Keys") :: string?) or "", "%d+") do
		if tonumber(key) ~= id then
			table.insert(list, key)
		end
	end
	table.insert(list, tostring(id))
	while #list > MAX_KEYS do
		table.remove(list, 1)
	end
	keptUntil[id] = os.clock() + KEEP_SECONDS
	player:SetAttribute("Keys", table.concat(list, ","))
end

local function chirp(model: Model, times: number, seconds: number)
	task.spawn(function()
		for _ = 1, times do
			if model.Parent == nil then
				return
			end
			model:SetAttribute("Horn", true)
			task.wait(seconds)
			model:SetAttribute("Horn", false)
			task.wait(seconds * 0.9)
		end
	end)
end

-- What a car is protected with. parked: nobody is in it, so the doors are locked.
function LockService:Fit(model: Model, parked: boolean)
	local spec = specOf(model)
	if spec == nil or spec.class == "Police" or spec.class == "Military" then
		return
	end
	local kind, tracker = CarMods.security(spec)
	model:SetAttribute("Tracker", if tracker then true else nil)
	if parked then
		idOf(model)
		VehicleService:SetLock(model, kind)
	end
end

local function unlock(model: Model, player: Player)
	VehicleService:SetLock(model, nil)
	chirp(model, 2, 0.09)
	Notify.send(player, `{nameOf(model)} unlocked`, "good")
end

local function hotwire(model: Model, player: Player)
	local root = model.PrimaryPart
	local spec = specOf(model)
	if root == nil or spec == nil or model:GetAttribute("Hotwiring") == true then
		return
	end
	local begun = QteService:Begin(player, QteConfig.kinds.hotwire, {
		part = root,
		title = "Hotwire",
		step = "hotwire",
		subtitle = spec.displayName,
		difficulty = math.clamp(1 + math.floor(CarMods.worth(spec) / 14000), 1, 4),
	}, function(result)
		model:SetAttribute("Hotwiring", nil)
		if model.Parent == nil or model:GetAttribute("Lock") ~= "hotwire" then
			return
		end
		if result.ok then
			VehicleService:SetLock(model, nil)
			task.wait()
			VehicleService:Use(model, player)
		elseif result.reason == "failed" or result.reason == "late" then
			chirp(model, 9, 0.45)
			Notify.send(player, "The alarm went off", "bad")
			WitnessService:Report(player, "BreakIn", root.Position)
		end
	end)
	if begun then
		model:SetAttribute("Hotwiring", true)
	end
end

local function findOwner(_player: Player, id: number): Model?
	local car = locked[id]
	local root = car and car.PrimaryPart
	local owner = owners[id]
	if owner and owner:IsDescendantOf(workspace) and owner:GetAttribute("KeyFor") == id then
		return owner
	end
	if car == nil or root == nil then
		return nil
	end
	owner = PedestrianService:Owner(root.Position, id)
	owners[id] = owner :: Model
	return owner
end

-- True while somebody is after this car's key, or has just copied it: owners wander off, so the car has to stay a real
-- one however far away the player follows them. ParkedCarService and TrafficService ask before they take a car away.
function LockService:Wanted(model: Model): boolean
	local id = model:GetAttribute("LockId")
	if type(id) ~= "number" or model:GetAttribute("Lock") ~= "key" then
		return false
	end
	if os.clock() < (keptUntil[id] or 0) then
		return true
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("KeyTarget") == id then
			return true
		end
	end
	return false
end

local function onStop(player: Player)
	copying[player] = nil
	player:SetAttribute("KeyTarget", nil)
	player:SetAttribute("KeyProgress", nil)
end

local function onScan(player: Player, id: number)
	local car = locked[id]
	local root = car and car.PrimaryPart
	local pos = PlayerPositions.of(player)
	if
		car == nil
		or root == nil
		or pos == nil
		or car:GetAttribute("Lock") ~= "key"
		or (root.Position - pos).Magnitude > SCAN_RANGE
	then
		return
	end
	if findOwner(player, id) == nil then
		Notify.send(player, "No signal from the owner. Try again in a moment.", "bad")
		return
	end
	player:SetAttribute("KeyTarget", id)
	player:SetAttribute("KeyProgress", 0)
end

local function onUnlock(player: Player, id: number)
	local car = locked[id]
	local root = car and car.PrimaryPart
	local pos = PlayerPositions.of(player)
	if car == nil or root == nil or pos == nil or not hasKey(player, car) then
		return
	end
	if (root.Position - pos).Magnitude > Config.unlockRange then
		Notify.send(player, "Too far from the car", "bad")
	elseif car:GetAttribute("Lock") == "key" then
		unlock(car, player)
	end
end

local function onToggle(player: Player)
	local car = VehicleService:DrivenBy(player)
	if car == nil then
		local pos = PlayerPositions.of(player)
		local best = OWN_RANGE
		for _, model in if pos then VehicleService:GetCars() else {} do
			local root = model.PrimaryPart
			local mine = model:GetAttribute("OwnerUserId") == player.UserId
				or (model:GetAttribute("LastDriver") == player.UserId and model:GetAttribute("OwnerUserId") == nil)
			if root and mine and model:GetAttribute("AI") ~= true and model:GetAttribute("Wreck") ~= true then
				local d = (root.Position - pos :: Vector3).Magnitude
				if d < best then
					car, best = model, d
				end
			end
		end
	end
	if car == nil then
		Notify.send(player, "No car of yours is close enough", "bad")
		return
	end
	local lock = car:GetAttribute("Lock")
	if lock == nil then
		VehicleService:SetLock(car, "owner", player)
		chirp(car, 1, 0.09)
		Notify.send(player, "Doors locked", "info")
	elseif lock == "owner" and car:GetAttribute("LockedBy") == player.UserId then
		VehicleService:SetLock(car, nil)
		chirp(car, 2, 0.09)
		Notify.send(player, "Doors unlocked", "info")
	end
end

local function stepKeys(dt: number)
	for _, player in Players:GetPlayers() do
		local id = player:GetAttribute("KeyTarget")
		if type(id) ~= "number" then
			continue
		end
		local car = locked[id]
		local pos = PlayerPositions.of(player)
		if car == nil or car:GetAttribute("Lock") ~= "key" then
			player:SetAttribute("KeyTarget", nil)
			player:SetAttribute("KeyProgress", nil)
			continue
		end
		local owner = findOwner(player, id)
		local head = owner and owner:FindFirstChild("Torso") :: BasePart?
		local progress = (player:GetAttribute("KeyProgress") :: number?) or 0
		local near = head ~= nil and pos ~= nil and (head.Position - pos).Magnitude <= Config.keyRange
		local able = player:GetAttribute("Downed") ~= true and player:GetAttribute("Jailed") ~= true
		progress =
			math.clamp(progress + (if near and able and copying[player] then dt / Config.keySeconds else -dt / 6), 0, 1)
		if progress >= 1 then
			give(player, id)
			player:SetAttribute("KeyTarget", nil)
			player:SetAttribute("KeyProgress", nil)
			copying[player] = nil
			Notify.send(player, `Key copied: {nameOf(car)}. Unlock it from the app or at the door.`, "good")
		elseif progress ~= player:GetAttribute("KeyProgress") then
			player:SetAttribute("KeyProgress", progress)
		end
	end
end

local function stepTrackers(now: number)
	for _, player in Players:GetPlayers() do
		local car = VehicleService:DrivenBy(player)
		if
			car == nil
			or car:GetAttribute("Tracker") ~= true
			or car:GetAttribute("OwnerUserId") == player.UserId
			or player:GetAttribute("Police") == true
		then
			tracked[player] = nil
			continue
		end
		local t = tracked[player]
		if t == nil or t.car ~= car then
			t = { car = car, nextAt = now + FIRST_PING, told = false }
			tracked[player] = t
			Notify.send(player, "This one has a tracker. A garage can take it out.", "heat")
		elseif now >= t.nextAt and car:GetAttribute("InShop") == nil then
			t.nextAt = now + PING
			local root = car.PrimaryPart
			if root then
				if not t.told then
					t.told = true
					Notify.send(player, "The tracker is telling the police where you are", "heat")
				end
				HeatService:Crime(player, "Carjack", root.Position)
			end
		end
	end
end

function LockService:Init()
	Net.onServerEvent("KeyScan", onScan)
	Net.onServerEvent("KeyCopy", function(player: Player, on: boolean)
		copying[player] = if on then true else nil
	end)
	Net.onServerEvent("KeyStop", onStop)
	Net.onServerEvent("KeyUnlock", onUnlock)
	Net.onServerEvent("ToggleLock", onToggle)
	VehicleService.Locked:Connect(function(model: Model, player: Player)
		local lock = model:GetAttribute("Lock")
		if player:GetAttribute("Police") == true and lock ~= "owner" then
			Notify.send(player, "Not while on duty", "bad")
		elseif lock == "hotwire" then
			hotwire(model, player)
		elseif lock == "key" then
			if hasKey(player, model) then
				unlock(model, player)
				VehicleService:Use(model, player)
			else
				Notify.send(
					player,
					"It only opens with its smart key. Copy the owner's with the Key Cloner on your phone.",
					"info"
				)
			end
		else
			Notify.send(player, "It's locked", "bad")
		end
	end)
	VehicleService.PulledOut:Connect(function(victim: Player, player: Player, model: Model)
		Notify.send(victim, `{player.DisplayName} took your car`, "bad")
		local root = model.PrimaryPart
		if root then
			WitnessService:Report(player, "Carjack", root.Position)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		copying[player] = nil
		tracked[player] = nil
	end)
end

function LockService:Start()
	task.spawn(function()
		local beat = 0
		while true do
			local dt = task.wait(STEP)
			stepKeys(dt)
			beat += 1
			if beat % 5 == 0 then
				stepTrackers(os.clock())
			end
		end
	end)
end

return LockService
