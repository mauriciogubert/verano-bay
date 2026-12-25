--!strict
-- Crimes that are about where you are and what you take, not about who saw it.
--   * RestrictedZone parts (tag; attributes Crime, Label): a warning, then the crime. Power stations, the runway, the base.
--   * ArmyVehicle markers (attribute Vehicle): the tanks and trucks at Fort Gannet. Driving off in one is a crime of its own.
--   * Driving into a police car.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Vehicles = require(game:GetService("ReplicatedStorage").Shared.Config.Vehicles)
local HeatService = require(script.Parent.HeatService)
local VehicleService = require(script.Parent.VehicleService)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local GRACE = { Trespass = 9, TrespassAirfield = 6, TrespassMilitary = 3 } :: { [string]: number }
local RAM_SPEED = 20 -- studs/s
local RESTOCK_SECONDS = 90

local CrimeWatchService = {}

local inside: { [Player]: { zone: BasePart, since: number, told: boolean } } = {}
local ramAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function zoneAt(pos: Vector3): BasePart?
	for _, inst in CollectionService:GetTagged("RestrictedZone") do
		local zone = inst :: BasePart
		local p = zone.CFrame:PointToObjectSpace(pos)
		local half = zone.Size / 2
		if math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z then
			return zone
		end
	end
	return nil
end

-- A pilot has business on a runway.
local function flying(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local craft = humanoid and humanoid.SeatPart and humanoid.SeatPart.Parent
	local id = craft and craft:GetAttribute("VehicleId")
	return type(id) == "string" and Vehicles[id] ~= nil and Vehicles[id].air ~= nil
end

local function watchZones(now: number)
	for _, player in Players:GetPlayers() do
		local pos = PlayerPositions.of(player)
		local exempt = player:GetAttribute("Police") == true
			or player:GetAttribute("Jailed") == true
			or player:GetAttribute("Downed") == true
		local zone = if pos and not exempt then zoneAt(pos) else nil
		if zone and zone:GetAttribute("Crime") == "TrespassAirfield" and flying(player) then
			zone = nil
		end
		local visit = inside[player]
		if zone == nil then
			inside[player] = nil
			continue
		end
		if visit == nil or visit.zone ~= zone then
			visit = { zone = zone, since = now, told = false }
			inside[player] = visit
			Notify.send(player, `{zone:GetAttribute("Label") or "This place"} is off limits. Get out.`, "heat")
		end
		local crime = zone:GetAttribute("Crime") :: string
		if now - visit.since >= (GRACE[crime] or 8) then
			visit.told = true
			HeatService:Crime(player, crime, pos)
		end
	end
end

-- One army vehicle and its replacements.
-- Aircraft anyone may take (tag ParkedAircraft, Tools.BuildAircraft) are kept the same way, without a crime.
local function keepParked(marker: BasePart, army: boolean)
	local id = marker:GetAttribute("Vehicle") :: string
	if Vehicles[id] == nil then
		warn(`[CrimeWatch] no vehicle {id}`)
		return
	end
	while marker.Parent do
		local color = marker:GetAttribute("Color")
		local car = VehicleService:Spawn(id, marker.CFrame, nil, {
			attributes = if army then { Army = true } else nil,
			color = if typeof(color) == "Color3" then color else nil,
		})
		local taken = false
		local link = car:GetAttributeChangedSignal("DriverUserId"):Connect(function()
			local userId = car:GetAttribute("DriverUserId")
			local player = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
			if player then
				taken = true
				if army then
					local crime = if Vehicles[id].tracks then "StealTank" else "StealMilitary"
					HeatService:Crime(player, crime, marker.Position)
				end
			end
		end)
		while car.Parent and not taken and car:GetAttribute("Wreck") ~= true do
			task.wait(2)
		end
		link:Disconnect()
		if car.Parent and car:GetAttribute("Wreck") ~= true then
			VehicleService:MarkStolen(car) -- cleared away once it is left alone
		end
		task.wait(RESTOCK_SECONDS)
		while PlayerPositions.nearestDistance(marker.Position) < 420 do
			task.wait(5)
		end
	end
end

function CrimeWatchService:Start()
	for tag, army in { ArmyVehicle = true, ParkedAircraft = false } do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsA("BasePart") then
				task.spawn(keepParked, inst, army)
			end
		end
	end
	VehicleService.Impacted:Connect(function(model: Model, speed: number)
		local userId = model:GetAttribute("DriverUserId")
		local player = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
		local root = model.PrimaryPart
		if player == nil or root == nil or speed < RAM_SPEED or os.clock() - (ramAt[player] or 0) < 3 then
			return
		end
		for _, unit in CollectionService:GetTagged("PoliceUnit") do
			local other = (unit :: Model).PrimaryPart
			if other and unit ~= model and (other.Position - root.Position).Magnitude < 21 then
				ramAt[player] = os.clock()
				HeatService:Crime(player, "RamPolice", root.Position)
				return
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		inside[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(watchZones, os.clock())
			if not ok then
				warn(`[CrimeWatch] {tostring(err)}`)
			end
		end
	end)
end

return CrimeWatchService
