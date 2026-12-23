--!strict
-- TeamService (GAME_PROMPT 7.5): the Criminals and Police teams.
--   * Going on duty: the PD duty desk or the SetTeam remote (phone). Needs rank 5, no
--     cop ban, room under the cap (ceil(players x 0.35)), Heat 0 and an empty bag.
--     On duty the player gets the police kit instead of their own weapons.
--   * Duty pay: $100 for each full minute on duty while someone in the server is wanted.
--   * Strikes (PoliceEvents.strike): -$500 each; 3 within 10 minutes = off the force and
--     banned for 15 minutes (copBanUntil).
--   * Cruisers (SpawnCruiser) and spike strips (DeploySpikes, one per 90 s).
--   * Blips at 1 Hz: police see wanted players (Heat >= 2 anywhere, Heat 1 within 300
--     studs); crew members see each other.
--
-- Player attribute: Police (bool). player.Team is set too.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Config.Economy)
local PoliceLogic = require(Shared.Logic.Police)
local Net = require(Shared.Net.Net)
local BagService = require(script.Parent.BagService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local ProgressionService = require(script.Parent.ProgressionService)
local VehicleService = require(script.Parent.VehicleService)
local WeaponService = require(script.Parent.WeaponService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local PoliceEvents = require(script.Parent.Parent.Util.PoliceEvents)
local RoadSpot = require(script.Parent.Parent.Util.RoadSpot)

local SPIKE_EVERY = 90
local STRIKE_GAP = 2 -- seconds: one shotgun blast is one strike, not eight
local HEAT1_RADIUS = 300
local CRUISER_RANGE = 400

local TeamService = {}

local criminals: Team
local police: Team
local strikes: { [Player]: { number } } = {}
local lastStrike: { [Player]: number } = {}
local dutySeconds: { [Player]: number } = {}
local cruisers: { [Player]: Model } = {}
local lastSpikes: { [Player]: number } = {}
local blipCount: { [Player]: number } = {}

local function ensureTeam(name: string, color: BrickColor): Team
	local team = Teams:FindFirstChild(name) :: Team?
	if team == nil then
		local made = Instance.new("Team")
		made.Name = name
		made.Parent = Teams
		team = made
	end
	local t = team :: Team
	t.TeamColor = color
	t.AutoAssignable = false
	return t
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function placeAt(player: Player, tag: string)
	local spots = CollectionService:GetTagged(tag)
	local character = player.Character
	if #spots > 0 and character then
		character:PivotTo((spots[1] :: BasePart).CFrame + Vector3.new(0, 3, 0))
	end
end

function TeamService:IsPolice(player: Player): boolean
	return player:GetAttribute("Police") == true
end

function TeamService:PoliceCount(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Police") == true then
			n += 1
		end
	end
	return n
end

-- Tests: canJoin with made-up team sizes.
function TeamService:CanJoinWith(player: Player, policeCount: number, playerCount: number): (boolean, string?)
	local data = DataService:GetData(player)
	if data == nil then
		return false, "Still loading"
	end
	return PoliceLogic.canJoin(
		ProgressionService:GetRank(player),
		data.copBanUntil,
		os.time(),
		policeCount,
		playerCount,
		HeatService:GetHeat(player),
		BagService:Peek(player)
	)
end

function TeamService:CanJoin(player: Player): (boolean, string?)
	if player:GetAttribute("Jailed") == true or player:GetAttribute("Downed") == true then
		return false, "Not right now"
	end
	return TeamService:CanJoinWith(player, TeamService:PoliceCount(), #Players:GetPlayers())
end

local function despawnCruiser(player: Player)
	local car = cruisers[player]
	cruisers[player] = nil
	if car and car.Parent then
		VehicleService:Despawn(car)
	end
end

function TeamService:Join(player: Player): (boolean, string?)
	if TeamService:IsPolice(player) then
		return true, nil
	end
	local ok, why = TeamService:CanJoin(player)
	if not ok then
		return false, why
	end
	player.Team = police
	player:SetAttribute("Police", true)
	player:SetAttribute("Passive", false)
	dutySeconds[player] = 0
	WeaponService:RefreshTools(player)
	placeAt(player, "PoliceSpawn")
	Notify.send(player, "On duty. Cuff wanted players for bounties.", "good")
	Analytics.count(player, "PoliceJoin", tostring(ProgressionService:GetRank(player)))
	print(`[Team] {player.Name} joined the police ({TeamService:PoliceCount()} on duty)`)
	return true, nil
end

function TeamService:Leave(player: Player, why: string?)
	if not TeamService:IsPolice(player) then
		return
	end
	player.Team = criminals
	player:SetAttribute("Police", false)
	dutySeconds[player] = nil
	despawnCruiser(player)
	WeaponService:RefreshTools(player)
	Notify.send(player, why or "Off duty", "info")
	print(`[Team] {player.Name} left the police`)
end

local function onStrike(cop: Player, reason: string)
	if not TeamService:IsPolice(cop) then
		return
	end
	local now = os.clock()
	if now - (lastStrike[cop] or -math.huge) < STRIKE_GAP then
		return
	end
	lastStrike[cop] = now
	local fine = EconomyService:SpendUpTo(cop, Economy.police.strikeFine, "strike")
	local list, banned = PoliceLogic.strike(strikes[cop] or {}, now)
	strikes[cop] = list
	print(`[Team] strike for {cop.Name} ({reason}): {#list}/{PoliceLogic.strikesToBan}, fined ${fine}`)
	local data = DataService:GetData(cop)
	if banned and data then
		strikes[cop] = {}
		data.copBanUntil = os.time() + PoliceLogic.banSeconds
		TeamService:Leave(cop, "Three strikes: off the force for 15 minutes")
	else
		Notify.send(cop, `Strike {#list}/{PoliceLogic.strikesToBan}: you {reason} (-${fine})`, "bad")
	end
end

local function spawnCruiser(player: Player)
	local root = rootOf(player)
	if
		not TeamService:IsPolice(player)
		or root == nil
		or player:GetAttribute("Jailed") == true
		or player:GetAttribute("Downed") == true
	then
		return
	end
	local cf = RoadSpot.near(root.Position, CRUISER_RANGE)
	if cf == nil then
		Notify.send(player, "Get closer to a road", "bad")
		return
	end
	despawnCruiser(player)
	local car = VehicleService:Spawn("HaldenSentinel", cf, nil, {
		attributes = { PoliceCruiser = true, PoliceUnit = true, OwnerUserId = player.UserId },
	})
	CollectionService:AddTag(car, "PoliceUnit")
	cruisers[player] = car
	-- Only its cop drives it.
	VehicleService:SetPrompt(car, function(who: Player)
		if who == player and TeamService:IsPolice(who) then
			VehicleService:Sit(car, who)
		end
	end, "Drive")
	VehicleService:Sit(car, player)
end

local function deploySpikes(player: Player)
	local root = rootOf(player)
	if not TeamService:IsPolice(player) or root == nil or player:GetAttribute("Downed") == true then
		return
	end
	local now = os.clock()
	local wait = SPIKE_EVERY - (now - (lastSpikes[player] or -math.huge))
	if wait > 0 then
		Notify.send(player, `Spike strip ready in {math.ceil(wait)} s`, "info")
		return
	end
	lastSpikes[player] = now
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.zAxis -- facing straight up or down: any flat direction will do
	end
	local ahead = if root.AssemblyLinearVelocity.Magnitude > 20 then -20 else 12 -- moving: drop it behind
	local point = Vector3.new(root.Position.X, 0.25, root.Position.Z) + look.Unit * ahead
	PoliceAIService:PlaceSpikes(point, Vector3.new(-look.Z, 0, look.X))
	Notify.send(player, "Spike strip down", "info")
end

local function blips()
	local wanted = HeatService:GetWanted()
	for _, p in Players:GetPlayers() do
		local list = {}
		local mine = rootOf(p)
		if TeamService:IsPolice(p) then
			for _, w in wanted do
				local r = if w.player ~= p then rootOf(w.player) else nil
				if r and (w.level >= 2 or (mine and (r.Position - mine.Position).Magnitude <= HEAT1_RADIUS)) then
					table.insert(
						list,
						{ kind = "wanted", x = math.round(r.Position.X), z = math.round(r.Position.Z), heat = w.level }
					)
				end
			end
		end
		local crew = p:GetAttribute("Crew")
		if type(crew) == "string" and crew ~= "" then
			for _, other in Players:GetPlayers() do
				local r = if other ~= p and other:GetAttribute("Crew") == crew then rootOf(other) else nil
				if r then
					table.insert(
						list,
						{ kind = "crew", x = math.round(r.Position.X), z = math.round(r.Position.Z), heat = 0 }
					)
				end
			end
		end
		if #list > 0 or (blipCount[p] or 0) > 0 then
			Net.fireClient("Blips", p, list)
		end
		blipCount[p] = #list
	end
end

local function dutyPay()
	local anyWanted = #HeatService:GetWanted() > 0
	for player, seconds in dutySeconds do
		if player.Parent ~= Players then
			dutySeconds[player] = nil
		elseif anyWanted then
			seconds += 1
			if seconds >= 60 then
				seconds -= 60
				EconomyService:Grant(player, Economy.police.dutyPayPerMinute, "duty")
				Notify.send(player, `Duty pay +${Economy.police.dutyPayPerMinute}`, "good")
			end
			dutySeconds[player] = seconds
		end
	end
end

function TeamService:Init()
	criminals = ensureTeam("Criminals", BrickColor.new("Deep orange"))
	police = ensureTeam("Police", BrickColor.new("Bright blue"))
	PoliceEvents.strike:Connect(onStrike)
	Net.onServerEvent("SetTeam", function(player: Player, team: string)
		if team == "Police" then
			local ok, why = TeamService:Join(player)
			if not ok then
				Notify.send(player, why or "Can't join the police", "bad")
			end
		elseif team == "Criminals" then
			TeamService:Leave(player)
		end
	end)
	Net.onServerEvent("SpawnCruiser", spawnCruiser)
	Net.onServerEvent("DeploySpikes", deploySpikes)
	local function setup(player: Player)
		player.Team = criminals
		player:SetAttribute("Police", false)
		player.CharacterAdded:Connect(function()
			if TeamService:IsPolice(player) then
				task.delay(0.3, function()
					if TeamService:IsPolice(player) and player:GetAttribute("Jailed") ~= true then
						placeAt(player, "PoliceSpawn")
					end
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		despawnCruiser(player)
		strikes[player] = nil
		lastStrike[player] = nil
		dutySeconds[player] = nil
		lastSpikes[player] = nil
		blipCount[player] = nil
	end)
end

function TeamService:Start()
	for _, desk in CollectionService:GetTagged("PoliceStation") do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
		prompt.ActionText = "Police duty"
		prompt.ObjectText = (desk:GetAttribute("Label") :: string?) or "Police"
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = desk
		prompt.Triggered:Connect(function(player: Player)
			if TeamService:IsPolice(player) then
				TeamService:Leave(player)
			else
				local ok, why = TeamService:Join(player)
				if not ok then
					Notify.send(player, why or "Can't join the police", "bad")
				end
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			dutyPay()
			blips()
		end
	end)
end

return TeamService
