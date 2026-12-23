--!strict
-- PhoneService: what the phone knows that no other service sends. The police radio (stars, alarms, arrests, escapes and
-- calls, as PhoneSync "radio" { text, at?, level? }), landmarks found with the scanner, garages bought from Verano Realty.
-- Attribute Scans = "halcyon,bank,...".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Phone)
local Logic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GarageService = require(script.Parent.GarageService)
local HeatService = require(script.Parent.HeatService)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local PhoneService = {}
local calledAt: { [Player]: number } = {}

local function radio(text: string, at: Vector3?, level: number?)
	Net.fireAllClients("PhoneSync", "radio", { text = text, at = at, level = level })
end

local function near(player: Player): (string, Vector3?)
	local at = HeatService:GetLastSeen(player) or PlayerPositions.of(player)
	return if at then Logic.area(at) else "the island", at
end

local function publishScans(player: Player)
	local data = DataService:GetData(player)
	if data then
		local list = {}
		for id in data.scans do
			table.insert(list, id)
		end
		player:SetAttribute("Scans", table.concat(list, ","))
	end
end

local function scan(player: Player, id: string)
	local data, pos = DataService:GetData(player), PlayerPositions.of(player)
	if data == nil or pos == nil or data.scans[id] then
		return
	end
	for _, place in Config.landmarks do
		if place.id == id and (place.at - pos).Magnitude <= place.range + 40 then
			data.scans[id] = true
			local n = 0
			for _ in data.scans do
				n += 1
			end
			EconomyService:Grant(player, Config.landmarkPay, "scan")
			Notify.send(player, `{place.name}, {n} of {#Config.landmarks}. +${Config.landmarkPay}`, "good")
			if n == #Config.landmarks then
				EconomyService:Grant(player, Config.landmarkAll, "scan")
				Notify.send(player, `Every landmark on the island. +${Config.landmarkAll}`, "good")
			end
			publishScans(player)
			return
		end
	end
end

local function buy(player: Player, id: string)
	local data, p = DataService:GetData(player), Logic.property(id)
	if data == nil or p == nil or data.properties[id] then
		return
	end
	if EconomyService:Spend(player, p.price, "property") then
		data.properties[id] = true
		GarageService:Publish(player)
		Notify.send(player, `{p.name} is yours. Room for {p.slots} more cars`, "good")
	else
		Notify.send(player, `Needs ${p.price}`, "bad")
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Jailed"):Connect(function()
		if player:GetAttribute("Jailed") == true then
			radio(`{player.DisplayName} in custody, on the way to Verano Bay.`)
		end
	end)
	player:GetAttributeChangedSignal("Escaped"):Connect(function()
		if player:GetAttribute("Escaped") == true then
			radio(`All units: {player.DisplayName} is out of Verano Bay Prison.`, PlayerPositions.of(player))
		end
	end)
	player:GetAttributeChangedSignal("WitnessCalls"):Connect(function()
		local n = player:GetAttribute("WitnessCalls")
		if type(n) == "number" and n > 0 and os.clock() - (calledAt[player] or -math.huge) > 20 then
			calledAt[player] = os.clock()
			local area = near(player)
			radio(`Caller on the line from {area}. Stand by.`, PlayerPositions.of(player))
		end
	end)
end

function PhoneService:Init()
	Net.onServerEvent("ScanLandmark", scan)
	Net.onServerEvent("BuyProperty", buy)
	DataService.Loaded:Connect(publishScans)
	HeatService.Changed:Connect(function(player: Player, level: number, old: number)
		local area, at = near(player)
		if level > old then
			radio(
				if old == 0
					then `Suspect in {area}, {player.DisplayName}. Units responding.`
					else `{player.DisplayName} is now {math.min(level, 5)} star{if level == 1 then "" else "s"}, {area}. Send more.`,
				at,
				level
			)
		elseif level == 0 and player:GetAttribute("Jailed") ~= true then
			radio(`Lost {player.DisplayName}. Units back to patrol.`)
		end
	end)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		calledAt[player] = nil
	end)
end

function PhoneService:Start()
	for _, model in CollectionService:GetTagged("Robbery") do
		model:GetAttributeChangedSignal("Alarm"):Connect(function()
			if model:GetAttribute("Alarm") == true and model:IsA("Model") then
				local at = model:GetPivot().Position
				radio(
					`Alarm at {model:GetAttribute("Label") or model.Name}, {Logic.area(at)}. Robbery in progress.`,
					at,
					3
				)
			end
		end)
	end
end

return PhoneService
