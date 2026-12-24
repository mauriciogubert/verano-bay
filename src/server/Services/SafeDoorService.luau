--!strict
-- SafeDoorService: the front doors and windows of the safehouses (tag SafeDoor, built by tools/studio/BuildSafeDoors).
--   * E opens and shuts a door, K locks it: from inside, or for whoever has their home there and their crew (rules in
--     Logic/Safehouse). A locked door only opens for them and for people inside. It unlocks when nobody is home.
--   * A window breaks when it is shot and is then a way in. It is mended a while later, once nobody is near.
--   * Officers on foot ask Guide for the way round the walls (PoliceAIService). At a locked house they gather outside a
--     window, shoot it out after a warning, and climb in one by one. Until then nobody inside can be shot or caught.
-- Attributes: Open, Locked on the SafeDoor model, Broken on a Window (SafeWindowController draws the glass flying).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Safehouse = require(ReplicatedStorage.Shared.Logic.Safehouse)
local DataService = require(script.Parent.DataService)
local HeatService = require(script.Parent.HeatService)
local PoliceAIService = require(script.Parent.PoliceAIService)
local SocialService = require(script.Parent.SocialService)
local WeaponService = require(script.Parent.WeaponService)
local Loadout = require(script.Parent.Parent.Util.Loadout)
local Notify = require(script.Parent.Parent.Util.Notify)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local NpcShot = require(script.Parent.Parent.Util.NpcShot)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local SWING = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SWUNG = math.rad(85)
local REACH = 14 -- studs from the middle of the door
local TICK = 0.25
local FORGET = 3 -- an officer who has not asked the way for this long is no longer part of the siege
local GATHER = 60 -- studs from the walls: officers this close have the house surrounded
local SHOTS, SHOT_EVERY = 3, 0.4 -- the last one breaks the glass
local GREEN, RED = Color3.fromRGB(70, 224, 138), Color3.fromRGB(230, 58, 48)

type Leaf = { hinge: BasePart, panel: BasePart, shut: CFrame, side: number }
type Window = {
	model: Model,
	pane: BasePart,
	shards: { BasePart },
	glass: number, -- the pane's transparency when it is whole
	x: number,
	entry: boolean, -- officers come in by this one
	brokenAt: number?,
	busyUntil: number, -- somebody is climbing through
}
type Officer = { post: number, at: number }
type Siege = {
	targets: { [Player]: number }, -- when an officer last came for them
	officers: { [Model]: Officer },
	window: Window,
	warnedAt: number?,
	shots: number,
}
type House = {
	model: Model,
	name: string,
	frame: CFrame,
	leaves: { Leaf },
	lights: { BasePart },
	windows: { Window },
	doorPrompt: ProximityPrompt,
	lockPrompt: ProximityPrompt,
	open: boolean,
	locked: boolean,
	swinging: boolean,
	shutAt: number?, -- a locked door that was opened shuts itself then
	emptySince: number?,
	siege: Siege?,
}

local SafeDoorService = {}

local houses: { [Instance]: House } = {}
local windows: { [Instance]: Window } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if humanoid and humanoid.Health > 0 then root else nil
end

local function isInside(house: House, player: Player): boolean
	local root = rootOf(player)
	return root ~= nil and Safehouse.inside(house.frame:PointToObjectSpace(root.Position))
end

local function livesIn(house: House, player: Player): boolean
	local data = DataService:GetData(player)
	return data ~= nil and data.home == house.name
end

-- What this player is to the house, or nil when they cannot use its door right now.
local function whoIs(house: House, player: Player): Safehouse.Who?
	local root = rootOf(player)
	if root == nil or player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return nil
	end
	if (root.Position - (house.frame * CFrame.new(0, 3, Safehouse.FRONT)).Position).Magnitude > REACH then
		return nil
	end
	local crew = false
	for _, member in SocialService:GetCrew(player) or {} do
		crew = crew or (member ~= player and livesIn(house, member))
	end
	return {
		inside = isInside(house, player),
		home = livesIn(house, player),
		crew = crew,
		police = player:GetAttribute("Police") == true,
	}
