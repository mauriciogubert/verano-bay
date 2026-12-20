--!strict
-- HealthService (GAME_PROMPT 7.6): player health, armor, the downed state and respawns.
--   * 100 health; regenerates to 50 after 8 s without damage. Armor (0-50) soaks first.
--   * Our damage never takes Humanoid.Health to 0. At 0 the player is downed instead:
--     the body goes limp (R15 Avatar Joint Upgrade rigs: the AnimationConstraints are
--     switched off and their built-in BallSocketConstraints take over; R6 and older
--     rigs: each Motor6D gets a BallSocketConstraint), the bag drops,
--     and after 12 s they respawn: in jail if police downed them while wanted,
--     otherwise at St. Ines Medical Center for a $250 fee (never below $0), Heat cleared.
--   * Players.CharacterAutoLoads is off: this service spawns characters, always as R6 (Util/R6Character). A Humanoid
--     that dies some other way (the void) takes the same respawn path after 5 s.
--   * Spawn protection: no damage for 20 s after spawning, or until the player fires.
--   * Player vs player (Phase 4): passive players deal and take none; crew members
--     can't hurt each other; a player cop's downs count as police downs (jail, and the
--     cop gets the bounty); hitting a player cop is AttackPolice, downing one
--     KnockdownPolice.
--
-- Player attributes: Downed, ProtectedUntil (server time), Armor.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local WeaponsConfig = require(ReplicatedStorage.Shared.Config.Weapons)
local WeaponsLogic = require(ReplicatedStorage.Shared.Logic.Weapons)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local ArrestService = require(script.Parent.ArrestService)
local R6Character = require(script.Parent.Parent.Util.R6Character)
local BagService = require(script.Parent.BagService)
local EconomyService = require(script.Parent.EconomyService)
local HeatService = require(script.Parent.HeatService)
local Notify = require(script.Parent.Parent.Util.Notify)

local MAX_HEALTH = 100
local REGEN_TO = 50
local REGEN_DELAY = 8
local REGEN_PER_SECOND = 10
local DOWNED_SECONDS = 12
local SPAWN_ATTEMPTS = 3
local SPAWN_RETRY_SECONDS = 1
local SPAWN_GIVE_UP_SECONDS = 5 -- after every attempt failed, the wait before the next round
local DIED_SECONDS = 5
local PROTECT_SECONDS = 20
local HOSPITAL_FEE = Economy.hospitalFee

type State = {
	lastDamage: number,
	armor: number,
	downed: boolean,
	policeDown: boolean, -- downed by police while wanted
	downedBy: Player?, -- the player cop who downed them (gets the bounty)
	protectedUntil: number,
	respawning: boolean,
}

local HealthService = {}

local states: { [Player]: State } = {}

local function stateOf(player: Player): State
	local s = states[player]
	if s == nil then
		s = { lastDamage = 0, armor = 0, downed = false, policeDown = false, protectedUntil = 0, respawning = false }
		states[player] = s
	end
	return s
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function publish(player: Player, s: State)
	player:SetAttribute("Downed", s.downed)
	player:SetAttribute("Armor", s.armor)
	player:SetAttribute("ProtectedUntil", s.protectedUntil)
end

