--!strict
-- ArrestService (GAME_PROMPT 7.4 and 7.5): AI busts and the timer-only jail.
--   On foot: within 6 studs of an AI officer for 2.5 s.
--   In a car: below 3 studs/s for 3 s with an AI police car within 12 studs.
--   Downed by police while wanted: HealthService calls Bust directly.
-- A bust confiscates the bag, clears Heat and sends the player to a cell in the
-- Verano Bay Prison for 30 + 15 x Heat seconds. Release puts them outside the gate.
--
-- Player police (Phase 4): every wanted player carries an "Arrest" prompt (tag
-- CuffPrompt; clients hide it unless they're police). A cop can cuff a suspect who is
-- stunned, downed, or sitting in a car slower than 3 studs/s. A player arrest pays
-- the cop the bounty (Logic/Police); a re-arrested jail escapee pays double.
--
-- Breaking out is done on foot: PrisonService opens the ways (fuse box door, cracked wall, storm drain, rope, keycard)
-- and an inmate who gets past the walls (Logic/Prison.outside) is out. That is at least Heat 1 and marks the player
-- Escaped, so a re-arrest pays the cop double. A player cop inside the walls can send back an inmate who is breaking
-- out or carries something forbidden.
--
-- Player attributes: Jailed (bool), JailUntil (server time), Escaped (bool), Escaping (server time until which the
-- officers are after them), Cutters, SheetRope, Keycard (Logic/Prison.ITEMS).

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
local GarageService = require(script.Parent.GarageService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)
local Prison = require(ReplicatedStorage.Shared.Logic.Prison)

local CAUGHT_PENALTY = 20
local ESCAPING_SECONDS = 25
local PLACED_GRACE = 2.5
local BOUNTY_WINDOW = 600 -- seconds a cop:suspect pair is paid the full bounty only once

local ArrestService = {}

local footTimer: { [Player]: number } = {}
local carTimer: { [Player]: number } = {}
local jailedUntil: { [Player]: number } = {}
local placedAt: { [Player]: number } = {} -- when they were last put in a cell
local nextCell = 0
local cuffPrompts: { [Player]: ProximityPrompt } = {}
local lastBounty: { [string]: number } = {} -- "copUserId:suspectUserId" -> os.clock() of the last bounty

local CUFF_SPEED = 3
local CUFF_RANGE = 10
local CHEST = Vector3.new(0, 2, 0) -- over the furniture: nobody is caught through a safehouse wall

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
	placedAt[player] = os.clock()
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
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character then
		if root then
			root.Anchored = false
		end
		character:PivotTo(spot.CFrame + Vector3.new(0, 2, 0))
	end
end

local function empty(player: Player)
	player:SetAttribute("Escaping", nil)
	for _, item in Prison.ITEMS do
		player:SetAttribute(item, nil)
	end
end

function ArrestService:Breaking(player: Player): boolean
	return ((player:GetAttribute("Escaping") :: number?) or 0) > Workspace:GetServerTimeNow()
end

function ArrestService:Carries(player: Player): boolean
	for _, item in Prison.ITEMS do
		if player:GetAttribute(item) == true then
			return true
		end
	end
	return false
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
	empty(player)
	placedAt[player] = os.clock()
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
		-- the bag share: no per-Heat bounty, no escapee bonus (alt-account farm).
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
	GarageService:Impound(player)
	footTimer[player] = nil
	carTimer[player] = nil
	local sentence = HeatLogic.sentence(heat)
	ArrestService:Jail(player, sentence)
	print(`[Arrest] {player.Name} busted ({how}) at Heat {heat}: {sentence} s, bag ${confiscated} confiscated`)
	Notify.send(player, `Busted! {sentence} s in Verano Bay Prison`, "bad")
	if confiscated > 0 then
		Notify.send(player, `Bag confiscated: ${confiscated}`, "bad")
	end
end

local function release(player: Player)
	jailedUntil[player] = nil
	empty(player)
	player:SetAttribute("Jailed", false)
	player:SetAttribute("JailUntil", 0)
	placeAt(player, "JailExit", 1)
	Notify.send(player, "You're out. Stay out of trouble.", "info")
	print(`[Arrest] {player.Name} released`)
end

-- A cop's cuffs: true if this suspect can be cuffed right now.
local function cuffable(suspect: Player): boolean
	if player_jailed(suspect) then
		return ArrestService:Breaking(suspect) or ArrestService:Carries(suspect)
	end
	if HeatService:GetHeat(suspect) <= 0 then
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
	if PlayerPositions.walled(a.Position + CHEST, b.Position + CHEST) then
		return
	end
	if player_jailed(suspect) then
		if cuffable(suspect) then
			ArrestService:Caught(suspect, `{cop.DisplayName} took you back.`)
			local key = `back:{cop.UserId}`
			local paid = os.clock() - (lastBounty[key] or -math.huge) > 60
			if paid then
				lastBounty[key] = os.clock()
				EconomyService:Grant(cop, 250, "bounty")
			end
			Notify.send(cop, `{suspect.DisplayName} is back in the cell` .. (if paid then ": +$250" else ""), "good")
		end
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
		local want = root ~= nil
			and (
				if player_jailed(player)
					then ArrestService:Breaking(player) or ArrestService:Carries(player)
					else HeatService:GetHeat(player) > 0
			)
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
		-- Not from underneath a helicopter.
		local level = root ~= nil and math.abs(root.Position.Y - pos.Y) < 14
		if root and level and not u.leaving and flat(root.Position - pos).Magnitude <= gap + 10 then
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
					and not PlayerPositions.walled(oroot.Position + CHEST, root.Position + CHEST)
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
			placedAt[player] = os.clock()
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
		placedAt[player] = nil
	end)
