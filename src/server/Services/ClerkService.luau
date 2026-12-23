--!strict
-- Store clerks: every CornerStore robbery model gets one R6 clerk standing behind the
-- register. The clerk is anchored (poses do the reacting, it never walks):
--   threatened at gunpoint (ThreatenPrompt on the Head, shown by the client only while a
--     gun is aimed at it) -> hands up, the register opens quicker; they call the police once
--     the hands are down or the robber is gone;
--   a gunshot within 40 studs -> cowers (unless the hands are already up);
--   shot -> takes damage; at 0 it is knocked down and the crime is reported to witnesses.
-- A cowering or handsUp clerk stands again 30 s after the last threat or shot; a downed
-- clerk respawns 90 s later, but never while the store is cooling down.
-- Parts tagged ClerkSpot (attribute Shop) get somebody too, facing the way the part looks; they can't be robbed.
-- The prompt is validated here: the client's gate is only a convenience.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WitnessService = require(script.Parent.WitnessService)
local RobberyService = require(script.Parent.RobberyService)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Notify = require(script.Parent.Parent.Util.Notify)
local PoliceEvents = require(script.Parent.Parent.Util.PoliceEvents)
local Zones = require(script.Parent.Parent.Util.Zones)

local Body = require(game:GetService("ReplicatedStorage").Shared.Util.Body)

local BEHIND = 3 -- studs behind the register
local THREATEN_RANGE = 25
local THREATEN_SLACK = 2 -- latency allowance on the range check
local GUNSHOT_RADIUS = 40
local RESET_SECONDS = 30
local RESPAWN_SECONDS = 90
local RETRY_SECONDS = 5 -- a failed first build is retried this often
local HIP_HEIGHT = 3 -- R6 root part to the soles of the feet

local SKINS = {
	Color3.fromRGB(240, 200, 165),
	Color3.fromRGB(198, 146, 106),
	Color3.fromRGB(141, 96, 66),
	Color3.fromRGB(94, 64, 46),
}
local SHIRTS = {
	Color3.fromRGB(230, 120, 30),
	Color3.fromRGB(60, 140, 90),
	Color3.fromRGB(70, 110, 170),
}
local PANTS = Color3.fromRGB(55, 55, 65)

type Clerk = {
	store: Instance,
	spot: boolean, -- a ClerkSpot: `register` is the spot itself
	register: BasePart,
	volume: BasePart?,
	home: Vector3, -- where the root part stands (floor adjusted when the clerk is built)
	state: string, -- "stand" | "handsUp" | "cower" | "down" | "none" (not built yet)
	rig: Model?,
	prompt: ProximityPrompt?,
	resetAt: number,
	downAt: number,
	nextTryAt: number, -- when a failed spawn is retried
	spawning: boolean,
}

local ClerkService = {}

local clerks: { Clerk } = {}
local byRig: { [Model]: Clerk } = {}
local rng = Random.new()
local folder: Folder

local function rootOf(model: Model): BasePart?
	return model:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setPose(clerk: Clerk, state: string)
	local rig = clerk.rig
	if rig == nil then
		return
	end
	clerk.state = state
	NpcRig.pose(rig, state)
end

-- Where the clerk stands: BEHIND studs behind the register (away from the customers),
-- facing it. "Behind" is the side of the register inside the store volume, away from the
-- way the register part looks (the Register part faces the door).
local function homeFor(register: BasePart, volume: BasePart?): Vector3
	local look = register.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local pos = register.Position - look * BEHIND
	if volume and not Zones.contains(volume, pos) and Zones.contains(volume, register.Position + look * BEHIND) then
		pos = register.Position + look * BEHIND
	end
	return pos
end

