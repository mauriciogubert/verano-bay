--!strict
-- BusService: the people of the bus lines. TrafficService drives the buses from stop to stop and calls Serve when one
-- stands at a shelter: passengers get off, whoever waits there gets on, and players take a free seat by themselves
-- (VehicleService: the seats of a bus share its front door). Near players people gather at the shelters.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Cabin = require(Shared.Vehicles.Cabin)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Trips = require(script.Parent.Parent.Util.Trips)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local PedestrianService = require(script.Parent.PedestrianService)

local NEAR, FAR = 230, 340 -- studs from a player: people gather, people are cleared away
local SPOTS = { -6.2, -3.4, 3.2, 6, 9.4 } -- along the shelter, where they wait

local BusService = {}

type Stop = { place: Trips.Place, people: { [number]: Model }, nextAt: number }
local stops: { [number]: Stop } = {}
local rng = Random.new()

local function person(): Model?
	if not NpcRig.isReady() then
		return nil
	end
	local ok, rig = pcall(function()
		return NpcRig.build({
			skin = Color3.fromRGB(225, 175, 130),
			shirt = Color3.fromRGB(60, 90, 120),
			pants = Color3.fromRGB(40, 45, 60),
		}, "Passerby", if rng:NextNumber() < 0.4 then "office" else "street")
	end)
	return if ok then rig else nil
end

-- The way to the street at a stop.
local function outOf(place: Trips.Place): Vector3
	return Vector3.new(place.dir.Z, 0, -place.dir.X)
end

local function freeSeats(model: Model): { { seat: Seat, place: Cabin.Place } }
	local spec = Vehicles[model:GetAttribute("VehicleId") :: string]
	local list = {}
	for i, place in Cabin.places(spec) do
		local seat = model:FindFirstChild(place.seat)
		if i > 1 and seat and seat:IsA("Seat") and seat.Occupant == nil and seat:GetAttribute("Taken") ~= true then
			table.insert(list, { seat = seat, place = place })
		end
	end
	return list
end