end

-- Breaking out ------------------------------------------------------------------------------------------------------

local function backToCell(player: Player, why: string)
	if jailedUntil[player] == nil then
		return
	end
	jailedUntil[player] += CAUGHT_PENALTY
	player:SetAttribute("JailUntil", ((player:GetAttribute("JailUntil") :: number?) or 0) + CAUGHT_PENALTY)
	empty(player)
	placeAt(player, "JailCell", player:GetAttribute("JailCell") :: number?)
	Notify.send(player, `{why} +{CAUGHT_PENALTY} s`, "bad")
	print(`[Arrest] {player.Name} caught escaping ({why})`)
end

local function escape(player: Player)
	jailedUntil[player] = nil
	-- Escaped before Jailed: PrisonService tells an escape from a release by it when Jailed changes.
	player:SetAttribute("Escaped", true)
	player:SetAttribute("Jailed", false)
	player:SetAttribute("JailUntil", 0)
	empty(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	HeatService:Crime(player, "JailEscape", if root then root.Position else nil)
	Notify.send(player, "You're out. Lose the cops!", "heat")
	Analytics.count(player, "JailEscape", nil)
	print(`[Arrest] {player.Name} escaped the prison`)
end

-- For PrisonService: jobs, officers and the ways out.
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

-- Somebody saw or heard the start of a breakout: the officers come running for a while.
function ArrestService:MarkBreaking(player: Player)
	if jailedUntil[player] then
		player:SetAttribute("Escaping", Workspace:GetServerTimeNow() + ESCAPING_SECONDS)
	end
end

-- 5 Hz: who has got past the walls, and who turned up somewhere else altogether.
local function wallTick(yard: BasePart)
	local now = os.clock()
	for player in jailedUntil do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or now - (placedAt[player] or 0) < PLACED_GRACE then
			continue
		end
		local at = yard.CFrame:PointToObjectSpace(root.Position)
		if Prison.outside(at) then
			escape(player)
		elseif math.abs(at.X) >= Prison.LOST or math.abs(at.Z) >= Prison.LOST or at.Y < -40 then
			placeAt(player, "JailCell", player:GetAttribute("JailCell") :: number?)
		end
	end
end

function ArrestService:Start()
	local map = Workspace:FindFirstChild("Map")
	local lockup = map and map:FindFirstChild("Lockup")
	local yard = lockup and lockup:FindFirstChild("Yard")
	if yard and yard:IsA("BasePart") then
		task.spawn(function()
			while true do
				task.wait(0.2)
				wallTick(yard)
			end
		end)
	end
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
