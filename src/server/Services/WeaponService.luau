--!strict
-- WeaponService (GAME_PROMPT 7.6, 6.9): weapons as Tools, server-checked shots.
--   * Each owned weapon is a Tool in the Backpack. Rounds live in the save
--     (data.ammo[id], magazine included); the magazine count is session state.
--   * FireWeapon(id, origin, direction): owned and equipped, not seated, downed or
--     jailed; fire rate (interval x 0.8 for lag, plus a per-second bucket); origin within
--     6 studs of the Head; a unit direction; rounds in the magazine. The server re-casts
--     every bullet (shotgun pellets spread on the server) and applies the damage.
--   * Gunfire raises Heat: FireNearPolice within 300 studs of police; FirePublic through
--     pedestrian witnesses; AttackPolice for hitting police; KnockdownPolice for downing
--     an officer.
--
--   * On police duty (Phase 4) the tools are the police kit instead (stun gun, P9,
--     R12 at rank 10) with unlimited rounds. Cops can't hurt cops or police units; a
--     cop who hits a Heat-0 player or knocks down a pedestrian gets a strike instead.
--   * Passive players can't fire.
--
-- Tool attributes: WeaponId, Mag, Total. Player attribute: OwnedWeapons ("P9,MX").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Weapons)
local FxConfig = require(Shared.Config.Fx)
local Logic = require(Shared.Logic.Weapons)
local Crumple = require(Shared.Vehicles.Crumple)
local Net = require(Shared.Net.Net)
local RateLimiter = require(Shared.Net.RateLimiter)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local PedestrianService = require(script.Parent.PedestrianService)
local TrafficService = require(script.Parent.TrafficService)
local ProgressionService = require(script.Parent.ProgressionService)
local VehicleService = require(script.Parent.VehicleService)
local PoliceEvents = require(script.Parent.Parent.Util.PoliceEvents)

type PlayerState = {
	mags: { [string]: number },
	lastShot: { [string]: number },
	lastAny: number, -- the last shot with any weapon: one fire-rate clock per player
	reloadingUntil: number,
	lastPublic: number,
	lastNearPolice: number,
	lastPanic: number,
}

type FxHit = { pos: Vector3, kind: string }

local WeaponService = {}

local states: { [Player]: PlayerState } = {}
local limiters: { [string]: RateLimiter.RateLimiter } = {}
local rng = Random.new()

local function stateOf(player: Player): PlayerState
	local s = states[player]
	if s == nil then
		s = {
			mags = {},
			lastShot = {},
			lastAny = -math.huge,
			reloadingUntil = 0,
			lastPublic = -math.huge,
			lastNearPolice = -math.huge,
			lastPanic = -math.huge,
		}
		states[player] = s
	end
	return s
end

-- A police-kit weapon for this player right now (on duty, rank high enough).
local function isKit(player: Player, id: string): boolean
	if player:GetAttribute("Police") ~= true or table.find(Config.policeKit, id) == nil then
		return false
	end
	return ProgressionService:GetRank(player) >= Config.list[id].rank
end

local function totalOf(player: Player, id: string): number
	if isKit(player, id) then
		return Config.maxAmmo
	end
	local data = DataService:GetData(player)
	return if data and data.ammo then data.ammo[id] or 0 else 0
end

local function findTool(player: Player, id: string): Tool?
	for _, holder in { player.Character, player:FindFirstChildOfClass("Backpack") } do
		if holder then
			for _, child in (holder :: Instance):GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("WeaponId") == id then
					return child
				end
			end
		end
	end
	return nil
end

local function publishTool(player: Player, id: string)
	local tool = findTool(player, id)
	if tool then
		tool:SetAttribute("Mag", stateOf(player).mags[id] or 0)
		tool:SetAttribute("Total", totalOf(player, id))
	end
end

