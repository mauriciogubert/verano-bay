--!strict
-- HealthService (GAME_PROMPT 7.6): player health, armor, the downed state and respawns.
--   * Limb health (Logic/Limbs, Util/Body): each limb has its own. A broken arm or leg stops working until it is healed;
--     head or chest at zero downs you. Limbs regenerate to half after 8 s without damage, broken ones much later.
--     Worn armor soaks what hits its own region: head, chest, arms or legs (Logic/Armor).
--   * Our damage never takes Humanoid.Health to 0. At 0 the player is downed instead:
--     the body goes limp (Util.Ragdoll; whatever did it may fling it), the bag drops,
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
-- Player attributes: Downed, ProtectedUntil (server time), and per region of armor what is
-- left of it and its cap (Armor.ATTRIBUTE, Armor.CAP_ATTRIBUTE; the caps come from worn gear through InventoryService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Armor = require(ReplicatedStorage.Shared.Logic.Armor)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local Body = require(ReplicatedStorage.Shared.Util.Body)
local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)
local ArrestService = require(script.Parent.ArrestService)
local R6Character = require(script.Parent.Parent.Util.R6Character)
local BagService = require(script.Parent.BagService)
local EconomyService = require(script.Parent.EconomyService)
local HeatService = require(script.Parent.HeatService)
local Notify = require(script.Parent.Parent.Util.Notify)
local WitnessService = require(script.Parent.WitnessService)

local DOWNED_SECONDS = 12
local SPAWN_ATTEMPTS = 3
local SPAWN_RETRY_SECONDS = 1
local SPAWN_GIVE_UP_SECONDS = 5 -- after every attempt failed, the wait before the next round
local DIED_SECONDS = 5
local PROTECT_SECONDS = 20
local HOSPITAL_FEE = Economy.hospitalFee

