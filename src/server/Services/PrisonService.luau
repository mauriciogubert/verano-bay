--!strict
-- Life inside Verano Bay Prison (built by ServerStorage.Tools.BuildPrison; ArrestService keeps the sentence and sees who
-- gets past the walls; rules in Logic/Prison).
--   Jobs     hold at a JailJob station: JOB_SECONDS off the sentence, then that station rests for that inmate
--   Stashes  searching a JailStash turns up wire cutters or enough sheets for a rope
--   Ways out, each at a JailPanel:
--     fuse    smash the fuse box on the west wall: the service door next to it lifts for a while
--     crack   knock the weak piece out of the east wall
--     grate   cut the grate in the laundry (cutters): a storm drain runs under the wall
--     rope    throw the sheet rope over the west wall and climb it
--     card    lift a keycard off an officer from behind: it opens the offices and the main gate
--   Officers walk the JailPatrol routes. One who sees something forbidden up close, or a breakout, gives chase; being
--            caught costs ArrestService's penalty. At night two searchlights sweep the yard and do the same.
--   Lockdown after every escape: alarm lamps flash and officers also chase inmates who are out in the yard

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArrestService = require(script.Parent.ArrestService)
local Loadout = require(script.Parent.Parent.Util.Loadout)
local NpcRig = require(script.Parent.Parent.Util.NpcRig)
local Notify = require(script.Parent.Parent.Util.Notify)
local Prison = require(ReplicatedStorage.Shared.Logic.Prison)
local QteConfig = require(ReplicatedStorage.Shared.Config.Qte)
local QteService = require(script.Parent.QteService)

local JOB_SECONDS = 8
local JOB_HOLD = 4
local JOB_REST = 12
local SEARCH_HOLD = 1.5
local SEARCH_REST = 15
local FIND_CHANCE = 0.55
local REACH = 14
local LOCKDOWN_SECONDS = 25
local LOCKDOWN_GRACE = 8
local CARD_REST = 45

local VIEW_DOT = 0.3
local CATCH_RANGE = 5
local ACTIVE_RANGE = 260
local OPEN_SECONDS = { fuse = 20, crack = 60, grate = 45, cardIn = 5, cardOut = 5, gate = 12 } :: { [string]: number }
local MOVE_SECONDS = { fuse = 1, grate = 0.8, cardIn = 0.5, cardOut = 0.5, gate = 2.2 } :: { [string]: number }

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
	cardAt: number, -- os.clock() from which there is a keycard on the belt again
}
type Mover = { parts: { [BasePart]: CFrame }, move: Vector3? }

local PrisonService = {}

local officers: { Officer } = {}
local folder: Folder
local lockdownAt = -math.huge
local rested: { [Player]: { [Instance]: number } } = {}
local yard: BasePart? = nil
local movers: { [string]: { Mover } } = {}
local openUntil: { [string]: number } = {}
local climbing: { [Player]: boolean } = {}
local ropeUntil = 0

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Triggered is a client's claim: check they really are at the part.
local function at(player: Player, part: BasePart): boolean
	local root = rootOf(player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= REACH and player:GetAttribute("Downed") ~= true
end

local function inmateAt(player: Player, part: BasePart): boolean
	return ArrestService:IsJailed(player) and at(player, part)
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

local function prompt(
	part: Instance,
	action: string,
	object: string,
	hold: number,
	run: (Player) -> ()
): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	p.ActionText, p.ObjectText, p.HoldDuration = action, object, hold
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Triggered:Connect(run)
	p.Parent = part
	return p
end

local function indoors(pos: Vector3): boolean
	return yard == nil or Prison.indoors(yard.CFrame:PointToObjectSpace(pos))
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
			Notify.send(player, "Lockdown! Get inside.", "bad")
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

-- Doors, grate and wall -----------------------------------------------------------------------------------------------

local function isOpen(kind: string): boolean
	return (openUntil[kind] or 0) > os.clock()
end

local function slide(kind: string, open: boolean)
	for _, mover in movers[kind] or {} do
		for part, home in mover.parts do
			if mover.move == nil then
				-- a piece of wall that falls out: the rubble is loose for a while
				part.CanCollide, part.Transparency, part.CanQuery = not open, if open then 1 else 0, not open
			else
				local offset = if open then mover.move else Vector3.zero
				-- Move is meant in the yard's own directions.
				local by = (yard :: BasePart).CFrame:VectorToWorldSpace(offset)
				TweenService
					:Create(part, TweenInfo.new(MOVE_SECONDS[kind] or 1, Enum.EasingStyle.Quad), { CFrame = home + by })
					:Play()
			end
		end
	end
end

local function rubble(around: BasePart)
	local rng = Random.new()
	local out = if yard then yard.CFrame:PointToObjectSpace(around.Position) else Vector3.zero
	for i = 1, 16 do
		local p = Instance.new("Part")
		local size = rng:NextNumber(0.8, 2.6)
		p.Size = Vector3.new(size, size * 0.7, size * 0.8)
		p.Color = if i % 3 == 0 then Color3.fromRGB(168, 100, 74) else Color3.fromRGB(189, 182, 165)
		p.Material = Enum.Material.Concrete
		p.CFrame = around.CFrame
			* CFrame.new(rng:NextNumber(-4, 4), rng:NextNumber(-3, 5), rng:NextNumber(-4, 4))
			* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		p.Parent = folder
		p.AssemblyLinearVelocity = (
			(yard :: BasePart).CFrame:VectorToWorldSpace(Vector3.new(if out.X > 0 then 1 else -1, 0, 0))
		)
				* rng:NextNumber(14, 40)
			+ Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(4, 22), rng:NextNumber(-8, 8))
		p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
		Debris:AddItem(p, rng:NextNumber(6, 11))
	end
