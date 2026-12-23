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
--   * Grenades (class "grenade", FRAG) are Tools too, with Mag 1 and Total = grenades owned, but never go through
--     FireWeapon. ThrowGrenade(origin, velocity) is checked like a shot (equipped, alive, rate, origin, speed),
--     spends one, stamps the character's ThrowAt, flies it here in 1/60 s ray steps and blows it up `fuse` after
--     the first hit (or in the air at maxFlight): damage with falloff to every humanoid and car within the radius
--     that the blast can see, through the bullets' damage path. The magazine refills after reloadSeconds.
--     GrenadeFx goes to the other players nearby. A blast counts as gunfire for Heat.
--   * The first carried long gun (rifle, sniper, shotgun) that is not in the hands hangs slung on the back: a
--     visual-only clone welded to the Torso, rebuilt on spawn, tool changes and equip / unequip.
--
-- Tool attributes: WeaponId, Mag, Total. Player attribute: OwnedWeapons ("P9,MX"). Character attribute: ThrowAt.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Weapons)
local FxConfig = require(Shared.Config.Fx)
local GunModels = require(Shared.Config.GunModels)
local Grenade = require(Shared.Logic.Grenade)
local Logic = require(Shared.Logic.Weapons)
local Crumple = require(Shared.Vehicles.Crumple)
local Net = require(Shared.Net.Net)
local RateLimiter = require(Shared.Net.RateLimiter)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local PedestrianService = require(script.Parent.PedestrianService)
local WitnessService = require(script.Parent.WitnessService)
local Impact = require(ReplicatedStorage.Shared.Logic.Impact)
local Body = require(ReplicatedStorage.Shared.Util.Body)
local Limbs = require(ReplicatedStorage.Shared.Logic.Limbs)
local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)
local TrafficService = require(script.Parent.TrafficService)
local ProgressionService = require(script.Parent.ProgressionService)
local VehicleService = require(script.Parent.VehicleService)
local Vehicles = require(Shared.Config.Vehicles)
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

local SLING_NAME = "SlungWeapon"
local SLING_GAP = 0.15 -- studs between the back and the slung gun
local SLING_CENTRE = Vector3.new(0.25, 0, 0) -- Torso space: the slung gun's middle (ref5 391.8, ref6 164-169)
local GRENADE_CAP = Color3.fromRGB(80, 95, 120) -- the graybox grenade's blue-grey cap
local SPEED_TOLERANCE = 1.05 -- a throw may be this much faster than grenade.speed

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