end

-- Doors ----------------------------------------------------------------------------------------------

local function show(house: House)
	house.model:SetAttribute("Open", house.open)
	house.model:SetAttribute("Locked", house.locked)
	house.doorPrompt.ActionText = if house.open then "Close" else "Open"
	house.doorPrompt.ObjectText = if house.locked then "Door, locked" else "Door"
	house.lockPrompt.ActionText = if house.locked then "Unlock" else "Lock"
	for _, light in house.lights do
		light.Color = if house.locked then RED else GREEN
	end
end

local function setLocked(house: House, locked: boolean)
	if house.locked ~= locked then
		house.locked = locked
		show(house)
	end
end

local function inDoorway(house: House, position: Vector3): boolean
	local p = house.frame:PointToObjectSpace(position)
	return math.abs(p.X) < 4.6 and math.abs(p.Z - Safehouse.FRONT) < 2.4 and math.abs(p.Y) < 9
end

local function blocked(house: House): boolean
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and inDoorway(house, root.Position) then
			return true
		end
	end
	for _, rig in CollectionService:GetTagged("PoliceOfficer") do
		local root = rig:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and inDoorway(house, root.Position) then
			return true
		end
	end
	return false
end

-- Nobody bumps into a leaf that is moving or stands open; a shut one is a wall again.
local function swing(house: House, open: boolean)
	if house.swinging or house.open == open then
		return
	end
	house.open, house.swinging, house.shutAt = open, true, nil
	house.emptySince = nil -- count again: whoever opened it may only be on the way in
	for _, leaf in house.leaves do
		leaf.panel.CanCollide = false
		local goal = if open then leaf.shut * CFrame.Angles(0, leaf.side * SWUNG, 0) else leaf.shut
		TweenService:Create(leaf.hinge, SWING, { CFrame = goal }):Play()
	end
	show(house)
	task.delay(SWING.Time + 0.05, function()
		house.swinging = false
		if house.open then
			return
		elseif blocked(house) then
			swing(house, true) -- somebody ran into it while it shut
			if house.locked then
				house.shutAt = os.clock() + Safehouse.LATCH_SECONDS
			end
			return
		end
		for _, leaf in house.leaves do
			leaf.panel.CanCollide = true
		end
	end)
end

local function useDoor(house: House, player: Player)
	local who = whoIs(house, player)
	if who == nil or house.swinging then
		return
	end
	if house.open then
		if blocked(house) then
			Notify.send(player, "Somebody is standing in the door", "info")
		else
			swing(house, false)
		end
		return
	end
	if not Safehouse.mayOpen(house.locked, who) then
		Notify.send(player, if who.police then "Locked. The windows are only glass" else "It's locked", "bad")
		return
	end
	if house.locked and not Safehouse.mayLock(who) then
		setLocked(house, false) -- police letting themselves out
	end
	swing(house, true)
	if house.locked then
		house.shutAt = os.clock() + Safehouse.LATCH_SECONDS
	end
end

local function useLock(house: House, player: Player)
	local who = whoIs(house, player)
	if who == nil or house.swinging then
		return
	end
	if not Safehouse.mayLock(who) then
		Notify.send(player, "You can only lock it from inside", "bad")
		return
	end
	if house.locked then
		setLocked(house, false)
		house.shutAt = nil
		return
	end
	if house.open then
		if blocked(house) then
			Notify.send(player, "Somebody is standing in the door", "info")
			return
		end
		swing(house, false)
	end
	house.emptySince = nil
	setLocked(house, true)
end

-- Windows --------------------------------------------------------------------------------------------

local function setGlass(window: Window, whole: boolean)
	local pane = window.pane
	pane.Transparency = if whole then window.glass else 1
	pane.CanCollide, pane.CanQuery = whole, whole
	for _, shard in window.shards do
		shard.Transparency = if whole then 1 else 0.35
	end
	window.brokenAt = if whole then nil else os.clock()
	window.model:SetAttribute("Broken", not whole)
end