end

local function open(kind: string)
	local seconds = OPEN_SECONDS[kind] or 10
	local was = isOpen(kind)
	openUntil[kind] = os.clock() + seconds
	if was then
		return
	end
	slide(kind, true)
	task.spawn(function()
		while isOpen(kind) do
			task.wait(0.25)
		end
		slide(kind, false)
	end)
end
function PrisonService:Open(kind: string)
	open(kind)
end

local function play(player: Player, part: BasePart, kind: string, title: string, done: (boolean) -> ())
	QteService:Begin(player, QteConfig.kinds[kind], {
		part = part,
		title = title,
		subtitle = "Verano Bay Prison",
		step = kind,
		difficulty = 1,
		jail = true,
		walk = kind == "pocket", -- he keeps walking his round
	}, function(result)
		if result.reason ~= "cancelled" and result.reason ~= "refused" then
			done(result.ok)
		end
	end)
end

-- Loud work: whoever is on patrol hears it.
local function loud(player: Player)
	ArrestService:MarkBreaking(player)
end

local function dropRope()
	if yard == nil then
		return
	end
	local fresh = ropeUntil < os.clock()
	ropeUntil = os.clock() + 25
	if not fresh then
		return
	end
	local model = Instance.new("Model")
	model.Name = "SheetRope"
	local path = CollectionService:GetTagged("JailRope")
	table.sort(path, function(a, b)
		return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
	end)
	for k = 1, #path - 1 do
		local a = (path[k] :: BasePart).Position - Vector3.new(0, 2.4, 0)
		local b = (path[k + 1] :: BasePart).Position - Vector3.new(0, 2.4, 0)
		local n = math.max(1, math.round((b - a).Magnitude / 2.4))
		for i = 0, n - 1 do
			local from, to = a:Lerp(b, i / n), a:Lerp(b, (i + 1) / n)
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide = true, false
			p.Size = Vector3.new(0.55, 0.55, (to - from).Magnitude + 0.2)
			p.CFrame = CFrame.lookAt(
				(from + to) / 2,
				to,
				if math.abs((to - from).Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
			) * CFrame.Angles(0, 0, i * 0.7)
			p.Color = if i % 2 == 0 then Color3.fromRGB(241, 238, 230) else Color3.fromRGB(224, 122, 52)
			p.Material = Enum.Material.Fabric
			p.Parent = model
			local knot = p:Clone()
			knot.Size = Vector3.new(0.85, 0.85, 0.5)
			knot.CFrame = CFrame.new(to) * p.CFrame.Rotation
			knot.Parent = model
		end
	end
	model.Parent = folder
	task.spawn(function()
		while ropeUntil > os.clock() do
			task.wait(0.5)
		end
		model:Destroy()
	end)
end

-- Up one side of the wall and down the other, by hand.
local function climb(player: Player)
	local root = rootOf(player)
	if root == nil or climbing[player] then
		return
	end
	climbing[player] = true
	local path = CollectionService:GetTagged("JailRope")
	table.sort(path, function(a, b)
		return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
	end)
	root.Anchored = true
	local character = player.Character :: Model
	local last = (path[1] :: BasePart).CFrame
	for i, step in path do
		local goal = (step :: BasePart).CFrame
		local from = if i == 1 then root.CFrame else last
		local seconds = math.max(0.15, (goal.Position - from.Position).Magnitude / (if i == 4 then 20 else 13))
		local t = 0
		while t < seconds do
			t += RunService.Heartbeat:Wait()
			if root.Parent == nil or root.Anchored == false or rootOf(player) ~= root then
				climbing[player] = nil
				if root.Parent then
					root.Anchored = false
				end
				return
			end
			character:PivotTo(from:Lerp(goal, math.min(1, t / seconds)) * CFrame.new(math.sin(t * 9) * 0.12, 0, 0))
		end
		last = goal
	end
	root.Anchored = false
	climbing[player] = nil
end

local PANELS: { [string]: { action: string, object: string, hold: number, run: (Player, BasePart) -> () } } = {
	fuse = {
		action = "Smash",
		object = "Fuse box",
		hold = 0.4,
		run = function(player, part)
			if isOpen("fuse") then
				Notify.send(player, "The service door is already up. Run!", "info")
				return
			end
			loud(player)
			play(player, part, "fuse", "Fuse box", function(ok)
				if ok then
					open("fuse")
					loud(player)
					Notify.send(player, "Power's out. The service door is up, go!", "good")
				end
			end)
		end,
	},
	crack = {
		action = "Break through",
		object = "Cracked wall",
		hold = 0.4,
		run = function(player, part)
			if isOpen("crack") then
				return
			end
			loud(player)
			play(player, part, "crack", "Cracked wall", function(ok)
				if ok and not isOpen("crack") then
					rubble(part)
					open("crack")
					loud(player)
					Notify.send(player, "You're through the wall!", "good")
				end
			end)
		end,
	},
	grate = {
		action = "Cut open",
		object = "Storm drain",
		hold = 0.4,
		run = function(player, part)
			if isOpen("grate") then
				return
			end
			if player:GetAttribute("Cutters") ~= true then
				Notify.send(player, "It's bolted down. Somebody hid wire cutters in the bundles.", "info")
				return
			end
			play(player, part, "grate", "Storm drain", function(ok)
				if ok then
					open("grate")
					Notify.send(player, "Down the drain. It comes up past the wall.", "good")
				else
					loud(player)
				end
			end)
		end,
	},
	rope = {
		action = "Climb",
		object = "Prison wall",
		hold = 0.8,
		run = function(player, _part)
			if ropeUntil > os.clock() then
				climb(player)
				return
			end
			if player:GetAttribute("SheetRope") ~= true then
				Notify.send(player, "Too high. You need a rope: search for sheets.", "info")
				return
			end
			player:SetAttribute("SheetRope", nil)
			loud(player)
			dropRope()
			climb(player)
		end,
	},
}

local function card(kind: string, name: string)
	PANELS[kind] = {
		action = "Swipe card",
		object = name,
		hold = 0.3,
		run = function(player, _part)
			if player:GetAttribute("Police") == true or player:GetAttribute("Keycard") == true then
				open(kind)
				if kind == "gate" then
					loud(player)
				end
			else
				Notify.send(player, "You need an officer's keycard. Take one from behind.", "info")
			end
		end,
	}
end
card("cardIn", "Staff door")
card("cardOut", "Staff exit")
card("gate", "Main gate")

-- Officers ------------------------------------------------------------------------------------------------------------

local function wanted(officer: Officer, player: Player, root: BasePart): boolean
	if not ArrestService:IsJailed(player) then
		return false
	end
	local me = officer.root :: BasePart
	local offset = root.Position - me.Position
	local reach = Prison.reach(
		ArrestService:Breaking(player),
		ArrestService:Carries(player),
		lockedDown(),
		indoors(root.Position)
	)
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

local function pickpocket(officer: Officer, player: Player)
	local root, mine = officer.root, rootOf(player)
	if root == nil or mine == nil or not at(player, root) or player:GetAttribute("Keycard") == true then
		return
	end
	local function caught()
		officer.seenAt = os.clock()
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(mine.Position.X, root.Position.Y, mine.Position.Z))
		loud(player)
		Notify.send(player, "He felt your hand!", "bad")
	end
	if officer.cardAt > os.clock() then
		Notify.send(player, "Nothing on his belt.", "info")
	elseif not Prison.behind(root.CFrame.LookVector, mine.Position - root.Position) then
		caught()
	else
		play(player, root, "pocket", "Keycard", function(ok)
			if ok and officer.root == root then
				officer.cardAt = os.clock() + CARD_REST
				player:SetAttribute("Keycard", true)
				Notify.send(player, "Got his keycard: staff doors and the main gate.", "good")
			elseif officer.root == root then
				caught()
			end
		end)
	end