-- A part that is only seen: no collisions, rays, touches or mass.
local function ghost(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
end

-- One blocky gun from Config.GunModels, built once at the origin with its pivot on the handle's centre.
local blockyCache: { [string]: Model } = {}
local function blockyOf(id: string): Model?
	local cached = blockyCache[id]
	if cached ~= nil then
		return cached
	end
	local spec = GunModels[id]
	if spec == nil then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = id
	for _, box in spec.boxes do
		local part = Instance.new("Part")
		part.Name = box.name
		part.Size = box.size
		part.CFrame = CFrame.new(box.pos) * CFrame.Angles(math.rad(box.pitch), 0, 0)
		part.Color = box.color
		part.Material = if box.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = true
		part.Parent = model
	end
	model.WorldPivot = CFrame.identity
	model:SetAttribute("Length", spec.length)
	blockyCache[id] = model
	return model
end

-- The gun's look: our blocky model when Config.GunModels has one, else the real-model gun from
-- ReplicatedStorage.Assets.Weapons (tools/studio/ImportSkins), else nothing (the plain handle box shows).
local function skinOf(id: string): Model?
	local blocky = blockyOf(id)
	if blocky ~= nil then
		return blocky
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local weapons = if assets ~= nil then assets:FindFirstChild("Weapons") else nil
	local skin = if weapons ~= nil then weapons:FindFirstChild(id) else nil
	return if skin ~= nil and skin:IsA("Model") then skin else nil
end

-- Clones the skin over `base`, scaled to the weapon's length and welded to it, and parents it to `parent`.
local function attachSkin(def: Config.WeaponDef, skin: Model, base: BasePart, parent: Instance)
	local body = skin:Clone()
	body.Name = "Skin"
	local length = body:GetAttribute("Length")
	if type(length) == "number" and length > 0 then
		body:ScaleTo(body:GetScale() * def.size.Z / length)
	end
	body:PivotTo(base.CFrame)
	for _, inst in body:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.Anchored = false
			ghost(inst)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = base
			weld.Part1 = inst
			weld.Parent = inst
		end
	end
	body.Parent = parent
end

-- The graybox grenade: the handle becomes a small ball with a blue-grey cap on the end away from the hand.
local function grenadeBody(def: Config.WeaponDef, tool: Tool, handle: Part)
	local across = def.size.X
	handle.Shape = Enum.PartType.Ball
	handle.Size = Vector3.new(across, across, across)
	handle.Material = Enum.Material.SmoothPlastic
	local cap = Instance.new("Part")
	cap.Name = "Cap"
	cap.Shape = Enum.PartType.Cylinder -- its axis is X, turned onto the handle's Z below
	cap.Size = Vector3.new(0.2, across * 0.6, across * 0.6)
	cap.Color = GRENADE_CAP
	cap.Material = Enum.Material.Metal
	ghost(cap)
	-- The grip holds the handle's -Z end out of the hand, so the cap goes there.
	cap.CFrame = handle.CFrame * CFrame.new(0, 0, -(across / 2 + 0.05)) * CFrame.Angles(0, math.pi / 2, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = cap
	weld.Parent = cap
	cap.Parent = tool
	tool.Grip = CFrame.new(0, 0, across / 2) -- the ball sits on the end of the hand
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
	ghost(handle)
	handle.Parent = tool
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0.15, -def.size.Z / 2)
	muzzle.Parent = handle
	tool.Grip = CFrame.new(0, -def.size.Y * 0.3, def.size.Z * 0.2)
	-- A skin is scaled to the handle's length and welded over it; the handle box goes invisible but still holds the
	-- grip and muzzle. Without one, a grenade gets a grenade-shaped graybox.
	local skin = skinOf(def.id)
	if skin ~= nil then
		attachSkin(def, skin, handle, tool)
		handle.Transparency = 1
	elseif def.class == "grenade" then
		grenadeBody(def, tool, handle)
	end
	return tool
end

-- Torso-space placement of a slung gun: diagonal at 45 degrees, its middle at SLING_CENTRE, muzzle up past the left
-- shoulder, stock down by the right hip, its thin side flat against the back with SLING_GAP between. A gun's
-- muzzle is at its -Z end.
local function slingOffset(def: Config.WeaponDef): CFrame
	local along = Vector3.new(-1, 1, 0).Unit -- stock to muzzle
	local top = Vector3.new(1, 1, 0).Unit -- the gun's top edge, in the plane of the back
	local depth = 0.5 + SLING_GAP + def.size.X / 2 -- the Torso is 1 stud deep and its back faces +Z
	local centre = SLING_CENTRE + Vector3.new(0, 0, depth)
	return CFrame.lookAt(centre, centre + along, top)
end

local function buildSling(def: Config.WeaponDef, torso: BasePart): Model
	local model = Instance.new("Model")
	model.Name = SLING_NAME
	model:SetAttribute("WeaponId", def.id)
	local offset = slingOffset(def)
	local root = Instance.new("Part")
	root.Name = "SlingRoot"
	root.Size = def.size
	root.Color = def.color
	root.Material = Enum.Material.Metal
	root.CastShadow = false
	ghost(root)
	root.CFrame = torso.CFrame * offset
	root.Parent = model
	local skin = skinOf(def.id)
	if skin ~= nil then
		attachSkin(def, skin, root, model)
		root.Transparency = 1
	end
	local weld = Instance.new("Weld")
	weld.Part0 = torso
	weld.Part1 = root
	weld.C0 = offset
	weld.Parent = root
	model.PrimaryPart = root
	return model
end

-- Shows the first carried long gun that is not in the hands on the back (Logic.slungId), or nothing.
local function refreshSling(player: Player)
	local character = player.Character
	local torso = if character then character:FindFirstChild("Torso") else nil
	if character == nil or torso == nil or not torso:IsA("BasePart") then
		return
	end
	local carried: { [string]: boolean } = {}
	local held: string? = nil
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, holder in { character, backpack } :: { Instance? } do
		if holder then
			for _, child in holder:GetChildren() do
				local id = if child:IsA("Tool") then child:GetAttribute("WeaponId") else nil
				if type(id) == "string" then
					carried[id] = true
					if holder == character then
						held = id
					end
				end
			end
		end
	end
	local wanted = Logic.slungId(carried, held)
	local current = character:FindFirstChild(SLING_NAME)
	if current ~= nil and wanted ~= nil and current:GetAttribute("WeaponId") == wanted then
		return
	end
	if current ~= nil then
		current:Destroy()
	end
	if wanted ~= nil then
		buildSling(Config.list[wanted], torso).Parent = character
	end
end

-- Puts a Tool in the Backpack for every owned weapon that doesn't have one, then re-slings the back. A prisoner has none:
-- the guns are kept at the gate (see Init) and come back on release or escape.
local function giveTools(player: Player)
	local data = DataService:GetData(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if data == nil or backpack == nil or player.Character == nil then
		return
	end
	local s = stateOf(player)
	local police = player:GetAttribute("Police") == true
	local jailed = player:GetAttribute("Jailed") == true
	for _, id in if police then Config.policeKit else Config.order do
		local wanted = not jailed and (if police then isKit(player, id) else data.ownedWeapons[id] == true)
		if wanted and findTool(player, id) == nil then
			local def = Config.list[id]
			s.mags[id] = if police then def.mag else math.min(def.mag, data.ammo[id] or 0)
			buildTool(def).Parent = backpack
			publishTool(player, id)
		end
	end
	publishOwned(player)
	refreshSling(player)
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

-- GuardService (heist security), required lazily for the same reason.
local GuardServiceModule: any = nil
local function guardService(): any
	if GuardServiceModule == nil then
		local module = script.Parent:FindFirstChild("GuardService")
		GuardServiceModule = if module then (require :: any)(module) else false
	end
	return GuardServiceModule or nil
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

-- Things that are neither people nor cars but can be shot (helicopters, police dogs): their model carries an attribute
-- "Target" with the name they were registered under.
local targets: { [string]: (model: Model, player: Player, damage: number, pos: Vector3, hit: Body.Hit) -> string? } = {}

function WeaponService:OnTarget(
	name: string,
	fn: (
		model: Model,
		player: Player,
		damage: number,
		pos: Vector3,
		hit: Body.Hit
	) -> string?
)
	targets[name] = fn
end

local function targetModel(part: Instance): (Model?, string?)
	local node: Instance? = part.Parent
	while node and node ~= Workspace do
		local name = node:GetAttribute("Target")
		if type(name) == "string" and node:IsA("Model") then
			return node, name
		end
		node = node.Parent
	end
	return nil, nil
end

-- `hit` says which limb a bullet found, or that it was a blast.
-- One hit on `part` for `damage` before armor, at `pos`, pushing along the unit `dir`: a bullet, or a grenade blast
-- (blast = true: damage source "grenade", vehicle reason "explosion"). Returns the HitConfirm kind, or nil, and
-- whether it counts as a headshot.
local function applyDamage(
	player: Player,
	def: Config.WeaponDef,
	part: Instance,
	pos: Vector3,
	dir: Vector3,
	damage: number,
	hit: Body.Hit
): (string?, boolean)
	local blast = hit.source == "blast"
	local headshot = hit.limb == "Head"
	local aimed, name = targetModel(part)
	if aimed and name and targets[name] then
		return if def.stun then nil else targets[name](aimed, player, damage, pos, hit), false
	end
	local model = humanoidModel(part)
	if model then
		if Ragdoll.isLimp(model) and part:IsA("BasePart") then
			Ragdoll.push(part, dir * (10 + damage * 0.5) + Vector3.new(0, 12, 0)) -- already down: it only jumps
			return nil, false
		end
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
			local dealt =
				HealthService:Damage(victim, damage, if blast then "grenade" else "gun", player, headshot, hit.limb)
			return if dealt > 0 then "player" else nil, headshot
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		local guards = guardService()
		if def.stun then
			if guards and guards:Stun(model) or PedestrianService:Stun(model) then
				return "npc", false
			end
			return nil, false
		end
		if guards and guards:Shoot(model, player, damage, hit) then
			return "npc", headshot
		end
		-- Drivers and passengers sitting in a car (traffic NPCs): TrafficService owns them.
		-- Police officers sitting in a cruiser keep the officer branch below.
		if
			(model.Name == "NpcDriver" or model.Name == "NpcPassenger")
			and not CollectionService:HasTag(model, "PoliceOfficer")
			and carModel(model) ~= nil
		then
			if TrafficService:ShootOccupant(model, player, damage, hit) then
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
			Body.take(model, damage, hit)
			HeatService:Crime(player, "AttackPolice", pos)
			if humanoid.Health <= 0 then
				HeatService:Crime(player, "KnockdownPolice", pos)
				print(`[Weapon] {player.Name} downed an officer`)
			end
			return "npc", headshot
		end
		local clerks = clerkService()
		if clerks and clerks:Shoot(model, player, damage, hit) then
			return "npc", headshot
		end
		if PedestrianService:Shoot(model, player, damage, hit) then
			if player:GetAttribute("Police") == true then
				PoliceEvents.strike:Fire(player, "killed a civilian")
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
		local carRoot = car.PrimaryPart
		-- The engine is what gives out: shots at the nose count most. Blasts are hard on every car.
		local factor = if blast then 3.2 else 1.4
		if not blast and carRoot and carRoot.CFrame:PointToObjectSpace(pos).Z < -carRoot.Size.Z * 0.2 then
			factor = 3
		end
		local kind = Vehicles[car:GetAttribute("VehicleId") :: string]
		if kind and kind.class == "Military" and not blast then
			factor *= 0.2
		end
		VehicleService:Damage(car, damage * factor, if blast then "explosion" else "gunfire", player)
		if carRoot then
			local toHit = pos - carRoot.Position
			if toHit.Magnitude >= 0.001 then
				local localDir = carRoot.CFrame:VectorToObjectSpace(toHit.Unit)
				VehicleService:Crumple(car, localDir, Crumple.severity(10 + damage * 0.6))
			end
		end
		if car:GetAttribute("PoliceUnit") then
			HeatService:Crime(player, "AttackPolice", pos)
		end
		return "vehicle", false
	end
	return nil, false
end

-- One bullet's hit. Returns the HitConfirm kind, or nil, and whether it was a headshot.
local function applyHit(player: Player, def: Config.WeaponDef, result: RaycastResult, dir: Vector3): (string?, boolean)
	local model = humanoidModel(result.Instance)
	local limb = if model then Body.limbAt(model, result.Instance, result.Position) else nil
	local damage = Logic.damageFor(def, limb == "Head")
	return applyDamage(player, def, result.Instance, result.Position, dir, damage, { limb = limb, bullet = true })
end

-- HitFx to the shooter for one bullet (or blast) that hit a character or NPC, and stamps the victim's
-- "HitAt" attribute. killed: a player left at 1 health or less, or an NPC whose health went from above 0 to 0.
local function reportHit(
	shooter: Player,
	damage: number,
	model: Model,
	humanoid: Humanoid,
	before: number,
	pos: Vector3,
	headshot: boolean
)
	local after = humanoid.Health
	local killed: boolean
	if Players:GetPlayerFromCharacter(model) then
		killed = before > 1 and after <= 1
	else
		killed = before > 0 and after <= 0
	end
	model:SetAttribute("HitAt", Workspace:GetServerTimeNow())
	Net.fireClient("HitFx", shooter, pos, damage, headshot, killed)
end

-- The hit that took somebody down throws them, too far and spinning. A moment later: officers are first lifted out of
-- their car, and the last pellets of the same shot still land.
local function launchBody(model: Model, def: Config.WeaponDef, dir: Vector3, strength: number)
	task.delay(0.04, function()
		if model.Parent == nil or not Ragdoll.isLimp(model) then
			return
		end
		local l = Impact.launch(def.class, strength)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zero
		Ragdoll.fling(model, flat * l.along + Vector3.new(0, l.up, 0), l.spin)
	end)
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

-- Heat and panic for gunfire (or a blast) at pos, throttled per player.
local function gunfireHeat(player: Player, s: PlayerState, pos: Vector3, now: number)
	if now - s.lastNearPolice > 2 and policeNear(pos, Config.policeHearing) then
		s.lastNearPolice = now
		HeatService:Crime(player, "FireNearPolice", pos)
	end
	if now - s.lastPublic > Config.publicReportEvery then
		s.lastPublic = now
		WitnessService:Report(player, "FirePublic", pos)
	end
	if now - s.lastPanic > Config.panicEvery then
		s.lastPanic = now
		PedestrianService:Gunshot(pos)
		TrafficService:Gunshot(pos)
		local guards = guardService()
		if guards then
			guards:Gunshot(pos)
		end
		local clerks = clerkService()
		if clerks then
			clerks:Gunshot(pos)
		end
	end
end

-- Two broken arms hold nothing.
local function watchArms(character: Model)
	local function check()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and Limbs.armsLeft(Body.brokenOf(character)) == 0 then
			local tool = character:FindFirstChildOfClass("Tool")
			if tool and tool:GetAttribute("WeaponId") ~= nil then -- a bandage can still be used
				task.defer(humanoid.UnequipTools, humanoid)
			end
		end
	end
	character:GetAttributeChangedSignal("Broken"):Connect(check)
	character.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Tool") then
			check()
		end
	end)
end

local function onFire(player: Player, id: string, origin: Vector3, direction: Vector3)
	local def = Config.list[id]
	if def == nil or def.class == "grenade" then
		return -- thrown weapons only go through ThrowGrenade
	end
	local data = DataService:GetData(player)
	local character = player.Character
	if data == nil or character == nil or player:GetAttribute("Passive") == true or isStunned(player) then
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
	if Limbs.armsLeft(Body.brokenOf(character)) == 0 then
		return -- nothing left to hold it with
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
			local limp = hitModel ~= nil and Ragdoll.isLimp(hitModel)
			local kind, headshot = applyHit(player, def, result, dir)
			if hitModel and kind and not limp and not def.stun then
				launchBody(hitModel, def, dir, if headshot then 1 else 0.8)
			end
			if kind and (kind == "player" or kind == "npc") and hitModel and hitHumanoid and not def.stun then
				local damage = Logic.damageFor(def, headshot)
				reportHit(player, damage, hitModel, hitHumanoid, before, result.Position, headshot)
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
	gunfireHeat(player, s, head.Position, now)
	broadcastShotFx(player, origin, fxHits)
end

-- GrenadeFx to every other player whose character is within fxRadius of the throw or the blast.
local function broadcastGrenadeFx(thrower: Player, origin: Vector3, velocity: Vector3, blast: Vector3, delay: number)
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if other ~= thrower and root then
			local distance = math.min((root.Position - origin).Magnitude, (root.Position - blast).Magnitude)
			if distance <= FxConfig.fxRadius then
				Net.fireClient("GrenadeFx", other, thrower.UserId, origin, velocity, blast, delay)
			end
		end
	end
end

-- Whether the blast at pos sees `point` on `model`: nothing else in between.
local function exposed(pos: Vector3, model: Model, point: Vector3, params: RaycastParams): boolean
	local result = Workspace:Raycast(pos, point - pos, params)
	return result == nil or result.Instance:IsDescendantOf(model)
end

-- The blast: falloff damage to every humanoid and car within the radius that it can see, through applyDamage.
-- Each humanoid is measured to its root or head, whichever is nearer and in sight; each car to its nearest part.
local function explode(player: Player, def: Config.WeaponDef, pos: Vector3)
	local g = def.grenade
	if g == nil or player.Parent == nil then
		return
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local people: { [Model]: boolean } = {}
	local cars: { [Model]: BasePart } = {}
	for _, part in Workspace:GetPartBoundsInRadius(pos, g.radius, overlap) do
		local model = humanoidModel(part)
		if model then
			people[model] = true
		else
			local car = carModel(part)
			local nearest = if car then cars[car] else nil
			if car and (nearest == nil or (part.Position - pos).Magnitude < (nearest.Position - pos).Magnitude) then
				cars[car] = part
			end
		end
	end
	local sight = RaycastParams.new() -- nothing excluded: any part in between shields
	local confirmed: string? = nil
	for model in people do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local best: BasePart? = nil
		local bestDistance = math.huge
		for _, name in { "HumanoidRootPart", "Head" } do
			local part = model:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				local distance = (part.Position - pos).Magnitude
				if distance < bestDistance and exposed(pos, model, part.Position, sight) then
					best, bestDistance = part, distance
				end
			end
		end
		local damage = Grenade.damageAt(def.damage, math.min(bestDistance, g.radius), g.radius)
		if humanoid and best and damage > 0 then
			local before = humanoid.Health
			local away = best.Position - pos
			local dir = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 1, 0)
			local limp = Ragdoll.isLimp(model)
			local kind = applyDamage(player, def, best, best.Position, dir, damage, { source = "blast" })
			if kind and not limp then
				launchBody(model, def, dir, 1 - bestDistance / (g.radius * 1.5))
			end
			if kind == "player" or kind == "npc" then
				reportHit(player, damage, model, humanoid, before, best.Position, false)
			end
			confirmed = confirmed or kind
		end
	end
	for car, part in cars do
		local damage = Grenade.damageAt(def.damage, math.min((part.Position - pos).Magnitude, g.radius), g.radius)
		if damage > 0 and exposed(pos, car, part.Position, sight) then
			local away = part.Position - pos
			local dir = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 1, 0)
			confirmed = confirmed or applyDamage(player, def, part, pos, dir, damage, { source = "blast" })
		end
	end
	if confirmed then
		Net.fireClient("HitConfirm", player, confirmed, false)
	end
	gunfireHeat(player, stateOf(player), pos, os.clock())
	if policeNear(pos, Config.policeHearing) then
		HeatService:Crime(player, "Explosion", pos)
	else
		WitnessService:Report(player, "Explosion", pos)
	end