type State = {
	lastDamage: number,
	armor: Armor.Pools,
	armorCap: Armor.Pools,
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
		s = {
			lastDamage = 0,
			armor = Armor.none(),
			armorCap = Armor.none(),
			downed = false,
			policeDown = false,
			protectedUntil = 0,
			respawning = false,
		}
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
	for _, region in Armor.REGIONS do
		player:SetAttribute(Armor.ATTRIBUTE[region], s.armor[region])
		player:SetAttribute(Armor.CAP_ATTRIBUTE[region], s.armorCap[region])
	end
	player:SetAttribute("ProtectedUntil", s.protectedUntil)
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
	s.armor = Armor.none()
	-- Nothing else spawns characters (CharacterAutoLoads is off), so a failed build is tried again.
	local ok = false
	for attempt = 1, SPAWN_ATTEMPTS do
		local err: any
		ok, err = pcall(function()
			R6Character.spawn(player) -- always R6, dressed by LookService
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
	humanoid.BreakJointsOnDeath = false
	Body.setup(character, "player")
	humanoid.Health = humanoid.MaxHealth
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
	s.armor = Armor.none()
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
	Ragdoll.limp(character)
	root.AssemblyLinearVelocity += Vector3.new(0, 8, 0)
	if not s.policeDown then
		BagService:Drop(player, root.Position)
	end
	print(`[Health] {player.Name} downed ({source}){if s.policeDown then ", jail next" else ""}`)
	Notify.send(player, "You're down", "bad")
	if attacker ~= nil and attacker ~= player and attacker.Parent == Players then
		Net.fireClient("DownedFeed", attacker, player.DisplayName)
		if attacker:GetAttribute("Police") ~= true and player:GetAttribute("Police") ~= true then
			WitnessService:Report(attacker, "KnockdownCivilian", root.Position)
		end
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

-- Applies damage from `source` ("gun" | "police" | ...) to `limb`, or shared out by the source without one, and
-- returns what got past the armor. Headshot multipliers are the caller's job.
function HealthService:Damage(
	player: Player,
	amount: number,
	source: string,
	attacker: Player?,
	_headshot: boolean?,
	limb: string?
): number
	local s = stateOf(player)
	local humanoid = humanoidOf(player)
	if humanoid == nil or humanoid.Health <= 0 or s.downed or s.respawning or amount <= 0 then
		return 0
	end
	if player:GetAttribute("NeedsLook") == true or player:GetAttribute("Jailed") == true or Workspace:GetServerTimeNow() < s.protectedUntil then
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
	local character = player.Character :: Model
	local limbs = Body.of(character)
	local toHealth, dead = 0, false
	for name, share in if limb then { [limb] = amount } else Limbs.split(source, amount, math.random()) do
		if source ~= "fall" then
			share = Armor.absorb(s.armor, name, share)
		end
		toHealth += share
		dead = Limbs.hit(limbs, name, share) or dead
	end
	Body.publish(character)
	s.lastDamage = os.clock()
	player:SetAttribute("HurtAt", Workspace:GetServerTimeNow()) -- closes the inventory
	if dead then
		if hitCop and attacker then
			HeatService:Crime(attacker, "KnockdownPolice", nil)
		end
		down(player, source, attacker)
	end
	publish(player, s)
	return toHealth
end

function HealthService:IsDowned(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.downed
end

-- Bowls a standing player over without downing them: limp and flying for `seconds`, then back on their feet.
function HealthService:Tumble(player: Player, velocity: Vector3, spin: number, seconds: number)
	local s = stateOf(player)
	local character = player.Character
	local humanoid = humanoidOf(player)
	if
		character == nil
		or humanoid == nil
		or humanoid.Health <= 0
		or s.downed
		or s.respawning
		or Ragdoll.isLimp(character)
	then
		return
	end
	player:SetAttribute("StunnedUntil", Workspace:GetServerTimeNow() + seconds)
	Ragdoll.fling(character, velocity, spin)
	task.delay(seconds, function()
		if player.Character ~= character or s.downed or humanoid.Health <= 0 then
			return
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil then
			return
		end
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
		local at = root.Position + Vector3.new(0, 2.5, 0)
		Ragdoll.restore(character)
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") then
				part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			end
		end
		character:PivotTo(CFrame.lookAt(at, at + look))
		if root:CanSetNetworkOwnership() then
			root:SetNetworkOwner(player)
		end
	end)
end

-- Firing a weapon ends spawn protection.
function HealthService:EndProtection(player: Player)
	local s = stateOf(player)
	if s.protectedUntil > 0 then
		s.protectedUntil = 0
		publish(player, s)
	end
end

-- What is left of the armor, by region (a copy).
function HealthService:GetArmor(player: Player): Armor.Pools
	return table.clone(stateOf(player).armor)
end

function HealthService:IsArmorFull(player: Player): boolean
	local s = stateOf(player)
	return Armor.isFull(s.armor, s.armorCap)
end

-- What the worn gear can hold and what is in it now.
function HealthService:SetArmor(player: Player, armor: Armor.Pools, caps: Armor.Pools)
	local s = stateOf(player)
	s.armorCap = table.clone(caps)
	for _, region in Armor.REGIONS do
		s.armor[region] = math.clamp(armor[region] or 0, 0, caps[region] or 0)
	end
	publish(player, s)
end

-- Gives `amount` back to every piece worn.
function HealthService:RepairArmor(player: Player, amount: number)
	local s = stateOf(player)
	Armor.repair(s.armor, s.armorCap, amount)
	publish(player, s)
end

-- Gives `amount` percent back to every limb of a living, standing player. Returns whether it could.
function HealthService:Heal(player: Player, amount: number): boolean
	local s = stateOf(player)
	local humanoid = humanoidOf(player)
	if humanoid == nil or humanoid.Health <= 0 or s.downed or s.respawning then
		return false
	end
	local character = player.Character :: Model
	Limbs.heal(Body.of(character), amount)
	Body.publish(character)
	return true
end

-- A bandage on one broken arm or leg. Returns whether it was broken.
function HealthService:Bandage(player: Player, limb: string): boolean
	local s = stateOf(player)
	local character = player.Character
	local humanoid = humanoidOf(player)
	if character == nil or humanoid == nil or humanoid.Health <= 0 or s.downed or s.respawning then
		return false
	end
	local done = Limbs.bandage(Body.of(character), limb)
	Body.publish(character)
	return done
end

function HealthService:IsUnhurt(player: Player): boolean
	return player.Character == nil or Limbs.isFull(Body.of(player.Character :: Model))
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
			local idle = now - s.lastDamage
			if s.downed or s.respawning or idle < Limbs.REGEN_DELAY then
				continue
			end
			local character = player.Character
			local humanoid = humanoidOf(player)
			if character and humanoid and humanoid.Health > 0 and Limbs.regen(Body.of(character), step, idle) then
				Body.publish(character)
			end
		end
	end)
end

return HealthService