local function publishOwned(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local owned = {}
	for _, id in Config.order do
		if data.ownedWeapons[id] then
			table.insert(owned, id)
		end
	end
	player:SetAttribute("OwnedWeapons", table.concat(owned, ","))
end

local function buildTool(def: Config.WeaponDef): Tool
	local tool = Instance.new("Tool")
	tool.Name = def.name
	tool.ToolTip = def.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ManualActivationOnly = true -- WeaponController fires through the Input Action System
	tool:SetAttribute("WeaponId", def.id)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = def.size
	handle.Color = def.color
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Parent = tool
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0.15, -def.size.Z / 2)
	muzzle.Parent = handle
	tool.Grip = CFrame.new(0, -def.size.Y * 0.3, def.size.Z * 0.2)
	-- A real-model gun from ReplicatedStorage.Assets.Weapons (tools/studio/ImportSkins), when there is one: scaled to
	-- the handle's length and welded over it; the handle box goes invisible but still holds the grip and muzzle.
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local weapons = if assets ~= nil then assets:FindFirstChild("Weapons") else nil
	local skin = if weapons ~= nil then weapons:FindFirstChild(def.id) else nil
	if skin ~= nil and skin:IsA("Model") then
		local body = skin:Clone()
		body.Name = "Skin"
		local length = body:GetAttribute("Length")
		if type(length) == "number" and length > 0 then
			body:ScaleTo(body:GetScale() * def.size.Z / length)
		end
		body:PivotTo(handle.CFrame)
		for _, inst in body:GetDescendants() do
			if inst:IsA("BasePart") then
				inst.Anchored = false
				inst.Massless = true
				inst.CanCollide = false
				inst.CanQuery = false
				inst.CanTouch = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = handle
				weld.Part1 = inst
				weld.Parent = inst
			end
		end
		body.Parent = tool
		handle.Transparency = 1
	end
	return tool
end

