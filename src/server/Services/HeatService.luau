--!strict
-- Heat (GAME_PROMPT 7.4): 0-5 per player. Crimes raise it (Logic.Heat). While no
-- police unit can see the player, an evade timer runs; when it ends Heat drops to 0.
-- Police sight comes from a provider PoliceAIService registers, so this service
-- doesn't depend on it.
--
-- Player attributes for the HUD: Heat, HeatSeen (bool), HeatEvade (seconds left),
-- SearchX, SearchZ, SearchR (the search circle while evading).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HeatConfig = require(ReplicatedStorage.Shared.Config.Heat)
local HeatLogic = require(ReplicatedStorage.Shared.Logic.Heat)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.Progression)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local Zones = require(script.Parent.Parent.Util.Zones)
local ProgressionService = require(script.Parent.ProgressionService)

type State = { level: number, seen: boolean, evadeLeft: number, lastSeen: Vector3? }

local HeatService = {}

-- Fires (player, newLevel, oldLevel).
HeatService.Changed = Signal.new()

local states: { [Player]: State } = {}
local sightProvider: ((player: Player, pos: Vector3) -> boolean)? = nil

local function stateOf(player: Player): State
	local s = states[player]
	if s == nil then
		s = { level = 0, seen = false, evadeLeft = 0, lastSeen = nil }
		states[player] = s
	end
	return s
end

local function publish(player: Player, s: State)
	player:SetAttribute("Heat", s.level)
	player:SetAttribute("HeatSeen", s.seen)
	player:SetAttribute("HeatEvade", math.ceil(s.evadeLeft))
	if s.level > 0 and not s.seen and s.lastSeen then
		player:SetAttribute("SearchX", math.round(s.lastSeen.X))
		player:SetAttribute("SearchZ", math.round(s.lastSeen.Z))
		player:SetAttribute("SearchR", HeatLogic.searchRadius(s.level))
	else
		player:SetAttribute("SearchR", 0)
	end
end

local function setLevel(player: Player, s: State, level: number)
	local old = s.level
	if level == old then
		return
	end
	s.level = level
	if level > 0 then
		s.evadeLeft = HeatLogic.evadeSeconds(level, false)
	else
		s.evadeLeft = 0
		s.seen = false
		s.lastSeen = nil
	end
	publish(player, s)
	HeatService.Changed:Fire(player, level, old)
end

-- A crime the police know about (robberies) or that a witness reported.
function HeatService:Crime(player: Player, kind: string, pos: Vector3?)
	if player:GetAttribute("Police") == true then
		return -- cops on duty don't get Heat
	end
	local s = stateOf(player)
	local level = HeatLogic.applyCrime(s.level, kind)
	s.lastSeen = pos or PlayerPositions.of(player) or s.lastSeen
	s.seen = true
	if level > s.level then
		setLevel(player, s, level)
		print(`[Heat] {player.Name}: {kind} -> Heat {level}`)
		Notify.send(player, `Heat {level}`, "heat")
	else
		s.evadeLeft = HeatLogic.evadeSeconds(s.level, false)
		publish(player, s)
	end
end

function HeatService:GetHeat(player: Player): number
	local s = states[player]
	return if s then s.level else 0
end

function HeatService:GetLastSeen(player: Player): Vector3?
	local s = states[player]
	return if s then s.lastSeen else nil
end

function HeatService:IsSeen(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.seen
end

-- Every player with Heat > 0, highest first.
function HeatService:GetWanted(): { { player: Player, level: number } }
	local list = {}
	for player, s in states do
		if s.level > 0 and player.Parent == Players then
			table.insert(list, { player = player, level = s.level })
		end
	end
	table.sort(list, function(a, b)
		return a.level > b.level
	end)
	return list
end

-- Busted, jailed or switched teams: Heat to 0 with no evade reward.
function HeatService:Clear(player: Player)
	setLevel(player, stateOf(player), 0)
end

-- Debug and tests.
function HeatService:SetHeat(player: Player, level: number)
	local s = stateOf(player)
	s.lastSeen = PlayerPositions.of(player) or s.lastSeen
	s.seen = true
	setLevel(player, s, math.clamp(math.floor(level), 0, HeatConfig.maxLevel))
end

-- Police sight: called every tick for each wanted player.
function HeatService:SetSightProvider(fn: (player: Player, pos: Vector3) -> boolean)
	sightProvider = fn
end

local function tick(dt: number)
	for player, s in states do
		if s.level <= 0 then
			continue
		end
		local pos = PlayerPositions.of(player)
		if pos == nil then
			continue
		end
		local seen = sightProvider ~= nil and (sightProvider :: any)(player, pos)
		s.seen = seen
		if seen then
			s.lastSeen = pos
			s.evadeLeft = HeatLogic.evadeSeconds(s.level, false)
		else
			local factor = if Zones.find("Hideout", pos) then HeatConfig.hideoutFactor else 1
			s.evadeLeft -= dt * factor
			if s.evadeLeft <= 0 then
				local level = s.level
				setLevel(player, s, 0)
				print(`[Heat] {player.Name} evaded Heat {level}`)
				Notify.send(player, "You lost the cops", "good")
				ProgressionService:AddXP(player, ProgressionConfig.xp.EvadePerLevel * level, "evade")
				continue
			end
		end
		publish(player, s)
	end
end

function HeatService:Init()
	Players.PlayerAdded:Connect(function(player)
		publish(player, stateOf(player))
	end)
	for _, player in Players:GetPlayers() do
		publish(player, stateOf(player))
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

function HeatService:Start()
	local acc = 0
	local step = 1 / HeatConfig.tickHz
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= step then
			tick(acc)
			acc = 0
		end
	end)
end

return HeatService
