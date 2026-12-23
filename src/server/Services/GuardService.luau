--!strict
-- Private security at heist sites. Every part tagged GuardPost is one guard's post; the post stands inside a Robbery
-- model, and that robbery's State decides when the guard works.
--   patrol:  walks between the post and its optional Patrol attribute (a Vector3 offset in the post's own space)
--   suspect: sees a robber (or anybody with a gun out) in front of him: warns first, for WARN_SECONDS
--   combat:  shoots while he has a clear line, walks towards the last place he saw them, calls the other posts in
-- A guard at 0 health is knocked down (NpcRig ragdoll) and comes back once the robbery has ended and RESPAWN_SECONDS
-- have passed. Guards never leave LEASH studs from their post. Weapons reach guards through GuardService:Shoot and :Stun
-- (WeaponService), exactly as they reach store clerks.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local WitnessService = require(script.Parent.WitnessService)
local Body = require(game:GetService("ReplicatedStorage").Shared.Util.Body)
local Limbs = require(game:GetService("ReplicatedStorage").Shared.Logic.Limbs)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Notify = require(script.Parent.Parent.Util.Notify)
local Loadout = require(script.Parent.Parent.Util.Loadout)
local NpcShot = require(script.Parent.Parent.Util.NpcShot)

local SIGHT = 75
local HEAR_GUNSHOT = 90
local VIEW_DOT = 0.35 -- about 70 degrees either side of where he looks
local WARN_SECONDS = 2.5
local SHOOT_EVERY = 0.9
local HIT_CHANCE = 0.5
local DAMAGE = 9
local LEASH = 70
local FORGET_SECONDS = 10
local RESPAWN_SECONDS = 120
local STUN_SECONDS = 8
local ACTIVE_RANGE = 260 -- guards with no player this close stand still

local SKINS = {
	Color3.fromRGB(240, 200, 165),
	Color3.fromRGB(198, 146, 106),
	Color3.fromRGB(141, 96, 66),
	Color3.fromRGB(94, 64, 46),
}
local SHIRT = Color3.fromRGB(38, 42, 52)
local PANTS = Color3.fromRGB(26, 28, 34)

type Guard = {
	post: BasePart,
	site: Model,
	rig: Model?,
	humanoid: Humanoid?,
	root: BasePart?,
	state: string, -- "none" | "patrol" | "suspect" | "combat" | "down"
	target: Player?,
	lastSeen: Vector3?,
	seenAt: number,
	warnedAt: number,
	shotAt: number,
	downAt: number,
	stunnedUntil: number,
	legOut: boolean,
	legAt: number,
	building: boolean,
	army: boolean, -- a soldier at Fort Gannet (tag ArmyPost): the base is always his business
}

local GuardService = {}

local guards: { Guard } = {}
local byRig: { [Model]: Guard } = {}
local rng = Random.new()
local warned: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local folder: Folder

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or player:GetAttribute("Downed") == true then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function armed(player: Player): boolean
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("WeaponId") ~= nil
end

local function clearLine(guard: Guard, at: Vector3, character: Model): boolean
	local root = guard.root
	if root == nil then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, character }
	local from = root.Position + Vector3.new(0, 1.5, 0)
	return Workspace:Raycast(from, at - from, params) == nil
end

-- Is this player somebody the guard acts on? Cops, jailed and passive players never are.
local function hostile(guard: Guard, player: Player): boolean
	if player:GetAttribute("Police") == true or player:GetAttribute("Jailed") == true then
		return false
	end
	-- Heat 3 and up: he knows who just robbed the place, so the getaway is still under fire once the job is done.
	return guard.site:GetAttribute("State") == "IN_PROGRESS"
		or HeatService:GetHeat(player) >= 3
		or (armed(player) and player:GetAttribute("Passive") ~= true)
end

