--!strict
-- RouteController: the way to the marked place, as a glowing blue ribbon on the road (and, through RouteStore, on the
-- minimap and the maps app). The place is the player attribute Waypoint (a marker put on the map) or the position of
-- the job named by MarkedJob. A job with a `ride` (the freight train) leads to the nearest ramp bike first, and to the
-- job itself once the player has been on one. The route follows the lanes, shortens as you go and is found again when
-- you leave it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Robberies = require(ReplicatedStorage.Shared.Config.Robberies)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local RouteStore = require(ReplicatedStorage.Shared.Util.RouteStore)

local BLUE = Color3.fromRGB(64, 150, 255)
local AHEAD = 750 -- studs of ribbon drawn in front of you
local LEGS = 46 -- pieces it may use
local WIDTH = 6
local LIFT = 0.45 -- over the road
local OFF = 55 -- studs further from the line than when it was made: find a new one
local AGAIN = 1.5 -- seconds between searches

local RouteController = {}

local player = Players.LocalPlayer
local graph: RoadGraph.Graph? = nil
local route: Route.Route? = nil
local target: Vector3? = nil
local leg = 1
local startedOff = 0
local searched = 0
local ribbon: Part
local joints: { Attachment } = {}
local pieces: { Beam } = {}
local sign: BillboardGui
local signText: TextLabel
local signPart: Part
local ridden = false -- on a bike since the job was marked
local bike: { at: Vector3, label: string }? = nil -- the one to fetch, kept so that the route does not swing about

local function build()
	ribbon = Instance.new("Part")
	ribbon.Name = "RouteLine"
	ribbon.Anchored, ribbon.CanCollide, ribbon.CanQuery, ribbon.CanTouch = true, false, false, false
	ribbon.Transparency = 1
	ribbon.Size = Vector3.one
	ribbon.CFrame = CFrame.identity
	for i = 1, LEGS + 1 do
		local a = Instance.new("Attachment")
		a.Parent = ribbon
		joints[i] = a
	end
	for i = 1, LEGS do
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = joints[i], joints[i + 1]
		b.Width0, b.Width1 = WIDTH, WIDTH
		b.Color = ColorSequence.new(BLUE)
		b.Texture = Art.route
		b.TextureMode = Enum.TextureMode.Static
		b.TextureLength = 10
		b.TextureSpeed = 0.9
		b.LightEmission = 0.5
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(0.12)
		b.FaceCamera = false
		b.Segments = 8
		b.Enabled = false
		b.Parent = ribbon
		pieces[i] = b
	end
	ribbon.Parent = Workspace

	signPart = Instance.new("Part")
	signPart.Name = "RouteEnd"
	signPart.Anchored, signPart.CanCollide, signPart.CanQuery, signPart.CanTouch = true, false, false, false
	signPart.Transparency = 1
	signPart.Size = Vector3.one
	sign = Instance.new("BillboardGui")
	sign.Name = "RouteSign"
	sign.Size = UDim2.fromOffset(120, 74)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 14, 0)
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.MaxDistance = 100000
	sign.Enabled = false
	sign.ResetOnSpawn = false
	local pin = Instance.new("ImageLabel")
	pin.BackgroundTransparency = 1
	pin.Image = Art.pin
	pin.ImageColor3 = BLUE
	pin.AnchorPoint = Vector2.new(0.5, 0)
	pin.Position = UDim2.fromScale(0.5, 0)
	pin.Size = UDim2.fromOffset(44, 44)
	pin.Parent = sign
	signText = HudText.new("Distance", sign, 17, HudText.BOLD, 13)
	signText.Position = UDim2.fromOffset(0, 45)
	signText.Size = UDim2.new(1, 0, 0, 22)
	sign.Adornee = signPart
	signPart.Parent = Workspace
	sign.Parent = player:WaitForChild("PlayerGui")
end

