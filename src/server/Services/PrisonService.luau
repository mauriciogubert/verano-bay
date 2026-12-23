--!strict
-- Life inside the Lockup (the building is made by ServerStorage.Tools.BuildPrison; ArrestService keeps the sentence).
--   Cells    the doors stand open, so inmates have the run of the block, yard, laundry and plate shop
--   Jobs     hold at a JailJob station: JOB_SECONDS off the sentence, then that station rests for that inmate
--   Stashes  searching a JailStash may turn up wire cutters (player attribute Cutters)
--   Service gate  cutters open the JailFence grille: a second way out besides the vent, duct and wall
--   Officers walk the JailPatrol routes. One who sees cutters up close, or an escape in progress, gives chase;
--            being caught costs what the searchlight costs (ArrestService:Caught)
--   Lockdown after every escape: alarm lamps flash and officers also chase inmates who are outside the cell block

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArrestService = require(script.Parent.ArrestService)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Notify = require(script.Parent.Parent.Util.Notify)

local JOB_SECONDS = 8
local JOB_HOLD = 4
local JOB_REST = 12
local SEARCH_HOLD = 2
local SEARCH_REST = 15
local FIND_CHANCE = 0.4
local CUT_HOLD = 5
local REACH = 14
local LOCKDOWN_SECONDS = 25
local LOCKDOWN_GRACE = 8
local DOOR_SLIDE = 6.6

local SIGHT_ESCAPE = 55
local SIGHT_CUTTERS = 16
local VIEW_DOT = 0.3
local CATCH_RANGE = 5
local ACTIVE_RANGE = 260

local SHIRT = Color3.fromRGB(86, 96, 74)
local PANTS = Color3.fromRGB(44, 48, 42)
local SKINS = { Color3.fromRGB(240, 200, 165), Color3.fromRGB(198, 146, 106), Color3.fromRGB(141, 96, 66) }

type Officer = {
	route: { BasePart },
	leg: number,
	legAt: number,
	rig: Model?,
	humanoid: Humanoid?,
	root: BasePart?,
	building: boolean,
	chasing: Player?,
	seenAt: number,
}

local PrisonService = {}

local officers: { Officer } = {}
local folder: Folder
local lockdownAt = -math.huge
local rested: { [Player]: { [Instance]: number } } = {}
local yard: BasePart? = nil

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Triggered is a client's claim: check the inmate really is at the part.
local function inmateAt(player: Player, part: BasePart): boolean
	local root = rootOf(player)
	return ArrestService:IsJailed(player) and root ~= nil and (root.Position - part.Position).Magnitude <= REACH
end

local function resting(player: Player, part: Instance): boolean
	local list = rested[player]
	return list ~= nil and (list[part] or 0) > os.clock()
end

local function rest(player: Player, part: Instance, seconds: number)
	local list = rested[player] or {}
	list[part] = os.clock() + seconds
	rested[player] = list
end

local function prompt(part: Instance, action: string, object: string, hold: number, run: (Player) -> ())
	local p = Instance.new("ProximityPrompt")
	p.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	p.ActionText, p.ObjectText, p.HoldDuration = action, object, hold
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Triggered:Connect(run)
	p.Parent = part
end

local function inBlock(at: Vector3): boolean
	if yard == nil then
		return true
	end
	local l = yard.CFrame:PointToObjectSpace(at)
	return math.abs(l.X) < 62 and l.Z > 70
end

local function lockedDown(): boolean
	local since = os.clock() - lockdownAt
	return since > LOCKDOWN_GRACE and since < LOCKDOWN_SECONDS
end

function PrisonService:Lockdown()
	if os.clock() - lockdownAt < LOCKDOWN_SECONDS then
		return
	end
	lockdownAt = os.clock()
	for _, player in Players:GetPlayers() do
		if ArrestService:IsJailed(player) then
			Notify.send(player, "Lockdown! Back to the cell block.", "bad")
		end
	end
	task.spawn(function()
		local lamps = CollectionService:GetTagged("JailAlarm")
		local lit = false
		while os.clock() - lockdownAt < LOCKDOWN_SECONDS do
			lit = not lit
			for _, lamp in lamps do
				if lamp:IsA("BasePart") then
					lamp.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
					lamp.Color = if lit then Color3.fromRGB(255, 50, 40) else Color3.fromRGB(110, 20, 20)
				end
			end
			task.wait(0.5)
		end
		for _, lamp in lamps do
			if lamp:IsA("BasePart") then
				lamp.Material, lamp.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(110, 20, 20)
			end
		end
	end)