-- Makes the body go limp. The root joint stays, so the HumanoidRootPart rides along
-- with the torso.
local function ragdoll(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil then
		return
	end
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	for _, joint in character:GetDescendants() do
		-- Avatar Joint Upgrade rig: every joint already has a BallSocketConstraint
		-- sibling, so switching the AnimationConstraint off is the whole ragdoll.
		if joint:IsA("AnimationConstraint") and joint.Name ~= "Root" then
			joint.Enabled = false
			local socket = joint.Parent and joint.Parent:FindFirstChild(joint.Name .. "BallSocket")
			if socket and socket:IsA("BallSocketConstraint") then
				socket.Enabled = true
			elseif joint.Attachment0 and joint.Attachment1 then
				local made = Instance.new("BallSocketConstraint")
				made.Name = joint.Name .. "BallSocket"
				made.Attachment0 = joint.Attachment0
				made.Attachment1 = joint.Attachment1
				made.LimitsEnabled = true
				made.UpperAngle = 70
				made.Parent = joint.Parent
			end
			local part = joint.Parent
			if part and part:IsA("BasePart") then
				part.CanCollide = true
			end
		end
	end
	for _, motor in character:GetDescendants() do
		if
			motor:IsA("Motor6D")
			and motor.Part0
			and motor.Part1
			and motor.Name ~= "RootJoint"
			and motor.Name ~= "Root"
		then
			local a0 = Instance.new("Attachment")
			a0.Name = "RagdollA0"
			a0.CFrame = motor.C0
			a0.Parent = motor.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagdollA1"
			a1.CFrame = motor.C1
			a1.Parent = motor.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "Ragdoll"
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = 70
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -45
			socket.TwistUpperAngle = 45
			socket.Parent = motor.Part0
			motor.Enabled = false
			(motor.Part1 :: BasePart).CanCollide = true
		end
	end
	-- The server simulates the collapse, so the client can't stand the body back up.
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
	humanoid.PlatformStand = true
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	root.AssemblyLinearVelocity += Vector3.new(0, 8, 0)
end

local function spotFor(tag: string): CFrame?
	local spots = CollectionService:GetTagged(tag)
	if #spots == 0 then
		return nil
	end
	local spot = spots[math.random(1, #spots)] :: BasePart
	return spot.CFrame + Vector3.new(0, 3, 0)
end

-- Loads a fresh character and puts it where `where` says.
local function respawn(player: Player, where: string)
	local s = stateOf(player)
	if s.respawning or player.Parent ~= Players then
		return
	end
	s.respawning = true
	s.downed = false
	s.policeDown = false
	s.downedBy = nil
	s.armor = 0
	-- Nothing else spawns characters (CharacterAutoLoads is off), so a failed build is tried again.
	local ok = false
	for attempt = 1, SPAWN_ATTEMPTS do
		local err: any
		ok, err = pcall(function()
			R6Character.spawn(player) -- always R6, built from the player's avatar
		end)
		if ok or player.Parent ~= Players then
			break
		end
		warn(`[Health] spawn failed for {player.Name} (try {attempt} of {SPAWN_ATTEMPTS}): {err}`)
		task.wait(SPAWN_RETRY_SECONDS)
	end
	s.respawning = false
	if not ok then
		task.delay(SPAWN_GIVE_UP_SECONDS, respawn, player, where)
		return
	end
	if where == "hospital" then
		local cf = spotFor("HospitalSpawn")
		if cf and player.Character then
			player.Character:PivotTo(cf)
		end
	end
	-- "jail": ArrestService puts the new character back in its cell.
	publish(player, s)
end

local function onCharacter(player: Player, character: Model)
	local s = stateOf(player)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid == nil then
		return
	end
	humanoid.MaxHealth = MAX_HEALTH
	humanoid.Health = MAX_HEALTH
	humanoid.BreakJointsOnDeath = false
	s.downed = false
	s.lastDamage = 0
	s.protectedUntil = Workspace:GetServerTimeNow() + PROTECT_SECONDS
	publish(player, s)
	humanoid.Died:Connect(function()
		if player.Character ~= character or s.respawning then
			return
		end
		-- Died some other way (the void, a reset): same respawn path, shorter wait.
		-- Dying while downed changes nothing: a police down still ends in jail (and
		-- the cop's bounty), any other down still pays the hospital.
		local wasDowned, wasPoliceDown, cop = s.downed, s.policeDown, s.downedBy
		-- A wanted player who kills their own character is fleeing: it ends in a bust
		-- (bag confiscated), not a free Heat wipe at the hospital.
		local wasWanted = not wasDowned and HeatService:GetHeat(player) > 0
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and not s.downed and not wasWanted then
			BagService:Drop(player, root.Position)
		end
		s.downed = true
		publish(player, s)
		print(`[Health] {player.Name} died`)
		task.delay(DIED_SECONDS, function()
			if player.Character ~= character or player.Parent ~= Players then
				return
			end
			if ArrestService:IsJailed(player) then
				respawn(player, "jail")
			elseif wasPoliceDown then
				respawn(player, "jail")
				ArrestService:Bust(player, "downed", cop)
			elseif wasWanted then
				respawn(player, "jail")
				ArrestService:Bust(player, "fled", nil)
			else
				HeatService:Clear(player)
				local paid = if wasDowned then EconomyService:SpendUpTo(player, HOSPITAL_FEE, "hospital") else 0
				respawn(player, "hospital")
				if paid > 0 then
					Notify.send(player, `St. Ines Medical Center: ${paid} hospital bill`, "info")
				end
			end
		end)
	end)
end

local function down(player: Player, source: string, attacker: Player?)
	local s = stateOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil or s.downed then
		return
	end
	s.downed = true
	s.armor = 0
	s.policeDown = source == "police" and HeatService:GetHeat(player) > 0
	local cop = if s.policeDown and attacker and attacker:GetAttribute("Police") == true then attacker else nil
	s.downedBy = cop
	publish(player, s)
	-- Seated? Get out first so the ragdoll isn't welded to a car.
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local seat = humanoid.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	ragdoll(character)
	if not s.policeDown then
		BagService:Drop(player, root.Position)
	end
	print(`[Health] {player.Name} downed ({source}){if s.policeDown then ", jail next" else ""}`)
	Notify.send(player, "You're down", "bad")
	if attacker ~= nil and attacker ~= player and attacker.Parent == Players then
		Net.fireClient("DownedFeed", attacker, player.DisplayName)
	end
	task.delay(DOWNED_SECONDS, function()
		if player.Character ~= character or player.Parent ~= Players then
			return
		end
		if s.policeDown and not ArrestService:IsJailed(player) then
			respawn(player, "jail")
			ArrestService:Bust(player, "downed", cop)
		elseif ArrestService:IsJailed(player) then
			respawn(player, "jail")
		else
			HeatService:Clear(player)
			local paid = EconomyService:SpendUpTo(player, HOSPITAL_FEE, "hospital")
			respawn(player, "hospital")
			Notify.send(player, `St. Ines Medical Center: ${paid} hospital bill`, "info")
		end
	end)
end

-- Applies damage from `source` ("gun" | "police" | ...) and returns what reached
-- health. Armor soaks first; headshot multipliers are the caller's job.
function HealthService:Damage(
	player: Player,
	amount: number,
	source: string,
	attacker: Player?,
	_headshot: boolean?
): number
	local s = stateOf(player)
	local humanoid = humanoidOf(player)
	if humanoid == nil or humanoid.Health <= 0 or s.downed or s.respawning or amount <= 0 then
		return 0
	end
	if player:GetAttribute("Jailed") == true or Workspace:GetServerTimeNow() < s.protectedUntil then
		return 0
	end
	local hitCop = false
	if attacker then
		if player:GetAttribute("Passive") == true or attacker:GetAttribute("Passive") == true then
			return 0
		end
		-- Crew members can't hurt each other (cops are never crew-protected).
		local crew = player:GetAttribute("Crew")
		local eitherCop = player:GetAttribute("Police") == true or attacker:GetAttribute("Police") == true
		if not eitherCop and type(crew) == "string" and crew ~= "" and attacker:GetAttribute("Crew") == crew then
			return 0
		end
		-- Fighting another player blocks passive mode for a while (SocialService).
		local now = Workspace:GetServerTimeNow()
		player:SetAttribute("CombatAt", now)
		attacker:SetAttribute("CombatAt", now)
		if attacker:GetAttribute("Police") == true then
			source = "police"
		elseif player:GetAttribute("Police") == true then
			hitCop = true
			local root = humanoid.RootPart
			HeatService:Crime(attacker, "AttackPolice", if root then root.Position else nil)
		end
	end
	local toHealth, armorLeft = WeaponsLogic.applyArmor(amount, s.armor)
	s.armor = armorLeft
	s.lastDamage = os.clock()
	local after = humanoid.Health - toHealth
	if after <= 0 then
		humanoid.Health = 1 -- never 0 through our code: downed instead
		if hitCop and attacker then
			HeatService:Crime(attacker, "KnockdownPolice", nil)
		end
		down(player, source, attacker)
	else
		humanoid.Health = after
	end
	publish(player, s)
	return toHealth
end

function HealthService:IsDowned(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.downed
end

-- Firing a weapon ends spawn protection.
function HealthService:EndProtection(player: Player)
	local s = stateOf(player)
	if s.protectedUntil > 0 then
		s.protectedUntil = 0
		publish(player, s)
	end
end

function HealthService:GetArmor(player: Player): number
	return stateOf(player).armor
end

function HealthService:SetArmor(player: Player, armor: number)
	local s = stateOf(player)
	s.armor = math.clamp(armor, 0, WeaponsConfig.armorMax)
	publish(player, s)
end

function HealthService:Init()
	Players.CharacterAutoLoads = false
	local function setup(player: Player)
		local s = stateOf(player)
		publish(player, s)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		else
			task.spawn(respawn, player, "spawn")
		end
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		R6Character.forget(player)
	end)
end

function HealthService:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		local now = os.clock()
		for player, s in states do
			if s.downed or now - s.lastDamage < REGEN_DELAY then
				continue
			end
			local humanoid = humanoidOf(player)
			if humanoid and humanoid.Health > 0 and humanoid.Health < REGEN_TO then
				humanoid.Health = math.min(REGEN_TO, humanoid.Health + REGEN_PER_SECOND * step)
			end
		end
	end)
end

return HealthService
