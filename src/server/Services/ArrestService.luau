--!strict
-- ArrestService (GAME_PROMPT 7.4 and 7.5): AI busts and the timer-only jail.
--   On foot: within 6 studs of an AI officer for 2.5 s.
--   In a car: below 3 studs/s for 3 s with an AI police car within 12 studs.
--   Downed by police while wanted: HealthService calls Bust directly.
-- A bust confiscates the bag, clears Heat and sends the player to a cell in the
-- Verano County Lockup for 30 + 15 x Heat seconds. Release puts them outside the gate.
--
-- Player police (Phase 4): every wanted player carries an "Arrest" prompt (tag
-- CuffPrompt; clients hide it unless they're police). A cop can cuff a suspect who is
-- stunned, downed, or sitting in a car slower than 3 studs/s. A player arrest pays
-- the cop the bounty (Logic/Police); a re-arrested jail escapee pays double.
--
-- The escape (GAME_PROMPT 7.5): pry the vent in your cell (hold 6 s), crawl the duct to
-- the laundry room, cross the yard while the searchlight sweeps it (caught = back to
-- the cell, +20 s), climb the wall in the far corner (hold 3 s). Escaping gives at
-- least Heat 1 and marks the player Escaped, so a re-arrest pays the cop double.
--
-- Player attributes: Jailed (bool), JailUntil (server time), Escaped (bool),
-- Escaping ("duct" | "yard" | nil).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local HeatLogic = require(ReplicatedStorage.Shared.Logic.Heat)
local PoliceLogic = require(ReplicatedStorage.Shared.Logic.Police)
local Police = require(ReplicatedStorage.Shared.Config.Police)
local BagService = require(script.Parent.BagService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local Zones = require(script.Parent.Parent.Util.Zones)

local CAUGHT_PENALTY = 20
local VENT_HOLD = 6
local WALL_HOLD = 3
local BOUNTY_WINDOW = 600 -- seconds a cop:suspect pair is paid the full bounty only once

local ArrestService = {}

local footTimer: { [Player]: number } = {}
local carTimer: { [Player]: number } = {}
local jailedUntil: { [Player]: number } = {}
local nextCell = 0
local cuffPrompts: { [Player]: ProximityPrompt } = {}
local lastBounty: { [string]: number } = {} -- "copUserId:suspectUserId" -> os.clock() of the last bounty

local CUFF_SPEED = 3
local CUFF_RANGE = 10

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unseat(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	humanoid.Sit = false
end

local function placeAt(player: Player, tag: string, index: number?)
	local spots = CollectionService:GetTagged(tag)
	if #spots == 0 then
		warn(`[Arrest] no {tag} parts`)
		return
	end
	local want = ((index or 1) - 1) % #spots + 1
	local spot = spots[want] :: BasePart
	for _, s in spots do
		if s:GetAttribute("Cell") == want then
			spot = s :: BasePart
		end
	end
	local character = player.Character
	if character then
		character:PivotTo(spot.CFrame + Vector3.new(0, 2, 0))
	end
end

local function player_jailed(player: Player): boolean
	return jailedUntil[player] ~= nil
end

function ArrestService:IsJailed(player: Player): boolean
	return jailedUntil[player] ~= nil
end

-- Puts the player in a cell for `seconds`.
function ArrestService:Jail(player: Player, seconds: number)
	nextCell += 1
	local cell = nextCell
	jailedUntil[player] = os.clock() + seconds
	player:SetAttribute("Jailed", true)
	player:SetAttribute("JailCell", cell)
	player:SetAttribute("JailUntil", Workspace:GetServerTimeNow() + seconds)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		unseat(humanoid)
	end
	task.defer(placeAt, player, "JailCell", cell)
end

-- Busted: bag confiscated, Heat cleared, jail time from the Heat at arrest.
function ArrestService:Bust(player: Player, how: string, cop: Player?)
	if jailedUntil[player] then
		return
	end
	local heat = HeatService:GetHeat(player)
	local escaped = player:GetAttribute("Escaped") == true
	local bag = BagService:Take(player)
	local confiscated = bag
	if cop and cop ~= player and cop.Parent == Players and cop:GetAttribute("Police") == true then
		local pay
		pay, confiscated = PoliceLogic.bounty(bag, heat, escaped)
		-- The same cop arresting the same suspect again within the window only gets
		-- the bag share: no per-Heat bounty, no escapee bonus, no XP (alt-account farm).
		local now = os.clock()
		for pair, at in lastBounty do
			if now - at >= BOUNTY_WINDOW then
				lastBounty[pair] = nil
			end
		end
		local pairKey = `{cop.UserId}:{player.UserId}`
		local repeatArrest = lastBounty[pairKey] ~= nil
		lastBounty[pairKey] = now
		if repeatArrest then
			pay = math.floor(bag * Economy.police.bountyShare)
		end
		EconomyService:Grant(cop, pay, "bounty")
		if not repeatArrest then
			ProgressionService:AddXP(cop, Economy.police.arrestXpPerHeat * heat, "arrest")
		end
		local copData = DataService:GetData(cop)
		if copData then
			copData.stats.arrestsMade += 1
		end
		Analytics.count(cop, "Arrest", if escaped then "escapee" else "wanted")
		Notify.send(
			cop,
			`Arrested {player.Name}: +${pay}` .. (if escaped and not repeatArrest then " (escapee, double)" else ""),
			"good"
		)
		print(`[Arrest] {cop.Name} arrested {player.Name}: bounty ${pay} (bag ${bag}, Heat {heat}, escaped {escaped})`)
	end
	player:SetAttribute("Escaped", false)
	local data = DataService:GetData(player)
	if data then
		data.stats.timesBusted += 1
	end
	HeatService:Clear(player)
	PoliceAIService:Release(player)
	footTimer[player] = nil
	carTimer[player] = nil
	local sentence = HeatLogic.sentence(heat)
	ArrestService:Jail(player, sentence)
	print(`[Arrest] {player.Name} busted ({how}) at Heat {heat}: {sentence} s, bag ${confiscated} confiscated`)
	Notify.send(player, `Busted! {sentence} s in Verano County Lockup`, "bad")
	if confiscated > 0 then
		Notify.send(player, `Bag confiscated: ${confiscated}`, "bad")
	end
end

local function release(player: Player)
	jailedUntil[player] = nil
	player:SetAttribute("Escaping", nil)
	player:SetAttribute("Cutters", nil)
	player:SetAttribute("Jailed", false)
	player:SetAttribute("JailUntil", 0)
	placeAt(player, "JailExit", 1)
	Notify.send(player, "You're out. Stay out of trouble.", "info")
	print(`[Arrest] {player.Name} released`)
end

-- A cop's cuffs: true if this suspect can be cuffed right now.
local function cuffable(suspect: Player): boolean
	if player_jailed(suspect) or HeatService:GetHeat(suspect) <= 0 then
		return false
	end
	if suspect:GetAttribute("Downed") == true then
		return true
	end
	local stunned = suspect:GetAttribute("StunnedUntil")
	if type(stunned) == "number" and stunned > Workspace:GetServerTimeNow() then
		return true
	end
	local humanoid = suspect.Character and suspect.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat then
		local body = seat.AssemblyRootPart or seat
		return flat(body.AssemblyLinearVelocity).Magnitude < CUFF_SPEED
	end
	return false
end

local function onCuff(suspect: Player, cop: Player)
	if cop == suspect or cop:GetAttribute("Police") ~= true or cop:GetAttribute("Downed") == true then
		return
	end
	local a = cop.Character and cop.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local b = suspect.Character and suspect.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if a == nil or b == nil or (a.Position - b.Position).Magnitude > CUFF_RANGE then
		return
	end
	if not cuffable(suspect) then
		Notify.send(cop, "Stun them or stop their car first", "info")
		return
	end
	ArrestService:Bust(suspect, "cuffed", cop)
end

-- Keeps an Arrest prompt on every wanted, free suspect's root part.
local function syncCuffPrompts()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local want = root ~= nil and not player_jailed(player) and HeatService:GetHeat(player) > 0
		local prompt = cuffPrompts[player]
		if want and (prompt == nil or prompt.Parent ~= root) then
			if prompt then
				prompt:Destroy()
			end
			local made = Instance.new("ProximityPrompt")
			made.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
			made.Name = "CuffPrompt"
			made.ActionText = "Arrest"
			made.ObjectText = player.DisplayName
			made.HoldDuration = 1
			made.MaxActivationDistance = 8
			made.RequiresLineOfSight = false
			made.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
			CollectionService:AddTag(made, "CuffPrompt")
			made.Triggered:Connect(function(cop: Player)
				onCuff(player, cop)
			end)
			made.Parent = root
			cuffPrompts[player] = made
		elseif not want and prompt then
			prompt:Destroy()
			cuffPrompts[player] = nil
		end
		-- A jail escapee who loses all their Heat is no longer worth double.
		if
			player:GetAttribute("Escaped") == true
			and HeatService:GetHeat(player) <= 0
			and not player_jailed(player)
		then
			player:SetAttribute("Escaped", false)
		end
	end
end

local function policeCarsNear(pos: Vector3, gap: number): boolean
	for _, u in PoliceAIService:GetUnits() do
		local root = u.model.PrimaryPart
		if root and not u.leaving and flat(root.Position - pos).Magnitude <= gap + 10 then
			return true
		end
	end
	return false
end

local function tick(dt: number)
	local now = os.clock()
	for player, untilTime in jailedUntil do
		if player.Parent ~= Players then
			jailedUntil[player] = nil
		elseif now >= untilTime then
			release(player)
		end
	end
	syncCuffPrompts()
	local officers = PoliceAIService:GetOfficers()
	for _, w in HeatService:GetWanted() do
		local player = w.player
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if humanoid == nil or root == nil or humanoid.Health <= 0 or jailedUntil[player] then
			continue
		end
		local seat = humanoid.SeatPart
		if seat == nil then
			carTimer[player] = 0
			local near = false
			for _, officer in officers do
				local oroot = officer:FindFirstChild("HumanoidRootPart") :: BasePart?
				local ohum = officer:FindFirstChildOfClass("Humanoid")
				if
					oroot
					and ohum
					and ohum.Health > 0
					and (oroot.Position - root.Position).Magnitude <= Police.bustFootRadius
				then
					near = true
					break
				end
			end
			footTimer[player] = if near then (footTimer[player] or 0) + dt else 0
			if footTimer[player] >= Police.bustFootSeconds then
				ArrestService:Bust(player, "on foot")
			end
		else
			footTimer[player] = 0
			local body = seat.AssemblyRootPart or seat
			local slow = flat(body.AssemblyLinearVelocity).Magnitude < Police.bustCarSpeed
			local boxed = slow and policeCarsNear(body.Position, Police.bustCarGap)
			carTimer[player] = if boxed then (carTimer[player] or 0) + dt else 0
			if carTimer[player] >= Police.bustCarSeconds then
				ArrestService:Bust(player, "in a car")
			end
		end
	end
end

function ArrestService:Init()
	local function setup(player: Player)
		player:SetAttribute("Jailed", false)
		player:SetAttribute("JailUntil", 0)
		player.CharacterAdded:Connect(function()
			player:SetAttribute("Escaping", nil)
			if jailedUntil[player] then
				task.defer(placeAt, player, "JailCell", player:GetAttribute("JailCell") :: number?)
			end
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		jailedUntil[player] = nil
		footTimer[player] = nil
		carTimer[player] = nil
		cuffPrompts[player] = nil
	end)
end

-- The escape route ---------------------------------------------------------------

local function cellOf(player: Player): number
	local n = #CollectionService:GetTagged("JailCell")
	return ((((player:GetAttribute("JailCell") :: number?) or 1) - 1) % math.max(1, n)) + 1
end

local function near(player: Player, part: BasePart, range: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - part.Position).Magnitude <= range
end

local function backToCell(player: Player, why: string)
	if jailedUntil[player] == nil then
		return
	end
	jailedUntil[player] += CAUGHT_PENALTY
	player:SetAttribute("JailUntil", ((player:GetAttribute("JailUntil") :: number?) or 0) + CAUGHT_PENALTY)
	player:SetAttribute("Escaping", nil)
	player:SetAttribute("Cutters", nil)
	placeAt(player, "JailCell", player:GetAttribute("JailCell") :: number?)
	Notify.send(player, `{why} +{CAUGHT_PENALTY} s`, "bad")
	print(`[Arrest] {player.Name} caught escaping ({why})`)
end

local function escape(player: Player, outTag: string?)
	jailedUntil[player] = nil
	-- Escaped before Jailed: PrisonService tells an escape from a release by it when Jailed changes.
	player:SetAttribute("Escaped", true)
	player:SetAttribute("Jailed", false)
	player:SetAttribute("JailUntil", 0)
	player:SetAttribute("Escaping", nil)
	player:SetAttribute("Cutters", nil)
	placeAt(player, outTag or "JailWallOut", 1)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	HeatService:Crime(player, "JailEscape", if root then root.Position else nil)
	Notify.send(player, "You're out. Lose the cops!", "heat")
	Analytics.count(player, "JailEscape", nil)
	print(`[Arrest] {player.Name} escaped the Lockup`)
end

-- For PrisonService: jobs, officers and the service gate.
function ArrestService:Reduce(player: Player, seconds: number)
	local ends = jailedUntil[player]
	if ends then
		jailedUntil[player] = ends - seconds
		player:SetAttribute("JailUntil", ((player:GetAttribute("JailUntil") :: number?) or 0) - seconds)
	end
end

function ArrestService:Caught(player: Player, why: string)
	backToCell(player, why)
end

function ArrestService:Escape(player: Player, outTag: string)
	if jailedUntil[player] then
		escape(player, outTag)
	end
end

local function setupEscape()
	for _, vent in CollectionService:GetTagged("JailVent") do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
		prompt.ActionText = "Pry vent"
		prompt.ObjectText = "Vent"
		prompt.HoldDuration = VENT_HOLD
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = vent
		prompt.Triggered:Connect(function(player: Player)
			if jailedUntil[player] == nil or player:GetAttribute("Escaping") ~= nil then
				return
			end
			if vent:GetAttribute("Cell") ~= cellOf(player) or not near(player, vent :: BasePart, 12) then
				return
			end
			player:SetAttribute("Escaping", "duct")
			placeAt(player, "DuctSpot", cellOf(player))
			Notify.send(player, "Crawl west to the laundry room", "info")
		end)
	end
	for _, wall in CollectionService:GetTagged("JailWall") do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
		prompt.ActionText = "Climb wall"
		prompt.ObjectText = "Lockup wall"
		prompt.HoldDuration = WALL_HOLD
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = wall
		prompt.Triggered:Connect(function(player: Player)
			if jailedUntil[player] == nil or not near(player, wall :: BasePart, 12) then
				return
			end
			if player:GetAttribute("Escaping") == "yard" then
				escape(player)
			else
				Notify.send(player, "You need a sheet rope. Try your cell's vent.", "info")
			end
		end)
	end
end

-- 10 Hz: duct exit, the searchlight sweep and its catches.
local function escapeTick()
	local exit = CollectionService:GetTagged("DuctExit")[1] :: BasePart?
	local light = CollectionService:GetTagged("Searchlight")[1] :: Model?
	local beamDir: Vector3? = nil
	local pivotPos: Vector3? = nil
	if light and light.PrimaryPart then
		local period = (light:GetAttribute("Period") :: number?) or 12
		local angle = (Workspace:GetServerTimeNow() % period) / period * math.pi * 2
		pivotPos = light.PrimaryPart.Position
		light:PivotTo(CFrame.new(pivotPos :: Vector3) * CFrame.Angles(0, -angle, 0))
		beamDir = (light.PrimaryPart :: BasePart).CFrame.RightVector
	end
	for player in jailedUntil do
		local state = player:GetAttribute("Escaping")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if state == nil or root == nil then
			continue
		end
		if state == "duct" and exit and Zones.contains(exit, root.Position) then
			player:SetAttribute("Escaping", "yard")
			placeAt(player, "LaundryDrop", 1)
			Notify.send(player, "Rope! Climb the southwest wall, dodge the light", "info")
		elseif state == "yard" and light and beamDir and pivotPos then
			local range = (light:GetAttribute("Range") :: number?) or 150
			local half = math.rad((light:GetAttribute("HalfAngle") :: number?) or 7)
			local rel = flat(root.Position - pivotPos)
			if
				rel.Magnitude > 1
				and rel.Magnitude <= range
				and math.acos(math.clamp(rel.Unit:Dot(beamDir), -1, 1)) <= half
			then
				-- The light can't see through the laundry room or walls.
				-- hasSight lifts its start by 5 and its end by 3: the offsets cancel so the
				-- ray still runs from 18 studs above the pivot to the player's root.
				local from = pivotPos + Vector3.new(0, 13, 0)
				if PlayerPositions.hasSight(from, root.Position - Vector3.new(0, 3, 0)) then
					backToCell(player, "Caught in the searchlight!")
				end
			end
		end
	end
end

function ArrestService:Start()
	setupEscape()
	task.spawn(function()
		while true do
			task.wait(0.1)
			escapeTick()
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			tick(acc)
			acc = 0
		end
	end)
end

return ArrestService