local function nearestTo(at: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			best = math.min(best, (root.Position - at).Magnitude)
		end
	end
	for _, rig in CollectionService:GetTagged("PoliceOfficer") do
		local root = rig:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			best = math.min(best, (root.Position - at).Magnitude)
		end
	end
	return best
end

-- The broken window officers can use that is closest to p.
local function wayThrough(house: House, p: Vector3): Window?
	local best: Window? = nil
	for _, window in house.windows do
		if window.entry and window.brokenAt then
			if best == nil or math.abs(window.x - p.X) < math.abs((best :: Window).x - p.X) then
				best = window
			end
		end
	end
	return best
end

-- Up onto the sill, over it and down into the room: the officer is carried along that line.
local function climb(house: House, window: Window, rig: Model, root: BasePart)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	local start = house.frame:PointToObjectSpace(root.Position)
	local line = {
		{ point = start, at = 0 },
		{ point = Vector3.new(window.x, 7.4, -22.9), at = 0.5 },
		{ point = Vector3.new(window.x, 7.4, -18.7), at = 0.95 },
		{ point = Vector3.new(window.x, 3.6, Safehouse.IN), at = 1.25 },
	}
	window.busyUntil = os.clock() + 1.8
	rig:SetAttribute("Climbing", true)
	root.Anchored = true
	task.spawn(function()
		local t = 0
		while t < line[#line].at and humanoid.Health > 0 and rig:IsDescendantOf(Workspace) do
			t += RunService.Heartbeat:Wait()
			for i = 2, #line do
				local a, b = line[i - 1], line[i]
				if t <= b.at or i == #line then
					local p = a.point:Lerp(b.point, math.clamp((t - a.at) / (b.at - a.at), 0, 1))
					root.CFrame = house.frame * CFrame.new(p) * CFrame.Angles(0, math.pi, 0) -- facing the room
					break
				end
			end
		end
		root.Anchored = false
		if root:IsDescendantOf(Workspace) then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
		rig:SetAttribute("Climbing", nil)
	end)
end

-- Police ---------------------------------------------------------------------------------------------

-- One more officer outside a locked house. Returns which place outside the window is theirs.
local function join(house: House, window: Window, rig: Model, target: Player, now: number): number
	local siege = house.siege
	if siege == nil then
		siege = { targets = {}, officers = {}, window = window, warnedAt = nil, shots = 0 }
		house.siege = siege
	end
	local s = siege :: Siege
	s.targets[target] = now
	local officer = s.officers[rig]
	if officer == nil then
		local taken: { [number]: boolean } = {}
		for _, other in s.officers do
			taken[other.post] = true
		end
		local post = 1
		while taken[post] do
			post += 1
		end
		officer = { post = post, at = now }
		s.officers[rig] = officer
	end
	officer.at = now
	return officer.post
end

-- Where an officer on foot at `at` has to walk now to get to `goal`, when a safehouse's walls are in between; nil when
-- they are not. Opens doors, and sends them through a broken window when they stand in front of it.
function SafeDoorService:Guide(rig: Model, at: Vector3, goal: Vector3, target: Player?): Vector3?
	for _, house in houses do
		local p, g = house.frame:PointToObjectSpace(at), house.frame:PointToObjectSpace(goal)
		local indoors = Safehouse.inside(p) and p.Z > Safehouse.ROOM
		if indoors == Safehouse.inside(g) then
			if indoors then
				local way = Safehouse.roundBed(p, g)
				return if way then house.frame:PointToWorldSpace(way) else nil
			end
			continue
		end
		if indoors then
			local way, through = Safehouse.wayOut(p, 0)
			if through then
				setLocked(house, false)
				swing(house, true)
			end
			return house.frame:PointToWorldSpace(way)
		end
		if house.open or not house.locked then
			local way, through = Safehouse.wayIn(p, 0)
			if through then
				swing(house, true)
			end
			return house.frame:PointToWorldSpace(way)
		end
		local now = os.clock()
		local window = wayThrough(house, p)
		if window then
			local way, through = Safehouse.wayIn(p, window.x)
			if not through then
				return house.frame:PointToWorldSpace(way)
			end
			local root = rig:FindFirstChild("HumanoidRootPart")
			if now >= window.busyUntil and root and root:IsA("BasePart") then
				climb(house, window, rig, root)
			end
			return at -- their turn comes
		end
		-- Every window is whole. Without knowing that this is the house they only hang around in front of it.
		local plan: Window? = nil
		for _, w in house.windows do
			if w.entry then
				plan = w
				break
			end
		end
		if plan == nil then
			return nil
		end
		local unit = rig:GetAttribute("PoliceUnitId")
		local post = 1 + (if type(unit) == "number" then unit else 0) % 8
		if target and Safehouse.distance(p) < GATHER then
			local last = HeatService:GetLastSeen(target)
			local seenAt = if last then house.frame:PointToObjectSpace(last) else nil
			if Safehouse.known(HeatService:IsSeen(target), seenAt) then
				post = join(house, plan, rig, target, now)
			end
		end
		return house.frame:PointToWorldSpace(Safehouse.around(p, Safehouse.post(post, plan.x)))
	end
	return nil
end

-- The officer who stands closest to the window, once somebody has got there.
local function shooterFor(house: House, siege: Siege): Model?
	local best: Model?, near = nil, 16
	for rig in siege.officers do
		local root = rig:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local p = house.frame:PointToObjectSpace(root.Position)
			local away = (Vector3.new(p.X, 0, p.Z) - Vector3.new(siege.window.x, 0, Safehouse.OUT)).Magnitude
			if away < near then
				best, near = rig, away
			end
		end
	end
	return best
end

local function updateSiege(house: House, siege: Siege, now: number)
	for rig, officer in siege.officers do
		if now - officer.at > FORGET or not CollectionService:HasTag(rig, "PoliceOfficer") or rig.Parent == nil then
			siege.officers[rig] = nil
		end
	end
	for player, at in siege.targets do
		if
			now - at > FORGET
			or player.Parent ~= Players
			or HeatService:GetHeat(player) <= 0
			or not isInside(house, player)
		then
			siege.targets[player] = nil
		end
	end
	if next(siege.officers) == nil or next(siege.targets) == nil or not house.locked or siege.window.brokenAt then
		house.siege = nil
		return
	end
	local shooter = shooterFor(house, siege)
	if shooter == nil then
		return
	end
	if siege.warnedAt == nil then
		siege.warnedAt = now
		for _, player in Players:GetPlayers() do
			if isInside(house, player) then
				Notify.send(player, "The police are outside. They're coming through the window", "heat")
			end
		end
		return
	end
	if now < (siege.warnedAt :: number) + Safehouse.WARN_SECONDS + siege.shots * SHOT_EVERY then
		return
	end
	siege.shots += 1
	local pane = siege.window.pane
	NpcRig.markShot(shooter)
	NpcShot.show(Loadout.muzzle(shooter) or shooter:GetPivot().Position, pane.Position, true)
	if siege.shots >= SHOTS then
		setGlass(siege.window, false)
		house.siege = nil
	end
end

-- Four times a second ---------------------------------------------------------------------------------

local function update(house: House, now: number)
	local home = false
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Police") ~= true and isInside(house, player) then
			home = true
			break
		end
	end
	house.emptySince = if home then nil else house.emptySince or now
	local emptySince = house.emptySince
	if Safehouse.unlocks(if emptySince then now - emptySince else nil) then
		setLocked(house, false)
		if house.open and not house.swinging and not blocked(house) then
			swing(house, false)
		end
	elseif house.shutAt and now >= house.shutAt and not house.swinging and not blocked(house) then
		swing(house, false)
	end
	for _, window in house.windows do
		local brokenAt = window.brokenAt
		if brokenAt and now - brokenAt >= Safehouse.MEND_SECONDS then
			if Safehouse.mends(now - brokenAt, nearestTo(window.pane.Position)) then
				setGlass(window, true)
			end
		end
	end
	local siege = house.siege
	if siege then
		updateSiege(house, siege, now)
	end
end

-- Setting up -----------------------------------------------------------------------------------------

local function newPrompt(post: BasePart, name: string, key: Enum.KeyCode, pad: Enum.KeyCode): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = name
	prompt.KeyboardKeyCode = key
	prompt.GamepadKeyCode = pad
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = post
	return prompt
end

local function setup(model: Instance)
	if not model:IsA("Model") or houses[model] or not model:IsDescendantOf(Workspace) then
		return
	end
	local frame, name = model:GetAttribute("Frame"), model:GetAttribute("Safehouse")
	local door, post = model:FindFirstChild("Door"), model:FindFirstChild("DoorPost")
	if typeof(frame) ~= "CFrame" or type(name) ~= "string" or door == nil or not (post and post:IsA("BasePart")) then
		warn(`[SafeDoor] {model:GetFullName()} is not complete`)
		return
	end
	local leaves: { Leaf } = {}
	for side, hingeName in { [-1] = "HingeL", [1] = "HingeR" } do
		local hinge = door:FindFirstChild(hingeName) :: BasePart?
		if hinge then
			for _, weld in door:GetDescendants() do
				if weld:IsA("WeldConstraint") and weld.Part0 == hinge and weld.Part1 and weld.Part1.Name == "Panel" then
					table.insert(leaves, { hinge = hinge, panel = weld.Part1, shut = hinge.CFrame, side = side })
				end
			end
		end
	end
	local house: House = {
		model = model,
		name = name,
		frame = frame,
		leaves = leaves,
		lights = {},
		windows = {},
		doorPrompt = newPrompt(post, "DoorPrompt", Enum.KeyCode.E, Enum.KeyCode.ButtonY),
		lockPrompt = newPrompt(post, "LockPrompt", Enum.KeyCode.K, Enum.KeyCode.DPadDown),
		open = false,
		locked = false,
		swinging = false,
		shutAt = nil,
		emptySince = nil,
		siege = nil,
	}
	CollectionService:AddTag(house.lockPrompt, "NonPolicePrompt") -- police players do not get to see it
	for _, child in model:GetChildren() do
		if child.Name == "LockLight" and child:IsA("BasePart") then
			table.insert(house.lights, child)
		elseif child.Name == "Window" and child:IsA("Model") then
			local pane, x = child:FindFirstChild("Pane"), child:GetAttribute("X")
			if pane and pane:IsA("BasePart") and type(x) == "number" then
				local window: Window = {
					model = child,
					pane = pane,
					shards = {},
					glass = pane.Transparency,
					x = x,
					entry = child:GetAttribute("Entry") == true,
					brokenAt = nil,
					busyUntil = 0,
				}
				for _, shard in child:GetChildren() do
					if shard.Name == "Shard" and shard:IsA("BasePart") then
						table.insert(window.shards, shard)
					end
				end
				table.insert(house.windows, window)
				windows[child] = window
			end
		end
	end
	houses[model] = house
	PlayerPositions.addHome(model)
	local walls = model.Parent and model.Parent:FindFirstChild("SV_Safehouse")
	if walls then
		PlayerPositions.addHome(walls)
	end
	house.doorPrompt.Triggered:Connect(function(player: Player)
		useDoor(house, player)
	end)
	house.lockPrompt.Triggered:Connect(function(player: Player)
		useLock(house, player)
	end)
	show(house)
end

function SafeDoorService:Start()
	for _, model in CollectionService:GetTagged("SafeDoor") do
		setup(model)
	end
	CollectionService:GetInstanceAddedSignal("SafeDoor"):Connect(setup)
	WeaponService:OnTarget("SafeWindow", function(model)
		local window = windows[model]
		if window and window.brokenAt == nil then
			setGlass(window, false)
		end
		return nil
	end)
	-- Officers round a house know who is in it, even though they cannot see them.
	PoliceAIService:AddSight(function(player: Player, _pos: Vector3)
		for _, house in houses do
			if house.siege and (house.siege :: Siege).targets[player] then
				return true
			end
		end
		return false
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			for _, house in houses do
				update(house, now)
			end
		end
	end)
end

return SafeDoorService