local function look(guard: Guard): (Player?, BasePart?)
	local root = guard.root :: BasePart
	local best: Player?, bestRoot: BasePart?, bestDist = nil, nil, SIGHT
	for _, player in Players:GetPlayers() do
		local r = rootOf(player)
		if r == nil or not hostile(guard, player) then
			continue
		end
		local offset = r.Position - root.Position
		local dist = offset.Magnitude
		-- Soft shoes (attribute Quiet) shorten how far off a guard who is not yet fighting notices them.
		local quiet = player:GetAttribute("Quiet")
		local reach = if guard.state ~= "combat" and type(quiet) == "number" then 1 - quiet else 1
		if dist >= math.min(bestDist, SIGHT * reach) or dist < 0.1 then
			continue
		end
		-- In combat he looks all round; on patrol he has to be facing them (or be within arm's reach).
		if guard.state ~= "combat" and dist > 8 * reach and offset.Unit:Dot(root.CFrame.LookVector) < VIEW_DOT then
			continue
		end
		if clearLine(guard, r.Position, player.Character :: Model) then
			best, bestRoot, bestDist = player, r, dist
		end
	end
	return best, bestRoot
end

local function walkTo(guard: Guard, at: Vector3)
	local humanoid = guard.humanoid
	if humanoid == nil or guard.post:GetAttribute("Static") == true then
		return -- Static: a guard on a moving train holds his spot and shoots from it
	end
	local offset = (at - guard.post.Position) * Vector3.new(1, 0, 1)
	if offset.Magnitude > LEASH then
		at = guard.post.Position + offset.Unit * LEASH
	end
	humanoid:MoveTo(at)
end

local function faceTo(guard: Guard, at: Vector3)
	local root = guard.root
	if root then
		local flat = Vector3.new(at.X, root.Position.Y, at.Z)
		if (flat - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, flat)
		end
	end
end

local function alert(site: Model, at: Vector3, t: number)
	for _, g in guards do
		if g.site == site and g.rig ~= nil and g.state ~= "combat" then
			g.state = "combat"
			g.lastSeen = at
			g.seenAt = t
		end
	end
end

local function spawn(guard: Guard)
	if guard.building or guard.rig then
		return
	end
	guard.building = true
	local ok, result = pcall(
		NpcRig.build,
		{ skin = SKINS[rng:NextInteger(1, #SKINS)], shirt = SHIRT, pants = PANTS },
		"Guard",
		if guard.army then "swat" else nil
	)
	guard.building = false
	if not ok or typeof(result) ~= "Instance" then
		warn(`[Guard] {guard.site.Name}: {tostring(result)}`)
		guard.downAt = os.clock()
		return
	end
	local rig = result :: Model
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil then
		rig:Destroy()
		return
	end
	humanoid.WalkSpeed = 9
	Body.setup(rig, "guard")
	Loadout.kit(rig, if guard.army then "soldier" else "officer")
	CollectionService:AddTag(rig, "HeistGuard")
	rig.Parent = folder
	rig:PivotTo(guard.post.CFrame + Vector3.new(0, 3, 0))
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
	guard.rig, guard.humanoid, guard.root = rig, humanoid, root
	guard.state = "patrol"
	guard.target, guard.lastSeen = nil, nil
	byRig[rig] = guard
	NpcRig.pose(rig, "stand")
end

local function dropRig(guard: Guard)
	if guard.rig then
		byRig[guard.rig] = nil
	end
	guard.rig, guard.humanoid, guard.root, guard.target = nil, nil, nil, nil
	guard.state = "down"
	guard.downAt = os.clock()
end

local function shoot(guard: Guard, player: Player, at: BasePart, t: number)
	if t - guard.shotAt < SHOOT_EVERY then
		return
	end
	local arms = Limbs.armsLeft(Body.brokenOf(guard.rig :: Model))
	if arms == 0 then
		return
	end
	guard.shotAt = t
	NpcRig.markShot(guard.rig :: Model)
	-- A sprinting target is harder to hit.
	local speed = (at.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local hit = rng:NextNumber() < HIT_CHANCE * (if speed > 18 then 0.6 else 1) * (if arms == 1 then 0.5 else 1)
	NpcShot.show(Loadout.muzzle(guard.rig :: Model) or at.Position, at.Position, hit)
	if hit then
		HealthService:Damage(player, if guard.army then DAMAGE + 4 else DAMAGE, "guard", nil)
	end
end

local function think(guard: Guard, t: number)
	local root, humanoid = guard.root, guard.humanoid
	if root == nil or humanoid == nil or t < guard.stunnedUntil then
		return
	end
	local static = guard.post:GetAttribute("Static") == true
	if
		root.Position.Y < guard.post.Position.Y - 30
		or (static and (root.Position - guard.post.Position).Magnitude > 14)
	then
		root.CFrame = guard.post.CFrame + Vector3.new(0, 3, 0) -- fell off the site
	end
	local player, at = look(guard)
	if player and at then
		guard.target, guard.lastSeen, guard.seenAt = player, at.Position, t
		faceTo(guard, at.Position)
		if guard.state == "patrol" then
			guard.state = "suspect"
			guard.warnedAt = t
			walkTo(guard, root.Position)
			-- One warning per site, not one from every guard who turns round.
			if t - (warned[player] or 0) > 8 then
				warned[player] = t
				Notify.send(
					player,
					if guard.army then "Soldier: get on the ground!" else "Security: drop the weapon and leave!",
					"heat"
				)
			end
		elseif guard.state == "suspect" and t - guard.warnedAt >= WARN_SECONDS then
			alert(guard.site, at.Position, t)
		end
		if guard.state == "combat" then
			humanoid.WalkSpeed = 13
			if (at.Position - root.Position).Magnitude > 28 then
				walkTo(guard, at.Position)
			else
				walkTo(guard, root.Position)
			end
			shoot(guard, player, at, t)
		end
		return
	end
	if guard.state ~= "patrol" then
		if t - guard.seenAt > FORGET_SECONDS then
			guard.state, guard.target, guard.lastSeen = "patrol", nil, nil
			humanoid.WalkSpeed = 9
		elseif guard.state == "combat" and guard.lastSeen then
			walkTo(guard, guard.lastSeen)
		end
		return
	end
	if t >= guard.legAt then
		guard.legAt = t + rng:NextNumber(7, 12)
		guard.legOut = not guard.legOut
		local patrol = guard.post:GetAttribute("Patrol")
		local goal = guard.post.Position
		if guard.legOut and typeof(patrol) == "Vector3" then
			goal = guard.post.CFrame:PointToWorldSpace(patrol)
		end
		walkTo(guard, goal)
	end
end

-- Weapons -----------------------------------------------------------------------------------

-- A shot at a model: true when it is one of ours (the hit is then handled here).
function GuardService:Shoot(model: Model, player: Player, damage: number, hit: Body.Hit?): boolean
	local guard = byRig[model]
	if guard == nil then
		return CollectionService:HasTag(model, "HeistGuard")
	end
	local humanoid, root = guard.humanoid, guard.root
	if humanoid == nil or root == nil then
		return true
	end
	Body.take(model, damage, hit)
	local t = os.clock()
	local from = rootOf(player)
	alert(guard.site, if from then from.Position else root.Position, t)
	if humanoid.Health <= 0 then
		dropRig(guard)
		NpcRig.knockDown(model)
		WitnessService:Report(player, "KnockdownCivilian", root.Position)
	end
	return true
end

-- The quiet option: a stunned guard stands still and sees nothing for a while.
function GuardService:Stun(model: Model): boolean
	local guard = byRig[model]
	if guard == nil or guard.humanoid == nil or guard.root == nil then
		return false
	end
	guard.stunnedUntil = os.clock() + STUN_SECONDS
	walkTo(guard, guard.root.Position)
	NpcRig.pose(model, "cower")
	task.delay(STUN_SECONDS, function()
		if guard.rig == model then
			NpcRig.pose(model, "stand")
		end
	end)
	return true
end

function GuardService:Gunshot(pos: Vector3)
	local t = os.clock()
	for _, g in guards do
		if g.root and g.state ~= "combat" and (g.root.Position - pos).Magnitude <= HEAR_GUNSHOT then
			g.state, g.lastSeen, g.seenAt = "combat", pos, t
		end
	end
end

-- Debug and tests.
function GuardService:GetGuards(): { { site: string, state: string } }
	local list = {}
	for _, g in guards do
		table.insert(list, { site = g.site.Name, state = g.state })
	end
	return list
end

local function tick()
	local t = os.clock()
	local spots: { Vector3 } = {}
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if r then
			table.insert(spots, r.Position)
		end
	end
	for _, g in guards do
		local near = false
		for _, at in spots do
			if (at - g.post.Position).Magnitude < ACTIVE_RANGE then
				near = true
				break
			end
		end
		if g.rig ~= nil and g.rig.Parent == nil then
			dropRig(g)
		end
		if g.rig then
			if near then
				think(g, t)
			end
		elseif
			near
			and not g.building
			and (g.state == "none" or t - g.downAt > RESPAWN_SECONDS)
			and (g.army or g.site:GetAttribute("State") ~= "IN_PROGRESS")
		then
			task.spawn(spawn, g)
		end
	end
end

function GuardService:Init()
	folder = Instance.new("Folder")
	folder.Name = "Guards"
	folder.Parent = Workspace
end

-- A guard radios it in without putting the gun down.
local function witnesses(pos: Vector3, radius: number)
	local list = {}
	for _, g in guards do
		local rig, root = g.rig, g.root
		if rig == nil or root == nil or (root.Position - pos).Magnitude > radius then
			continue
		end
		table.insert(list, {
			model = rig,
			pos = root.Position + Vector3.new(0, 1.5, 0),
			ok = function()
				return g.rig == rig and os.clock() >= g.stunnedUntil
			end,
		})
	end
	return list
end

function GuardService:Start()
	WitnessService:AddSource(witnesses)
	for _, post in CollectionService:GetTagged("GuardPost") do
		local site = post:FindFirstAncestorWhichIsA("Model")
		while site and not CollectionService:HasTag(site, "Robbery") do
			site = site:FindFirstAncestorWhichIsA("Model")
		end
		if site == nil or not post:IsA("BasePart") then
			warn(`[Guard] {post:GetFullName()} is not inside a Robbery model`)
			continue
		end
		table.insert(
			guards,
			{
				post = post,
				site = site,
				state = "none",
				seenAt = 0,
				warnedAt = 0,
				shotAt = 0,
				downAt = 0,
				stunnedUntil = 0,
				legOut = false,
				legAt = 0,
				building = false,
				army = false,
			} :: Guard
		)
	end
	for _, post in CollectionService:GetTagged("ArmyPost") do
		-- Whoever they see on the base is an intruder, so the site is always "in progress".
		local site = post.Parent :: any
		site:SetAttribute("State", "IN_PROGRESS")
		table.insert(
			guards,
			{
				post = post,
				site = site,
				state = "none",
				seenAt = 0,
				warnedAt = 0,
				shotAt = 0,
				downAt = 0,
				stunnedUntil = 0,
				legOut = false,
				legAt = 0,
				building = false,
				army = true,
			} :: Guard
		)
	end
	print(`[Guard] {#guards} posts`)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[Guard] tick failed: {tostring(err)}`)
			end
		end
	end)
end

return GuardService