local function onBike(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model")
	local id = model and model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	return spec ~= nil and spec.bike == true
end

local function nearestBlip(blips: { Instance }, kind: string): { at: Vector3, label: string }?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return nil
	end
	local best: { at: Vector3, label: string }?, away = nil, math.huge
	for _, blip in blips do
		local at = blip:GetAttribute("Position")
		if blip:GetAttribute("Kind") == kind and typeof(at) == "Vector3" and (at - root.Position).Magnitude < away then
			best, away = { at = at, label = tostring(blip:GetAttribute("Label")) }, (at - root.Position).Magnitude
		end
	end
	return best
end

local function goal(): (Vector3?, string)
	RouteStore.bike, RouteStore.chasing = nil, false
	local marked = player:GetAttribute("MarkedJob")
	if type(marked) == "string" then
		local folder = ReplicatedStorage:FindFirstChild("MapBlips")
		local blips = if folder then folder:GetChildren() else {}
		for _, blip in blips do
			if blip:GetAttribute("RobberyId") == marked then
				local def = Robberies.defs[blip:GetAttribute("RobberyKind") :: string]
				local ride = def and def.ride
				if ride then
					local riding = onBike()
					ridden = ridden or riding
					RouteStore.chasing = riding
					if Heist.bikeFirst(ride, ridden, player:GetAttribute("HeistSite") == marked) then
						bike = bike or nearestBlip(blips, ride)
						if bike then
							RouteStore.bike = bike.at
							return bike.at, bike.label
						end
					end
				end
				local at = blip:GetAttribute("Position")
				return if typeof(at) == "Vector3" then at else nil, tostring(blip:GetAttribute("Label"))
			end
		end
	end
	local at = player:GetAttribute("Waypoint")
	return if typeof(at) == "Vector3" then at else nil, (player:GetAttribute("WaypointLabel") :: string?) or "Marker"
end

local function hide()
	for _, b in pieces do
		b.Enabled = false
	end
end

local function draw(at: Vector3)
	local r = route :: Route.Route
	local points = r.points
	local list = { at }
	local length = 0
	for i = leg + 1, #points do
		if (points[i] - list[#list]).Magnitude > 3 or i == #points then
			length += (points[i] - list[#list]).Magnitude
			table.insert(list, points[i])
		end
		if length > AHEAD or #list > LEGS then
			break
		end
	end
	for i, p in list do
		local before, after = list[math.max(1, i - 1)], list[math.min(#list, i + 1)]
		if i == 1 then
			before = points[leg]
		end
		local way = after - before
		way = if way.Magnitude > 0.1 then way.Unit else Vector3.xAxis
		local side = way:Cross(Vector3.yAxis)
		side = if side.Magnitude > 0.01 then side.Unit else Vector3.zAxis
		-- a beam runs out along the attachment's X and is as wide as its Y
		joints[i].CFrame = CFrame.fromMatrix(p + Vector3.new(0, LIFT, 0), way, side)
	end
	for i, b in pieces do
		local on = i < #list
		b.Enabled = on
		if on then
			local long = (list[i + 1] - list[i]).Magnitude
			b.CurveSize0, b.CurveSize1 = long * 0.33, long * 0.33
			local far = i >= #list - 1 and length > AHEAD
			b.Transparency = if far then NumberSequence.new(0.12, 1) else NumberSequence.new(0.12)
		end
	end
end

local function publish(at: Vector3, left: number)
	local r = route :: Route.Route
	local rest = { at }
	for i = leg + 1, #r.points do
		table.insert(rest, r.points[i])
	end
	RouteStore.line = Route.simplify(rest, 3)
	RouteStore.left = left
	RouteStore.changed:Fire()
end

local function search(pos: Vector3, heading: Vector3?)
	searched = os.clock()
	local g = graph
	if g == nil or target == nil then
		return
	end
	route = Route.find(g, pos, target, heading)
	leg = 1
	if route then
		local _, at, off, left = Route.locate(route, pos)
		startedOff = off
		publish(at, left)
	end
end

local function clear()
	route, target = nil, nil
	RouteStore.line, RouteStore.target, RouteStore.left = {}, nil, 0
	RouteStore.changed:Fire()
	hide()
	sign.Enabled = false
end

local lastLeg, lastPublish = 0, 0

local function step()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local want, label = goal()
	if want == nil or root == nil or graph == nil then
		if target then
			clear()
		end
		return
	end
	local pos = root.Position
	local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
	local seated = humanoid and humanoid.SeatPart ~= nil
	local look = root.CFrame.LookVector
	local heading = if seated then Vector3.new(look.X, 0, look.Z) else nil
	RouteStore.label = label
	local now = os.clock()
	if target == nil or (target - want).Magnitude > 90 then -- a new place, or a job that moves
		if target == nil or now - searched > AGAIN then
			target = want
			RouteStore.target = want
			search(pos, heading)
			lastLeg = 0
		end
	end
	signPart.Position = want
	sign.Enabled = true
	signText.Text = Route.distance((want - pos).Magnitude)
	local r = route
	if r == nil then
		hide()
		return
	end
	local n, at, off, left = Route.locate(r, pos, leg)
	leg = n
	if off > startedOff + OFF then
		if now - searched > AGAIN then
			search(pos, heading)
			lastLeg = 0
		end
		return
	end
	startedOff = math.min(startedOff, off)
	if leg ~= lastLeg or now - lastPublish > 0.2 then
		lastLeg, lastPublish = leg, now
		publish(at, left)
		draw(at)
	else
		joints[1].Position = at + Vector3.new(0, LIFT, 0)
	end
end

-- A job marked afresh, or a new life: the bike comes first again. Looked up at once, as the minimap reads it too.
local function restart()
	ridden, bike = false, nil
	goal()
end

function RouteController:Start()
	build()
	player:GetAttributeChangedSignal("MarkedJob"):Connect(restart)
	player.CharacterAdded:Connect(restart)
	task.spawn(function()
		-- The road nodes stay loaded; wait for the last of them.
		local count = -1
		local CollectionService = game:GetService("CollectionService")
		while true do
			local n = #CollectionService:GetTagged("RoadNode")
			if n > 0 and n == count then
				break
			end
			count = n
			task.wait(1.5)
		end
		graph = RoadGraph.fromTag("RoadNode")
	end)
	RunService.RenderStepped:Connect(step)
end

return RouteController