end

local function spawnOfficer(officer: Officer)
	officer.building = true
	local look =
		{ skin = SKINS[math.random(#SKINS)], shirt = Color3.fromRGB(86, 96, 74), pants = Color3.fromRGB(44, 48, 42) }
	local ok, rig = pcall(NpcRig.build, look, "Correctional Officer", "guard")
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
	Loadout.kit(rig, "officer")
	humanoid.WalkSpeed = 8
	rig.Parent = folder
	rig:PivotTo(officer.route[officer.leg].CFrame + Vector3.new(0, 3, 0))
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
	NpcRig.pose(rig, "stand")
	officer.rig, officer.humanoid, officer.root = rig, humanoid, root
	local p = prompt(root, "Take keycard", "Officer", 0.5, function(player: Player)
		pickpocket(officer, player)
	end)
	p.MaxActivationDistance = 6
end

local function think(officer: Officer, now: number)
	local root, humanoid = officer.root, officer.humanoid
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		return -- a body lies there until NpcRig clears it, then somebody new comes
	end
	local target: Player?, spot: BasePart?, best = nil, nil, math.huge
	for _, player in Players:GetPlayers() do
		local r = rootOf(player)
		if r and wanted(officer, player, r) then
			local d = (r.Position - root.Position).Magnitude
			if d < best then
				target, spot, best = player, r, d
			end
		end
	end
	if target and spot then
		if officer.chasing ~= target then
			officer.chasing = target
			Notify.send(target, "An officer has seen you!", "heat")
		end
		officer.seenAt = now
		humanoid.WalkSpeed = 15 -- slower than a sprint: a head start is enough
		humanoid:MoveTo(spot.Position)
		if best <= CATCH_RANGE then
			officer.chasing = nil
			ArrestService:Caught(
				target,
				if ArrestService:Carries(target) then "Caught red-handed!" else "Caught by an officer!"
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

-- At night: anybody the searchlights find who has a reason to hide.
local function searchlights()
	local home = yard
	local t = Workspace:GetServerTimeNow()
	if home == nil or not Prison.night(Prison.clock(t)) then
		return
	end
	for _, lamp in CollectionService:GetTagged("PrisonLight") do
		local spot = Prison.spot(lamp:GetAttribute("Index") :: number, t)
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root == nil or climbing[player] or not ArrestService:IsJailed(player) then
				continue
			end
			local l = home.CFrame:PointToObjectSpace(root.Position)
			if
				l.Y < 14
				and ((l - spot) * Vector3.new(1, 0, 1)).Magnitude < Prison.SPOT_RADIUS
				and not Prison.indoors(l)
				and (ArrestService:Breaking(player) or ArrestService:Carries(player) or lockedDown())
			then
				ArrestService:Caught(player, "Caught in the searchlight!")
			end
		end
	end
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
	if near then
		searchlights()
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
	for _, thing in CollectionService:GetTagged("JailMover") do
		if not thing:IsDescendantOf(Workspace) then
			continue
		end
		local parts: { [BasePart]: CFrame } = {}
		for _, d in thing:GetDescendants() do
			if d:IsA("BasePart") then
				parts[d] = d.CFrame
			end
		end
		local kind = thing:GetAttribute("Kind") :: string
		movers[kind] = movers[kind] or {}
		table.insert(movers[kind], { parts = parts, move = thing:GetAttribute("Move") :: Vector3? })
	end
	for _, panel in CollectionService:GetTagged("JailPanel") do
		local what = PANELS[panel:GetAttribute("Kind") :: string]
		if what then
			prompt(panel, what.action, what.object, what.hold, function(player: Player)
				if at(player, panel :: BasePart) then
					what.run(player, panel :: BasePart)
				end
			end)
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
		local label = (stash:GetAttribute("Label") :: string?) or "Loose bundle"
		prompt(stash, "Search", label, SEARCH_HOLD, function(player: Player)
			if not inmateAt(player, stash :: BasePart) then
				return
			end
			if resting(player, stash) then
				Notify.send(player, "Nothing new in there.", "info")
				return
			end
			rest(player, stash, SEARCH_REST)
			local cutters, rope = player:GetAttribute("Cutters") == true, player:GetAttribute("SheetRope") == true
			if (cutters and rope) or math.random() > FIND_CHANCE then
				Notify.send(player, "Nothing but lint.", "info")
			elseif rope or (not cutters and math.random() < 0.5) then
				player:SetAttribute("Cutters", true)
				Notify.send(player, "Wire cutters! There's a drain in the laundry.", "good")
			else
				player:SetAttribute("SheetRope", true)
				Notify.send(player, "Enough sheets for a rope. Look for hooks on the west wall.", "good")
			end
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
		table.insert(
			officers,
			{ route = route, leg = 1, legAt = os.clock(), building = false, seenAt = 0, cardAt = 0 } :: Officer
		)
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Jailed"):Connect(function()
		if player:GetAttribute("Jailed") == true then
			rested[player] = nil
			task.delay(4, function()
				if player.Parent and ArrestService:IsJailed(player) then
					Notify.send(player, `Work cuts your time by {JOB_SECONDS} s a job. Or find a way out.`, "info")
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
		climbing[player] = nil
	end)
	print(`[Prison] {#officers} officers, {#CollectionService:GetTagged("JailPanel")} ways out`)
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