end

-- A blast somebody set off without a grenade: a car they shot up, a tank shell. Hurts everybody but them.
function WeaponService:Blast(player: Player, pos: Vector3, radius: number, damage: number)
	local def = table.clone(Config.list.FRAG) :: any
	def.damage = damage
	def.grenade = table.clone(def.grenade)
	def.grenade.radius = radius
	explode(player, def, pos)
end

-- An officer's taser.
function WeaponService:Stun(player: Player)
	if not isStunned(player) then
		stun(player)
	end
end

-- ThrowGrenade(origin, velocity): the equipped grenade, checked like a shot, then flown and blown up here.
local function onThrow(player: Player, origin: Vector3, velocity: Vector3)
	local data = DataService:GetData(player)
	local character = player.Character
	if data == nil or character == nil or player:GetAttribute("Passive") == true or isStunned(player) then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local toolId = if tool then tool:GetAttribute("WeaponId") else nil
	local def = if type(toolId) == "string" then Config.list[toolId] else nil
	local g = if def and def.class == "grenade" then def.grenade else nil
	if def == nil or g == nil then
		return
	end
	local id = def.id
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
	local speed = velocity.Magnitude
	local tooFar = (origin - head.Position).Magnitude > Config.originTolerance
	if tooFar or speed > g.speed * SPEED_TOLERANCE or speed < 0.01 then
		warn(`[Weapon] bad throw from {player.Name}`)
		return
	end
	-- As with shots: the claimed origin may drift from the Head for lag, but never through a wall.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local gap = origin - head.Position
	if gap.Magnitude > 0.05 and Workspace:Raycast(head.Position, gap, params) ~= nil then
		return
	end
	local s = stateOf(player)
	local now = os.clock()
	if now - (s.lastShot[id] or -math.huge) < def.reloadSeconds * Config.rateTolerance then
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
	HealthService:EndProtection(player)
	-- The server time of the release (the throw arrives at it); other players' animators start the clip there.
	character:SetAttribute("ThrowAt", Workspace:GetServerTimeNow())
	publishTool(player, id)
	local magSize = def.mag
	task.delay(def.reloadSeconds, function()
		if states[player] == s then
			s.mags[id] = math.min(magSize, totalOf(player, id))
			publishTool(player, id)
		end
	end)

	local function cast(from: Vector3, delta: Vector3): (Vector3?, Vector3?)
		local result = Workspace:Raycast(from, delta, params)
		if result then
			return result.Position, result.Normal
		end
		return nil, nil
	end
	local flight = Grenade.simulate(origin, velocity, Workspace.Gravity, Grenade.STEP, g.maxFlight, cast)
	local blastPos, blastDelay = Grenade.blast(flight, g.fuse)
	broadcastGrenadeFx(player, origin, velocity, blastPos, blastDelay)
	task.delay(blastDelay, explode, player, def, blastPos)