end

-- Officers ------------------------------------------------------------------------------------------

local function wanted(officer: Officer, player: Player, root: BasePart): boolean
	if not ArrestService:IsJailed(player) then
		return false
	end
	local me = officer.root :: BasePart
	local offset = root.Position - me.Position
	local reach = if player:GetAttribute("Escaping") == "yard" or (lockedDown() and not inBlock(root.Position))
		then SIGHT_ESCAPE
		elseif player:GetAttribute("Cutters") == true then SIGHT_CUTTERS
		else 0
	if offset.Magnitude > reach or offset.Magnitude < 0.1 then
		return false
	end
	if officer.chasing ~= player and offset.Unit:Dot(me.CFrame.LookVector) < VIEW_DOT then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, player.Character :: Instance }
	return Workspace:Raycast(me.Position + Vector3.new(0, 1.5, 0), offset - Vector3.new(0, 1, 0), params) == nil
end

local function spawnOfficer(officer: Officer)
	officer.building = true
	local look = { skin = SKINS[math.random(#SKINS)], shirt = SHIRT, pants = PANTS }
	local ok, rig = pcall(NpcRig.build, look, "Correctional Officer")
	officer.building = false
	if not ok then
		warn(`[Prison] officer: {tostring(rig)}`)
		return
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil then
		rig:Destroy()
		return
	end
	humanoid.WalkSpeed = 8
	rig.Parent = folder
	rig:PivotTo(officer.route[officer.leg].CFrame + Vector3.new(0, 3, 0))
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
	NpcRig.pose(rig, "stand")
	officer.rig, officer.humanoid, officer.root = rig, humanoid, root
end

local function think(officer: Officer, now: number)
	local root, humanoid = officer.root, officer.humanoid
	if root == nil or humanoid == nil then
		return
	end
	local target: Player?, at: BasePart?, best = nil, nil, math.huge
	for _, player in Players:GetPlayers() do
		local r = rootOf(player)
		if r and wanted(officer, player, r) then
			local d = (r.Position - root.Position).Magnitude
			if d < best then
				target, at, best = player, r, d
			end
		end
	end
	if target and at then
		if officer.chasing ~= target then
			officer.chasing = target
			Notify.send(target, "An officer has seen you!", "heat")
		end
		officer.seenAt = now
		humanoid.WalkSpeed = 17
		humanoid:MoveTo(at.Position)
		if best <= CATCH_RANGE then
			officer.chasing = nil
			ArrestService:Caught(
				target,
				if target:GetAttribute("Cutters") == true then "Caught with cutters!" else "Caught by an officer!"
			)
		end
		return
	end
	if officer.chasing and now - officer.seenAt < 4 then
		return -- still running to where he last saw them
	end
	if officer.chasing then
		officer.chasing = nil
		officer.legAt = 0
	end
	humanoid.WalkSpeed = 8
	local goal = officer.route[officer.leg]
	local gap = (goal.Position - root.Position) * Vector3.new(1, 0, 1)
	-- On to the next point once there, or when something has held him up.
	if gap.Magnitude < 4 or now > officer.legAt + 40 then
		officer.leg = officer.leg % #officer.route + 1
		officer.legAt = now
		goal = officer.route[officer.leg]
	end
	humanoid:MoveTo(goal.Position) -- MoveTo gives up after 8 s, so it is renewed every tick
end

local function tick()
	local near = false
	local home = yard
	for _, player in Players:GetPlayers() do
		local r = rootOf(player)
		if r and home and (r.Position - home.Position).Magnitude < ACTIVE_RANGE then
			near = true
		end
	end
	local now = os.clock()
	for _, officer in officers do
		if officer.rig and officer.rig.Parent == nil then
			officer.rig, officer.humanoid, officer.root = nil, nil, nil
		end
		if near and officer.rig == nil and not officer.building then
			task.spawn(spawnOfficer, officer)
		elseif near then
			think(officer, now)
		elseif officer.rig then
			officer.rig:Destroy()
		end
	end
end

-- Debug and tests.
function PrisonService:GetOfficers(): number
	local n = 0
	for _, officer in officers do
		if officer.rig then
			n += 1
		end
	end
	return n
end

function PrisonService:Init()
	folder = Instance.new("Folder")
	folder.Name = "PrisonOfficers"
	folder.Parent = Workspace
end

local function setup()
	for _, bar in CollectionService:GetTagged("JailDoorBar") do
		if bar:IsA("BasePart") then
			TweenService:Create(bar, TweenInfo.new(1.5), { CFrame = bar.CFrame * CFrame.new(DOOR_SLIDE, 0, 0) }):Play()
		end
	end
	for _, station in CollectionService:GetTagged("JailJob") do
		local label = (station:GetAttribute("Label") :: string?) or station.Name
		prompt(station, (station:GetAttribute("Action") :: string?) or "Work", label, JOB_HOLD, function(player: Player)
			if not inmateAt(player, station :: BasePart) then
				return
			end
			if resting(player, station) then
				Notify.send(player, "Done here for now. Try another job.", "info")
				return
			end
			rest(player, station, JOB_REST)
			ArrestService:Reduce(player, JOB_SECONDS)
			Notify.send(player, `Good work: -{JOB_SECONDS} s`, "good")
		end)
	end
	for _, stash in CollectionService:GetTagged("JailStash") do
		prompt(stash, "Search", "Loose bundle", SEARCH_HOLD, function(player: Player)
			if not inmateAt(player, stash :: BasePart) or player:GetAttribute("Cutters") == true then
				return
			end
			if resting(player, stash) then
				Notify.send(player, "Nothing new in there.", "info")
				return
			end
			rest(player, stash, SEARCH_REST)
			if math.random() < FIND_CHANCE then
				player:SetAttribute("Cutters", true)
				Notify.send(player, "Wire cutters! East wall, service gate.", "good")
			else
				Notify.send(player, "Nothing but lint.", "info")
			end
		end)
	end
	for _, fence in CollectionService:GetTagged("JailFence") do
		prompt(fence, "Cut through", "Service gate", CUT_HOLD, function(player: Player)
			if not inmateAt(player, fence :: BasePart) then
				return
			end
			if player:GetAttribute("Cutters") ~= true then
				Notify.send(player, "You need wire cutters. Search the bundles.", "info")
				return
			end
			ArrestService:Escape(player, "JailFenceOut")
		end)
	end
	local routes: { [number]: { BasePart } } = {}
	for _, p in CollectionService:GetTagged("JailPatrol") do
		local n = p:GetAttribute("Route") :: number
		routes[n] = routes[n] or {}
		table.insert(routes[n], p :: BasePart)
	end
	for _, route in routes do
		table.sort(route, function(a, b)
			return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
		end)
		table.insert(officers, { route = route, leg = 1, legAt = os.clock(), building = false, seenAt = 0 } :: Officer)
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Jailed"):Connect(function()
		if player:GetAttribute("Jailed") == true then
			rested[player] = nil
			task.delay(4, function()
				if player.Parent and ArrestService:IsJailed(player) then
					Notify.send(player, `Do jobs to cut your time (-{JOB_SECONDS} s each)`, "info")
				end
			end)
		elseif player:GetAttribute("Escaped") == true then
			PrisonService:Lockdown()
		end
	end)
end

function PrisonService:Start()
	local map = Workspace:FindFirstChild("Map")
	local lockup = map and map:FindFirstChild("Lockup")
	yard = lockup and lockup:FindFirstChild("Yard") :: BasePart?
	if yard == nil then
		warn("[Prison] no Lockup yard in the map")
		return
	end
	setup()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		rested[player] = nil
	end)
	print(
		`[Prison] {#officers} officers, {#CollectionService:GetTagged("JailJob")} jobs, {#CollectionService:GetTagged(
			"JailStash"
		)} stashes`
	)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(tick)
			if not ok then
				warn(`[Prison] tick failed: {tostring(err)}`)
			end
		end
	end)
end

return PrisonService