local function sit(model: Model, rig: Model, fromBack: boolean): boolean
	local free = freeSeats(model)
	if #free < 4 or model.PrimaryPart == nil then
		return false -- some are always left for players
	end
	local pick = free[if fromBack then #free else rng:NextInteger(math.ceil(#free / 2), #free)]
	pick.seat:SetAttribute("Taken", true)
	rig.Name = "NpcPassenger"
	rig:SetAttribute("SeatName", pick.place.seat)
	NpcRig.seat(rig, pick.seat.CFrame, model, pick.place)
	return true
end

local function riders(model: Model): { Model }
	local list = {}
	for _, child in model:GetChildren() do
		if child.Name == "NpcPassenger" and child:IsA("Model") then
			table.insert(list, child)
		end
	end
	return list
end

local function stepOut(model: Model, rig: Model): Vector3?
	local root = model.PrimaryPart
	if root == nil then
		return nil
	end
	local name = rig:GetAttribute("SeatName")
	local seat = if type(name) == "string" then model:FindFirstChild(name) else nil
	if seat then
		seat:SetAttribute("Taken", nil)
	end
	local spec = Vehicles[model:GetAttribute("VehicleId") :: string]
	local at = root.CFrame * Vector3.new(spec.size.X / 2 + 2.4, 0, -16.4 + rng:NextNumber(-0.6, 0.6))
	local floor = at.Y - 3 -- about the pavement; standing up puts them on it
	local spot = Vector3.new(at.X, floor + 3.6, at.Z)
	NpcRig.unseat(rig, CFrame.lookAt(spot, spot + root.CFrame.RightVector))
	rig.Name = "Passerby"
	return spot
end

-- Some passengers for a bus that comes into view.
function BusService:Fill(model: Model, seed: number)
	for _ = 1, seed % 4 + 1 do
		local rig = person()
		if rig and not sit(model, rig, false) then
			rig:Destroy()
		end
	end
end

function BusService:Serve(model: Model, place: Trips.Place)
	local stop = stops[place.node]
	local out = outOf(place)
	model:SetAttribute("AtStop", true)
	-- Off first.
	local list = riders(model)
	local off = math.min(#list, rng:NextInteger(0, 3))
	for i = 1, off do
		task.delay(0.8 + i * 0.9, function()
			local rig = list[i]
			if model.PrimaryPart == nil or rig.Parent ~= model or model:GetAttribute("TrafficId") == nil then
				return
			end
			if stepOut(model, rig) then
				local away = place.dir * (if rng:NextNumber() < 0.5 then 1 else -1) * rng:NextNumber(16, 30)
				local base = place.door + place.dir * 16
				PedestrianService:Walk(rig, { base - out * 2, base - out * 2 + away }, 20, function() end)
			end
		end)
	end
	-- Then on.
	local waiting = {}
	if stop then
		for slot, rig in stop.people do
			if rig.Parent and PedestrianService:IsStanding(rig) then
				table.insert(waiting, rig)
				stop.people[slot] = nil
			end
		end
		stop.nextAt = os.clock() + rng:NextNumber(14, 30)
	end
	for i, rig in waiting do
		task.delay(1 + off * 0.9 + i * 0.7, function()
			local root = model.PrimaryPart
			if root == nil or rig.Parent == nil or not PedestrianService:IsStanding(rig) then
				return
			end
			local door = root.CFrame * Vector3.new(6, 0, -16.4)
			local floor = place.door.Y
			PedestrianService:Walk(rig, { Vector3.new(door.X, floor, door.Z) }, 9, function(arrived: boolean)
				if
					not arrived
					or rig.Parent == nil
					or model.PrimaryPart == nil
					or model:GetAttribute("AtStop") ~= true
				then
					return
				end
				PedestrianService:Leave(rig)
				if not sit(model, rig, true) then
					rig:Destroy() -- standing room only: out of sight
				end
			end)
		end)
	end
	task.delay(13, function()
		if model.Parent then
			model:SetAttribute("AtStop", nil)
		end
	end)
end

-- The driver is gone and somebody else has the wheel: everybody out.
function BusService:Evacuate(model: Model)
	for i, rig in riders(model) do
		task.delay(i * 0.35, function()
			if rig.Parent == model and model.PrimaryPart then
				local at = stepOut(model, rig)
				if at then
					rig:Destroy()
					PedestrianService:SpawnFleeing(at, model.PrimaryPart.Position)
				end
			end
		end)
	end
end

local function gather(stop: Stop, viewers: { PlayerPositions.Viewer }, now: number)
	local place = stop.place
	local d = PlayerPositions.nearestDistance(place.door, viewers)
	for slot, rig in stop.people do
		if rig.Parent == nil or not PedestrianService:IsStanding(rig) then
			stop.people[slot] = nil -- ran off, or worse
		elseif d > FAR then
			PedestrianService:Leave(rig)
			rig:Destroy()
			stop.people[slot] = nil
		end
	end
	if d > NEAR or now < stop.nextAt then
		return
	end
	local out = outOf(place)
	local slot = rng:NextInteger(1, #SPOTS)
	local want = place.node % 3 + 1
	local count = 0
	for _ in stop.people do
		count += 1
	end
	if count >= want then
		stop.nextAt = now + 10
		return
	end
	if stop.people[slot] then
		return
	end
	local floor = place.door + place.dir * SPOTS[slot] + out * rng:NextNumber(0.6, 1.8)
	-- Out of sight people are simply there; in plain sight a passer-by walks over.
	if d < 45 or PlayerPositions.canAnyoneSee(place.door + Vector3.new(0, 4, 0), 170, viewers) then
		stop.nextAt = now + 4
		local walker = PedestrianService:Passerby(place.door, 70)
		if walker then
			stop.nextAt = now + 25
			PedestrianService:Walk(walker, { floor }, 22, function(arrived: boolean)
				if arrived and walker.Parent and stop.people[slot] == nil and PedestrianService:Stand(walker) then
					stop.people[slot] = walker
				end
			end)
		end
		return
	end
	local rig = person()
	if rig == nil then
		return
	end
	local at = floor + Vector3.new(0, 3.1, 0)
	local look = out + place.dir * rng:NextNumber(-0.7, 0.2) -- the bus comes from behind them
	NpcRig.unseat(rig, CFrame.lookAt(at, at + look))
	if PedestrianService:Stand(rig) then
		stop.people[slot] = rig
	else
		rig:Destroy()
	end
end

function BusService:Start()
	task.spawn(function()
		task.wait(4)
		for _, place in Trips.places() do
			if place.kind == "bus" then
				stops[place.node] = { place = place, people = {}, nextAt = 0 }
			end
		end
		while true do
			task.wait(0.5)
			local viewers = PlayerPositions.all()
			local now = os.clock()
			for _, stop in stops do
				gather(stop, viewers, now)
			end
		end
	end)
end

return BusService