end

local function onReload(player: Player, id: string)
	local def = Config.list[id]
	local data = DataService:GetData(player)
	local kit = isKit(player, id)
	if def == nil or data == nil or not (kit or data.ownedWeapons[id]) or isStunned(player) then
		return
	end
	if def.class == "grenade" then
		return -- a grenade refills by itself after a throw (onThrow)
	end
	local s = stateOf(player)
	local now = os.clock()
	local mag = s.mags[id] or 0
	local total = totalOf(player, id)
	if now < s.reloadingUntil or mag >= def.mag or total <= mag then
		return
	end
	local faster = player:GetAttribute("ReloadMul") -- worn gloves (InventoryService)
	local seconds = def.reloadSeconds * (if type(faster) == "number" then faster else 1)
	s.reloadingUntil = now + seconds
	task.delay(seconds, function()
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
	Net.onServerEvent("ThrowGrenade", onThrow)
	local function setup(player: Player)
		player:GetAttributeChangedSignal("Jailed"):Connect(function()
			WeaponService:RefreshTools(player)
		end)
		player.CharacterAdded:Connect(function(character: Model)
			stateOf(player).mags = {}
			task.defer(giveTools, player)
			watchArms(character)
			-- Equipping or unequipping a gun moves its Tool in or out of the character: re-sling the back.
			local function toolMoved(child: Instance)
				if child:IsA("Tool") then
					task.defer(refreshSling, player)
				end
			end
			character.ChildAdded:Connect(toolMoved)
			character.ChildRemoved:Connect(toolMoved)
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