-- Puts a Tool in the Backpack for every owned weapon that doesn't have one.
local function giveTools(player: Player)
	local data = DataService:GetData(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if data == nil or backpack == nil or player.Character == nil then
		return
	end
	local s = stateOf(player)
	local police = player:GetAttribute("Police") == true
	for _, id in if police then Config.policeKit else Config.order do
		local wanted = if police then isKit(player, id) else data.ownedWeapons[id] == true
		if wanted and findTool(player, id) == nil then
			local def = Config.list[id]
			s.mags[id] = if police then def.mag else math.min(def.mag, data.ammo[id] or 0)
			buildTool(def).Parent = backpack
			publishTool(player, id)
		end
	end
	publishOwned(player)
end

local function policeNear(pos: Vector3, radius: number): boolean
	for _, model in CollectionService:GetTagged("PoliceUnit") do
		local root = (model :: Model).PrimaryPart
		if root and (root.Position - pos).Magnitude <= radius then
			return true
		end
	end
	for _, officer in CollectionService:GetTagged("PoliceOfficer") do
		local root = officer:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= radius then
			return true
		end
	end
	return false
end

local function stun(victim: Player)
	local character = victim.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local untilTime = Workspace:GetServerTimeNow() + Config.stunSeconds
	victim:SetAttribute("StunnedUntil", untilTime)
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	humanoid.PlatformStand = true
	print(`[Weapon] {victim.Name} stunned`)
	task.delay(Config.stunSeconds, function()
		local now = Workspace:GetServerTimeNow()
		if
			humanoid.Parent == nil
			or ((victim:GetAttribute("StunnedUntil") :: number?) or 0) > now + 0.05
			or HealthService:IsDowned(victim)
		then
			return
		end
		local starter = game:GetService("StarterPlayer")
		humanoid.WalkSpeed = starter.CharacterWalkSpeed
		humanoid.JumpHeight = starter.CharacterJumpHeight
		humanoid.JumpPower = starter.CharacterJumpPower
		humanoid.PlatformStand = false
	end)
end

-- ClerkService is required lazily by name (as TrafficService does for PedestrianService).
local ClerkServiceModule: any = nil

local function clerkService(): any
	if ClerkServiceModule == nil then
		local module = script.Parent:FindFirstChild("ClerkService")
		ClerkServiceModule = if module then (require :: any)(module) else false
	end
	return ClerkServiceModule or nil
end

local function humanoidModel(part: Instance): Model?
	local node: Instance? = part.Parent
	while node and node ~= Workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function carModel(part: Instance): Model?
	local node: Instance? = part.Parent
	while node and node ~= Workspace do
		if node:IsA("Model") and node:GetAttribute("Health") ~= nil and table.find(VehicleService:GetCars(), node) then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- One bullet's hit. Returns the HitConfirm kind, or nil.
local function applyHit(player: Player, def: Config.WeaponDef, result: RaycastResult, dir: Vector3): (string?, boolean)
	local part = result.Instance
	local headshot = part.Name == "Head"
	local damage = Logic.damageFor(def, headshot)
	local model = humanoidModel(part)
	if model then
		local victim = Players:GetPlayerFromCharacter(model)
		if victim then
			if victim == player then
				return nil, false
			end
			local shooterCop = player:GetAttribute("Police") == true
			if shooterCop and victim:GetAttribute("Police") == true then
				return nil, false -- no friendly fire between cops
			end
			if shooterCop and HeatService:GetHeat(victim) <= 0 then
				PoliceEvents.strike:Fire(player, "hit a player with no Heat")
				return nil, false
			end
			if def.stun then
				stun(victim)
				return "player", false
			end
			local dealt = HealthService:Damage(victim, damage, "gun", player, headshot)
			return if dealt > 0 then "player" else nil, headshot
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		if def.stun then
			return nil, false
		end
		-- Drivers and passengers sitting in a car (traffic NPCs): TrafficService owns them.
		-- Police officers sitting in a cruiser keep the officer branch below.
		if
			(model.Name == "NpcDriver" or model.Name == "NpcPassenger")
			and not CollectionService:HasTag(model, "PoliceOfficer")
			and carModel(model) ~= nil
		then
			if TrafficService:ShootOccupant(model, player, damage, headshot) then
				return "npc", headshot
			end
			return nil, false
		end
		if CollectionService:HasTag(model, "PoliceOfficer") then
			if player:GetAttribute("Police") == true then
				return nil, false
			end
			if humanoid.Health <= 0 then
				return nil, false
			end
			humanoid:TakeDamage(damage)
			HeatService:Crime(player, "AttackPolice", result.Position)
			if humanoid.Health <= 0 then
				HeatService:Crime(player, "KnockdownPolice", result.Position)
				print(`[Weapon] {player.Name} downed an officer`)
			end
			return "npc", headshot
		end
		local clerks = clerkService()
		if clerks and clerks:Shoot(model, player, damage) then
			return "npc", headshot
		end
		if PedestrianService:Shoot(model, player, dir) then
			if player:GetAttribute("Police") == true then
				PoliceEvents.strike:Fire(player, "knocked down a civilian")
			end
			return "npc", headshot
		end
		return nil, false
	end
	local car = carModel(part)
	if car and (def.stun or (car:GetAttribute("PoliceUnit") and player:GetAttribute("Police") == true)) then
		return nil, false
	end
	if car then
		VehicleService:Damage(car, damage, "gunfire")
		local carRoot = car.PrimaryPart
		if carRoot then
			local toHit = result.Position - carRoot.Position
			if toHit.Magnitude >= 0.001 then
				local localDir = carRoot.CFrame:VectorToObjectSpace(toHit.Unit)
				VehicleService:Crumple(car, localDir, Crumple.severity(10 + damage * 0.6))
			end
		end
		if car:GetAttribute("PoliceUnit") then
			HeatService:Crime(player, "AttackPolice", result.Position)
		end
		return "vehicle", false
	end
	return nil, false
end

-- HitFx to the shooter for one bullet that hit a character or NPC, and stamps the victim's
-- "HitAt" attribute. Damage is the health actually lost (the weapon's damage when health did
-- not move, e.g. armor or a pedestrian knockdown). killed: a player left at 1 health or less,
-- or an NPC whose health went from above 0 to 0. A pedestrian knockdown that leaves health
-- unchanged is not reported as killed, because later bullets into a downed NPC look the same.
local function reportHit(
	shooter: Player,
	def: Config.WeaponDef,
	model: Model,
	humanoid: Humanoid,
	before: number,
	pos: Vector3,
	headshot: boolean
)
	local after = humanoid.Health
	local dealt = before - after
	if dealt <= 0 then
		dealt = Logic.damageFor(def, headshot)
	end
	local killed: boolean
	if Players:GetPlayerFromCharacter(model) then
		killed = before > 1 and after <= 1
	else
		killed = before > 0 and after <= 0
	end
	model:SetAttribute("HitAt", Workspace:GetServerTimeNow())
	Net.fireClient("HitFx", shooter, pos, dealt, headshot, killed)
end

-- One bullet's entry for the ShotFx payload, from the server's own re-cast: "flesh" when it
-- hit a humanoid model, "world" for any other hit, "none" for a miss at full range. The
-- stun gun never draws blood, so its humanoid hits count as "world".
local function fxHit(def: Config.WeaponDef, origin: Vector3, dir: Vector3, result: RaycastResult?): FxHit
	if result == nil then
		return { pos = origin + dir * def.range, kind = "none" }
	end
	local flesh = not def.stun and humanoidModel(result.Instance) ~= nil
	return { pos = result.Position, kind = if flesh then "flesh" else "world" }
end

-- ShotFx to every other player whose character is within fxRadius of the shot's origin.
local function broadcastShotFx(shooter: Player, origin: Vector3, hits: { FxHit })
	if #hits == 0 then
		return
	end
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if other ~= shooter and root and (root.Position - origin).Magnitude <= FxConfig.fxRadius then
			Net.fireClient("ShotFx", other, shooter.UserId, origin, hits)
		end
	end
end

-- Stunned players can't shoot or reload.
local function isStunned(player: Player): boolean
	local untilTime = player:GetAttribute("StunnedUntil")
	return type(untilTime) == "number" and untilTime > Workspace:GetServerTimeNow()
end

local function onFire(player: Player, id: string, origin: Vector3, direction: Vector3)
	local def = Config.list[id]
	local data = DataService:GetData(player)
	local character = player.Character
	if def == nil or data == nil or character == nil or player:GetAttribute("Passive") == true or isStunned(player) then
		return
	end
	local kit = isKit(player, id)
	if not kit and (not data.ownedWeapons[id] or def.policeOnly or player:GetAttribute("Police") == true) then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head") :: BasePart?
	if humanoid == nil or head == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return
	end
	if HealthService:IsDowned(player) or player:GetAttribute("Jailed") == true then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if tool == nil or tool:GetAttribute("WeaponId") ~= id then
		return
	end
	if (origin - head.Position).Magnitude > Config.originTolerance or math.abs(direction.Magnitude - 1) > 0.01 then
		warn(`[Weapon] bad shot from {player.Name}`)
		return
	end
	-- The claimed origin may drift from the Head for lag, but never through a wall.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local gap = origin - head.Position
	if gap.Magnitude > 0.05 and Workspace:Raycast(head.Position, gap, params) ~= nil then
		return
	end
	local s = stateOf(player)
	local now = os.clock()
	if now < s.reloadingUntil then
		return
	end
	if now - (s.lastShot[id] or -math.huge) < Logic.interval(def) * Config.rateTolerance then
		return
	end
	if now - s.lastAny < Logic.interval(def) * Config.rateTolerance then
		return
	end
	if def.cooldown and now - (s.lastShot[id] or -math.huge) < def.cooldown - 0.3 then
		return
	end
	if not limiters[id]:allow(tostring(player.UserId), now) then
		return
	end
	local mag = s.mags[id] or 0
	if mag <= 0 or (not kit and (data.ammo[id] or 0) <= 0) then
		return
	end
	s.mags[id] = mag - 1
	if not kit then
		data.ammo[id] -= 1
	end
	s.lastShot[id] = now
	s.lastAny = now
	HealthService:EndProtection(player)

	local dirs = if def.pellets > 1 then Logic.spread(direction, def.pellets, def.spreadDeg, rng) else { direction }
	local confirmed: string? = nil
	local anyHead = false
	local fxHits: { FxHit } = {}
	for _, dir in dirs do
		local result = Workspace:Raycast(origin, dir * def.range, params)
		if #fxHits < FxConfig.maxHits then
			table.insert(fxHits, fxHit(def, origin, dir, result))
		end
		if result then
			local hitModel = humanoidModel(result.Instance)
			local hitHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid")
			local before = if hitHumanoid then hitHumanoid.Health else 0
			local kind, headshot = applyHit(player, def, result, dir)
			if kind and (kind == "player" or kind == "npc") and hitModel and hitHumanoid and not def.stun then
				reportHit(player, def, hitModel, hitHumanoid, before, result.Position, headshot)
			end
			if kind then
				confirmed = confirmed or kind
				anyHead = anyHead or headshot
			end
		end
	end
	if confirmed then
		Net.fireClient("HitConfirm", player, confirmed, anyHead)
	end
	publishTool(player, id)

	-- Heat and panic, throttled per player.
	local pos = head.Position
	if now - s.lastNearPolice > 2 and policeNear(pos, Config.policeHearing) then
		s.lastNearPolice = now
		HeatService:Crime(player, "FireNearPolice", pos)
	end
	if now - s.lastPublic > Config.publicReportEvery then
		s.lastPublic = now
		PedestrianService:ReportCrime(player, "FirePublic", pos)
	end
	if now - s.lastPanic > Config.panicEvery then
		s.lastPanic = now
		PedestrianService:Gunshot(pos)
		TrafficService:Gunshot(pos)
		local clerks = clerkService()
		if clerks then
			clerks:Gunshot(pos)
		end
	end
	broadcastShotFx(player, origin, fxHits)
end

local function onReload(player: Player, id: string)
	local def = Config.list[id]
	local data = DataService:GetData(player)
	local kit = isKit(player, id)
	if def == nil or data == nil or not (kit or data.ownedWeapons[id]) or isStunned(player) then
		return
	end
	local s = stateOf(player)
	local now = os.clock()
	local mag = s.mags[id] or 0
	local total = totalOf(player, id)
	if now < s.reloadingUntil or mag >= def.mag or total <= mag then
		return
	end
	s.reloadingUntil = now + def.reloadSeconds
	task.delay(def.reloadSeconds, function()
		if states[player] ~= s then
			return
		end
		s.mags[id] = math.min(def.mag, totalOf(player, id))
		publishTool(player, id)
	end)
end

-- Swaps the tools after a team change: removes every weapon tool, then gives the
-- right set (own weapons, or the police kit on duty).
function WeaponService:RefreshTools(player: Player)
	for _, holder in { player.Character, player:FindFirstChildOfClass("Backpack") } do
		if holder then
			for _, child in (holder :: Instance):GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("WeaponId") ~= nil then
					child:Destroy()
				end
			end
		end
	end
	stateOf(player).mags = {}
	giveTools(player)
end

-- Grants a weapon (shop) with one magazine of rounds if they had fewer.
function WeaponService:Grant(player: Player, id: string)
	local data = DataService:GetData(player)
	local def = Config.list[id]
	if data == nil or def == nil then
		return
	end
	data.ownedWeapons[id] = true
	data.ammo[id] = math.max(data.ammo[id] or 0, def.mag)
	giveTools(player)
end

-- Adds rounds (shop) and refreshes the tool's counts.
function WeaponService:AddAmmo(player: Player, id: string, count: number)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	data.ammo[id] = math.min(Config.maxAmmo, (data.ammo[id] or 0) + count)
	local s = stateOf(player)
	if (s.mags[id] or 0) == 0 then
		s.mags[id] = math.min(Config.list[id].mag, data.ammo[id])
	end
	publishTool(player, id)
end

function WeaponService:Init()
	for id, def in Config.list do
		limiters[id] = RateLimiter.new(def.rpm / 60 * 1.1, 3)
	end
	Net.onServerEvent("FireWeapon", onFire)
	Net.onServerEvent("Reload", onReload)
	local function setup(player: Player)
		player.CharacterAdded:Connect(function()
			stateOf(player).mags = {}
			task.defer(giveTools, player)
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	DataService.Loaded:Connect(function(player: Player)
		giveTools(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		for _, limiter in limiters do
			limiter:forget(tostring(player.UserId))
		end
	end)
end

return WeaponService