local function floorY(rig: Model, at: Vector3, fallback: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { rig }
	local hit = Workspace:Raycast(at, Vector3.new(0, -14, 0), params)
	return if hit then hit.Position.Y else fallback
end

-- Rolls the clerk's server-side validation for a Threaten press.
local function validThreat(clerk: Clerk, player: Player): boolean
	local rig = clerk.rig
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if rig == nil or character == nil or humanoid == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return false
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return false
	end
	if player:GetAttribute("Police") == true then
		Notify.send(player, "Cops can't rob", "bad")
		return false
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local weaponId = if tool then tool:GetAttribute("WeaponId") else nil
	if weaponId == nil or weaponId == "STUN" then
		return false
	end
	local head = character:FindFirstChild("Head") :: BasePart?
	local clerkHead = rig:FindFirstChild("Head") :: BasePart?
	if head == nil or clerkHead == nil then
		return false
	end
	local offset = clerkHead.Position - head.Position
	if offset.Magnitude > THREATEN_RANGE + THREATEN_SLACK then
		return false
	end
	-- A clear line: the player's own body and the store's own fittings (counter,
	-- shelves) don't block it, anything else (a wall) does.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, clerk.store }
	local hit = Workspace:Raycast(head.Position, offset, params)
	return hit == nil or hit.Instance:IsDescendantOf(rig)
end

local function onThreaten(clerk: Clerk, player: Player)
	if clerk.state == "down" or clerk.state == "handsUp" or clerk.rig == nil then
		return
	end
	if not validThreat(clerk, player) then
		return
	end
	-- A store that is cooling down has nothing to give up, and a threat there is no crime.
	local storeState = clerk.store:GetAttribute("State")
	if storeState == "COOLDOWN" or storeState == "CLOSED" then
		return
	end
	local rig = clerk.rig :: Model
	local root = rootOf(rig)
	if root == nil then
		return
	end
	setPose(clerk, "handsUp")
	clerk.resetAt = os.clock() + RESET_SECONDS
	if clerk.prompt then
		clerk.prompt.Enabled = false
		clerk.prompt:SetAttribute("Blocked", true) -- the client gate hides a Blocked prompt
	end
	player:SetAttribute("Passive", false)
	RobberyService:SetClerkHeld(clerk.store)
	WitnessService:Report(player, "CornerStore", root.Position)
	Notify.send(player, "Hands up! Rob the register", "good")
end

local function threatPrompt(clerk: Clerk, rig: Model): ProximityPrompt?
	local head = rig:FindFirstChild("Head") :: BasePart?
	if head == nil then
		return nil
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = "ThreatenPrompt"
	prompt.ActionText = "Threaten"
	prompt.ObjectText = "Clerk"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = THREATEN_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = true
	prompt:SetAttribute("Blocked", false)
	prompt.Parent = head
	CollectionService:AddTag(prompt, "ThreatenPrompt")
	prompt.Triggered:Connect(function(player: Player)
		onThreaten(clerk, player)
	end)
	return prompt
end

local function spawn(clerk: Clerk)
	if clerk.spawning or clerk.rig ~= nil or clerk.store.Parent == nil then
		return
	end
	clerk.spawning = true
	local look = {
		skin = SKINS[rng:NextInteger(1, #SKINS)],
		shirt = SHIRTS[rng:NextInteger(1, #SHIRTS)],
		pants = PANTS,
	}
	local ok, result = pcall(NpcRig.build, look, "Clerk")
	clerk.spawning = false
	if not ok or typeof(result) ~= "Instance" then
		warn(`[Clerk] {clerk.store.Name}: could not build a clerk ({tostring(result)})`)
		clerk.nextTryAt = os.clock() + RETRY_SECONDS
		return
	end
	local rig = result :: Model
	local root = rootOf(rig)
	if root == nil or clerk.store.Parent == nil then
		rig:Destroy()
		clerk.nextTryAt = os.clock() + RETRY_SECONDS
		return
	end
	local from = Vector3.new(clerk.home.X, clerk.register.Position.Y, clerk.home.Z)
	-- A spot already lies on the floor.
	local y = (if clerk.spot then clerk.home.Y else floorY(rig, from, clerk.register.Position.Y - 2.2)) + HIP_HEIGHT
	local pos = Vector3.new(clerk.home.X, y, clerk.home.Z)
	rig.Parent = folder
	local stand = if clerk.spot
		then clerk.register.CFrame.Rotation + pos
		else CFrame.lookAt(pos, Vector3.new(clerk.register.Position.X, y, clerk.register.Position.Z))
	rig:PivotTo(stand * root.CFrame:ToObjectSpace(rig:GetPivot())) -- an R6 rig pivots about its head
	root.Anchored = true
	Body.setup(rig, "civilian")
	clerk.rig = rig
	clerk.state = "stand"
	clerk.prompt = if clerk.spot then nil else threatPrompt(clerk, rig)
	byRig[rig] = clerk
	NpcRig.pose(rig, "stand")
end

local function knockDown(clerk: Clerk, shooter: Player?)
	local rig = clerk.rig
	if rig == nil then
		return
	end
	local root = rootOf(rig)
	local at = if root then root.Position else clerk.home
	clerk.rig = nil
	clerk.state = "down"
	clerk.downAt = os.clock()
	byRig[rig] = nil
	if clerk.prompt then
		clerk.prompt:Destroy()
		clerk.prompt = nil
	end
	if root then
		root.Anchored = false
	end
	NpcRig.knockDown(rig)
	if shooter and shooter.Parent == Players then
		WitnessService:Report(shooter, "KnockdownCivilian", at)
		if shooter:GetAttribute("Police") == true then
			PoliceEvents.strike:Fire(shooter, "knocked down a civilian")
		end
	end
end

-- Public API --------------------------------------------------------------------------

-- A shot at a model: true when it is one of our clerks (the hit is then handled here).
function ClerkService:Shoot(model: Model, player: Player, damage: number, hit: Body.Hit?): boolean
	local clerk = byRig[model]
	if clerk == nil then
		return false
	end
	local rig = clerk.rig
	local humanoid = if rig then rig:FindFirstChildOfClass("Humanoid") else nil
	if rig == nil or humanoid == nil or clerk.state == "down" then
		return true
	end
	Body.take(rig, damage, hit)
	if humanoid.Health <= 0 then
		knockDown(clerk, player)
		return true
	end
	clerk.resetAt = os.clock() + RESET_SECONDS
	if clerk.state == "stand" then
		setPose(clerk, "cower")
	end
	return true
end

-- Gunfire at pos: clerks within 40 studs cower (hands already up stay up).
function ClerkService:Gunshot(pos: Vector3)
	for _, clerk in clerks do
		local rig = clerk.rig
		local root = if rig then rootOf(rig) else nil
		if root == nil or clerk.state == "down" then
			continue
		end
		if (root.Position - pos).Magnitude > GUNSHOT_RADIUS then
			continue
		end
		clerk.resetAt = os.clock() + RESET_SECONDS
		if clerk.state == "stand" then
			setPose(clerk, "cower")
		end
	end
end

-- Debug and tests: the clerk state of every store.
function ClerkService:GetClerks(): { { store: string, state: string } }
	local list = {}
	for _, clerk in clerks do
		table.insert(list, { store = clerk.store.Name, state = clerk.state })
	end
	return list
end

local function witnesses(pos: Vector3, radius: number)
	local list = {}
	for _, clerk in clerks do
		local rig = clerk.rig
		local root = if rig then rootOf(rig) else nil
		if rig == nil or root == nil or (root.Position - pos).Magnitude > radius then
			continue
		end
		table.insert(list, {
			model = rig,
			pos = root.Position + Vector3.new(0, 1.5, 0),
			ok = function()
				return clerk.rig == rig and clerk.state ~= "down"
			end,
			ready = function(criminal: Player)
				local theirs = criminal.Character and criminal.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				return clerk.state ~= "handsUp" or theirs == nil or (theirs.Position - root.Position).Magnitude > 28
			end,
			start = function()
				clerk.resetAt = os.clock() + RESET_SECONDS
				NpcRig.pose(rig, "stand")
				NpcRig.setAnim(rig, "call")
			end,
			stop = function()
				setPose(clerk, if clerk.state == "handsUp" then "stand" else clerk.state)
			end,
		})
	end
	return list
end

local function tick()
	local t = os.clock()
	for _, clerk in clerks do
		if clerk.store.Parent == nil then
			continue
		end
		local rig = clerk.rig
		if clerk.state == "none" then
			if rig == nil and not clerk.spawning and t >= clerk.nextTryAt then
				task.spawn(spawn, clerk)
			end
		elseif clerk.state == "down" then
			-- 90 s after the knockdown, and not while the store is being robbed or cooling down.
			local storeState = clerk.store:GetAttribute("State")
			local due = t - clerk.downAt >= RESPAWN_SECONDS and t >= clerk.nextTryAt and not clerk.spawning
			if due and storeState ~= "COOLDOWN" and storeState ~= "IN_PROGRESS" then
				task.spawn(spawn, clerk)
			end
		elseif rig ~= nil and rig.Parent == nil then
			-- Destroyed from outside: treat as down so it comes back.
			byRig[rig] = nil
			clerk.rig = nil
			clerk.state = "down"
			clerk.downAt = t
		elseif rig ~= nil and (clerk.state == "handsUp" or clerk.state == "cower") and t >= clerk.resetAt then
			setPose(clerk, "stand")
			if clerk.prompt then
				clerk.prompt.Enabled = true
				clerk.prompt:SetAttribute("Blocked", false)
			end
		end
	end
end

local function setup(model: Model)
	if model:GetAttribute("Kind") ~= "CornerStore" then
		return
	end
	local register: BasePart? = nil
	local volume: BasePart? = nil
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		if CollectionService:HasTag(d, "RobberyVolume") then
			volume = d
		elseif CollectionService:HasTag(d, "RobberyStep") and d:GetAttribute("Step") == "register" then
			register = d
		end
	end
	if register == nil then
		warn(`[Clerk] {model:GetFullName()}: no register step, no clerk`)
		return
	end
	local home = homeFor(register, volume)
	local clerk: Clerk = {
		store = model,
		spot = false,
		register = register,
		volume = volume,
		home = home,
		state = "none",
		rig = nil,
		prompt = nil,
		resetAt = 0,
		downAt = 0,
		nextTryAt = 0,
		spawning = false,
	}
	table.insert(clerks, clerk)
	task.spawn(spawn, clerk)
end

local function setupSpot(part: BasePart)
	local clerk: Clerk = {
		store = part,
		spot = true,
		register = part,
		volume = nil,
		home = part.Position,
		state = "none",
		rig = nil,
		prompt = nil,
		resetAt = 0,
		downAt = 0,
		nextTryAt = 0,
		spawning = false,
	}
	table.insert(clerks, clerk)
	task.spawn(spawn, clerk)
end

function ClerkService:Init()
	folder = Instance.new("Folder")
	folder.Name = "Clerks"
	folder.Parent = Workspace
end

function ClerkService:Start()
	WitnessService:AddSource(witnesses)
	for _, model in CollectionService:GetTagged("Robbery") do
		if model:IsA("Model") then
			local ok, err = pcall(setup, model)
			if not ok then
				warn(`[Clerk] {model.Name}: {tostring(err)}`)
			end
		end
	end
	for _, part in CollectionService:GetTagged("ClerkSpot") do
		if part:IsA("BasePart") then
			setupSpot(part)
		end
	end
	print(`[Clerk] {#clerks} clerks`)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[Clerk] tick failed: {tostring(err)}`)
			end
		end
	end)
end

return ClerkService
