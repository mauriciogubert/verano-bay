--!strict
-- Wanted stars: 0-5 per player, and a sixth nobody is told about (Config.Heat). Crimes raise it (Logic.Heat). While no
-- police unit can see the player, an evade timer runs; when it ends Heat drops to 0.
-- Police sight comes from a provider PoliceAIService registers, so this service
-- doesn't depend on it. Crimes the police don't see come through WitnessService.
--
-- Player attributes for the HUD: Heat, HeatSeen (bool), HeatEvade (seconds left),
-- SearchX, SearchZ, SearchR (the search circle while evading), and what the police know:
-- Know_seen (in sight now), Know_clothes, Know_face, Know_car: only what still fits the player (Logic.Heat.givesAway).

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

type State = {
	level: number,
	seen: boolean,
	evadeLeft: number,
	lastSeen: Vector3?,
	clothes: string?, -- the player's Dress attribute as it was when somebody saw them
	unsure: number, -- seconds an officer has been looking at somebody they don't recognise
	face: boolean,
	car: Model?, -- the car they are looking for
	watched: number, -- seconds in sight
	atLevel: number, -- seconds in sight at this level
	officers: number, -- killed in this pursuit
	carnage: number, -- points towards the sixth star
}
export type Told = { face: boolean?, car: boolean? } -- what a caller could describe

local HeatService = {}

-- Fires (player, newLevel, oldLevel).
HeatService.Changed = Signal.new()

local states: { [Player]: State } = {}
local sightProvider: ((player: Player, pos: Vector3) -> boolean)? = nil

local function stateOf(player: Player): State
	local s = states[player]
	if s == nil then
		s = {
			level = 0,
			seen = false,
			evadeLeft = 0,
			lastSeen = nil,
			clothes = nil,
			unsure = 0,
			face = false,
			car = nil,
			watched = 0,
			atLevel = 0,
			officers = 0,
			carnage = 0,
		}
		states[player] = s
	end
	return s
end

-- The car this player sits in.
local function carOf(player: Player): Model?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return if seat then seat:FindFirstAncestorWhichIsA("Model") else nil
end

local function known(s: State): HeatLogic.Known
	return { dress = s.clothes, face = s.face, car = s.car }
end
local function now(player: Player): HeatLogic.Now
	return {
		dress = (player:GetAttribute("Dress") :: string?) or "",
		masked = player:GetAttribute("Masked") == true,
		car = carOf(player),
	}
end

local function publish(player: Player, s: State)
	local clothes, face, car = HeatLogic.givesAway(known(s), now(player))
	player:SetAttribute("Know_seen", s.level > 0 and s.seen)
	player:SetAttribute("Know_clothes", clothes)
	player:SetAttribute("Know_face", face)
	player:SetAttribute("Know_car", car or (s.car ~= nil and carOf(player) == nil))
	player:SetAttribute("Heat", s.level)
	player:SetAttribute("HeatSeen", s.seen)
	player:SetAttribute("HeatEvade", if s.evadeLeft == math.huge then 0 else math.ceil(s.evadeLeft))
	if s.level > 0 and s.level <= HeatConfig.shownLevel and not s.seen and s.lastSeen then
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
	s.atLevel, s.carnage = 0, 0
	if level > 0 then
		s.evadeLeft = HeatLogic.evadeSeconds(level, false)
	else
		s.evadeLeft = 0
		s.seen = false
		s.lastSeen = nil
		s.clothes, s.face, s.car, s.watched, s.officers, s.unsure = nil, false, nil, 0, 0, 0
	end
	publish(player, s)
	HeatService.Changed:Fire(player, level, old)
end

-- A crime the police know about: they saw it, or (told) somebody called it in and they still have to get there.
function HeatService:Crime(player: Player, kind: string, pos: Vector3?, told: Told?)
	if player:GetAttribute("Police") == true then
		return -- cops on duty don't get Heat
	end
	local s = stateOf(player)
	local level = HeatLogic.applyCrime(s.level, kind)
	if kind == "KnockdownPolice" then
		s.officers += 1
	end
	if s.level == HeatConfig.shownLevel then
		s.carnage += HeatLogic.carnage(kind)
	end
	s.lastSeen = pos or PlayerPositions.of(player) or s.lastSeen
	if told then
		s.seen = s.seen and s.level > 0
		s.clothes = now(player).dress
		s.face = s.face or (told.face == true and not now(player).masked)
		if told.car then
			s.car = carOf(player) or s.car
		end
	else
		s.seen = true
		s.clothes = now(player).dress
		s.car = carOf(player) or s.car
	end
	if level > s.level then
		setLevel(player, s, level)
		print(`[Heat] {player.Name}: {kind} -> Heat {level}`)
		if level > HeatConfig.shownLevel then
			Notify.send(player, "There is no turning back now.", "doom")
		else
			Notify.send(
				player,
				if told
					then "The police are on their way."
					elseif kind == "Fleeing" then "You didn't stop. They're done asking."
					else "The police saw that.",
				"heat"
			)
		end
	else
		s.evadeLeft = HeatLogic.evadeSeconds(s.level, false)
	end
	if told then
		s.evadeLeft += HeatConfig.dispatchSeconds
	end
	publish(player, s)
end

-- Whether a police unit has this player in sight right now, wanted or not.
function HeatService:PoliceSee(player: Player): boolean
	local pos = PlayerPositions.of(player)
	return pos ~= nil and sightProvider ~= nil and (sightProvider :: any)(player, pos)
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
		local seen = s.level > HeatConfig.shownLevel or (sightProvider ~= nil and (sightProvider :: any)(player, pos))
		local looks = now(player)
		if seen and not s.seen and s.level <= HeatConfig.shownLevel and not HeatLogic.recognised(known(s), looks) then
			-- Somebody else, as far as this officer can tell.
			s.unsure += dt
			seen = s.unsure >= HeatConfig.recogniseSeconds
		elseif not seen then
			s.unsure = math.max(0, s.unsure - dt * 0.5)
		end
		s.seen = seen
		if seen then
			s.unsure = 0
			s.lastSeen = pos
			s.clothes = looks.dress
			if not looks.masked then
				s.watched += dt
			end
			s.atLevel += dt
			local more = HeatLogic.escalate(s.level, s.atLevel, s.officers, s.carnage)
			if more then
				HeatService:Crime(player, more, pos)
			end
			s.face = s.face or s.watched > 4
			s.car = carOf(player) or s.car
			s.evadeLeft = HeatLogic.evadeSeconds(s.level, false)
		else
			local factor = if Zones.find("Hideout", pos) then HeatConfig.hideoutFactor else 1
			factor *= HeatLogic.lostFactor(known(s), looks)
			-- Not while an officer is still wondering who that is.
			if s.unsure <= 0 then
				s.evadeLeft -= dt * factor
			end
			if s.evadeLeft <= 0 then
				local level = s.level
				setLevel(player, s, 0)
				print(`[Heat] {player.Name} evaded Heat {level}`)
				Notify.send(player, "You lost them.", "good")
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
