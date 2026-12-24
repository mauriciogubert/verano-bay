--!strict
-- Maps: the whole island. Drag to look around, wheel or pinch to zoom, tap to put a marker down: a route to it appears
-- here, on the minimap and on the road. "Open robberies" pulls up the list of jobs; tapping one sets the route to it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local RouteLine = require(ReplicatedStorage.Shared.Util.RouteLine)
local RouteStore = require(ReplicatedStorage.Shared.Util.RouteStore)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)

local SEA = Color3.fromRGB(26, 84, 164)
local MIN, MAX = 0.028, 0.62 -- pixels per stud
local START = 0.13
local SHUT = Color3.fromRGB(138, 146, 160)
local COLOR: { [string]: Color3 } = {
	safehouse = Color3.fromRGB(120, 230, 140),
	garage = Color3.fromRGB(196, 160, 255),
	mods = Color3.fromRGB(255, 176, 64),
	buyer = Color3.fromRGB(255, 214, 92),
	bike = Color3.fromRGB(150, 235, 200),
	dealer = Color3.fromRGB(150, 215, 255),
	police = Color3.fromRGB(104, 166, 255),
	army = Color3.fromRGB(150, 176, 104),
	atm = Color3.fromRGB(130, 220, 130),
	gunshop = Kit.WHITE,
	armory = Kit.WHITE,
	hospital = Kit.WHITE,
	clothes = Color3.fromRGB(255, 150, 190),
	barber = Color3.fromRGB(255, 150, 190),
}
-- What "Places nearby" offers, one of each: the nearest.
local PLACES = {
	{ "gunshop", "Gun store" },
	{ "armory", "Armory" },
	{ "hospital", "Hospital" },
	{ "safehouse", "Safehouse" },
	{ "mods", "Car mods and repairs" },
	{ "buyer", "Car buyer" },
	{ "garage", "Night Heron Garage" },
	{ "dealer", "Car dealer" },
	{ "clothes", "Clothing store" },
	{ "barber", "Barbershop" },
	{ "atm", "Cash machine" },
	{ "police", "Police station" },
}

local player = Players.LocalPlayer
local lastScale = START

local function mark(at: Vector3?, label: string?, job: string?)
	player:SetAttribute("MarkedJob", job)
	player:SetAttribute("WaypointLabel", label)
	player:SetAttribute("Waypoint", if job then nil else at)
end

local function open(page: Frame, phone: any): () -> ()
	page.ClipsDescendants = true
	page.BackgroundColor3 = SEA
	page.BackgroundTransparency = 0
	local scale = lastScale
	local centre = Jobs.here() -- the world point in the middle
	local follow = true
	local connections: { RBXScriptConnection } = {}

	local mapLayer = Kit.frame(page, UDim2.new(), UDim2.fromScale(1, 1))
	local lineLayer = Kit.frame(page, UDim2.new(), UDim2.fromScale(1, 1))
	lineLayer.ZIndex = 2
	local iconLayer = Kit.frame(page, UDim2.new(), UDim2.fromScale(1, 1))
	iconLayer.ZIndex = 4
	local line = RouteLine.new(lineLayer, 1)

	local tiles = {}
	for key, id in Art.mapTiles do
		local at = string.split(key, "_")
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Image = id
		label.Parent = mapLayer
		table.insert(tiles, { label = label, x = tonumber(at[1]) :: number, z = tonumber(at[2]) :: number })
	end

	type Blip = { icon: ImageLabel, cfg: Instance, kind: string, job: string? }
	local blips: { Blip } = {}
	local folder = ReplicatedStorage:FindFirstChild("MapBlips")
	for _, cfg in if folder then folder:GetChildren() else {} do
		local kind = cfg:GetAttribute("Kind")
		if type(kind) == "string" and Art.blips[kind] and typeof(cfg:GetAttribute("Position")) == "Vector3" then
			local icon = Kit.icon(iconLayer, Art.blips[kind], UDim2.new(), 22, COLOR[kind] or Kit.ORANGE)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			table.insert(blips, { icon = icon, cfg = cfg, kind = kind, job = cfg:GetAttribute("RobberyId") :: string? })
		end
	end
	local pin = Kit.icon(iconLayer, nil, UDim2.new(), 40, Kit.BLUE)
	pin.Image = Art.pin
	pin.AnchorPoint = Vector2.new(0.5, 0.94)
	pin.ZIndex = 6
	local me = Kit.icon(iconLayer, nil, UDim2.new(), 26)
	me.Image = Art.me
	me.AnchorPoint = Vector2.new(0.5, 0.5)
	me.ZIndex = 5

	local function size(): Vector2 -- in the phone's own pixels
		return page.AbsoluteSize / phone.scale()
	end
	local function toMap(p: Vector3): (number, number)
		local s = size()
		return s.X / 2 + (p.X - centre.X) * scale, s.Y / 2 + (p.Z - centre.Z) * scale
	end
	local function toWorld(at: Vector2): Vector3 -- from screen pixels
		local p = (at - page.AbsolutePosition) / phone.scale() - size() / 2
		return Vector3.new(centre.X + p.X / scale, 0, centre.Z + p.Y / scale)
	end
	local function look(p: Vector3)
		centre = Vector3.new(
			math.clamp(p.X, Art.MAP.x, Art.MAP.x + 6 * Art.MAP.tile),
			0,
			math.clamp(p.Z, Art.MAP.z, Art.MAP.z + 5 * Art.MAP.tile)
		)
	end
	local function zoom(factor: number, about: Vector2?)
		local keep = if about then toWorld(about) else centre
		local before = scale
		scale = math.clamp(scale * factor, MIN, MAX)
		lastScale = scale
		if about and not follow then
			look(keep + (centre - keep) * (before / scale))
		end
	end

	-- Cards over the map ----------------------------------------------------------------------------------------------
	local card = Kit.frame(page, UDim2.fromOffset(12, 12), UDim2.new(1, -24, 0, 58), Kit.BACK, 16)
	card.ZIndex = 10
	local cardTitle = Kit.text(
		card,
		"",
		16,
		{ font = Kit.BOLD, at = UDim2.fromOffset(16, 9), size = UDim2.new(1, -110, 0, 20), z = 11 }
	)
	local cardSub = Kit.text(
		card,
		"",
		13,
		{ color = Kit.SOFT, at = UDim2.fromOffset(16, 30), size = UDim2.new(1, -110, 0, 18), z = 11 }
	)
	local stop = Kit.button(card, "End", Kit.RED, function()
		mark(nil)
	end, UDim2.fromOffset(62, 34), UDim2.new(1, -74, 0.5, -17))
	stop.ZIndex = 11

	local tools = Kit.frame(page, UDim2.new(1, -54, 1, -262), UDim2.fromOffset(42, 134))
	tools.ZIndex = 10
	local function tool(text: string, y: number, tap: () -> ())
		local b = Kit.button(tools, text, Kit.BACK, tap, UDim2.fromOffset(42, 40), UDim2.fromOffset(0, y))
		b.TextSize = 22
		b.ZIndex = 11
		return b
	end
	tool("+", 0, function()
		zoom(1.5)
	end)
	tool("-", 45, function()
		zoom(1 / 1.5)
	end)
	local locate = tool("", 90, function()
		follow = true
		scale = math.max(scale, START)
	end)
	local arrow = Kit.icon(locate, nil, UDim2.new(0.5, -13, 0.5, -13), 26)
	arrow.Image = Art.me
	arrow.ZIndex = 12

	-- The sheet with the jobs
	local LOW, HIGH = 58, 400
	local raised = false
	local sheet = Kit.frame(page, UDim2.new(0, 0, 1, -LOW), UDim2.new(1, 0, 0, HIGH), Kit.BACK, 22)
	sheet.ZIndex = 20
	local grip = Kit.frame(sheet, UDim2.new(0.5, -20, 0, 7), UDim2.fromOffset(40, 4), Kit.LINE, 2)
	grip.ZIndex = 21
	local head = Kit.text(
		sheet,
		"Open robberies",
		18,
		{ font = Kit.HEAVY, at = UDim2.fromOffset(18, 20), size = UDim2.new(1, -90, 0, 24), z = 21 }
	)
	head.Name = "Head"
	local count = Kit.text(sheet, "", 16, {
		font = Kit.BOLD,
		color = Kit.ORANGE,
		at = UDim2.new(1, -78, 0, 20),
		size = UDim2.fromOffset(60, 24),
		align = Enum.TextXAlignment.Right,
		z = 21,
	})
	local list = Kit.list(sheet, 56, 12)
	list.ZIndex = 21
	list.Visible = false
	local raise = Instance.new("TextButton")
	raise.Name = "Raise"
	raise.BackgroundTransparency = 1
	raise.Text = ""
	raise.Size = UDim2.new(1, 0, 0, 54)
	raise.ZIndex = 22
	raise.Parent = sheet
	Kit.tapped(raise)
	local function setRaised(on: boolean)
		raised = on
		list.Visible = on
		TweenService:Create(
			sheet,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad),
			{ Position = UDim2.new(0, 0, 1, if on then -HIGH else -LOW) }
		):Play()
	end
	raise.Activated:Connect(function()
		setRaised(not raised)
	end)

	local rows: { [string]: Kit.Row } = {}
	local shape = ""
	local function fill()
		local jobs = Jobs.all()
		local opened, key = 0, {}
		for _, job in jobs do
			opened += if job.open then 1 else 0
			table.insert(key, `{job.id}{job.open}`)
		end
		table.sort(key)
		count.Text = `{opened} open`
		local now = table.concat(key, " ")
		if now ~= shape then -- a job opened or closed: lay the list out again
			shape = now
			rows = {}
			Kit.clear(list)
			local function add(job: Jobs.Job)
				rows[job.id] = Kit.row(list, {
					icon = Art.blips[job.kind],
					iconColor = if job.open then Kit.ORANGE else SHUT,
					title = job.name,
					sub = "",
					subColor = if job.open then Kit.GREEN else Kit.SOFT,
					buttons = {
						{
							text = "Go",
							color = if job.open then Kit.BLUE else Kit.LINE,
							tap = function()
								mark(nil, nil, job.id)
								setRaised(false)
								follow = false
								look(job.at)
							end,
						},
					},
					tap = function()
						follow = false
						look(job.at)
						setRaised(false)
					end,
				})
			end
			if opened == 0 then
				Kit.note(list, "Nothing is open right now.")
			end
			for _, job in jobs do
				if job.open then
					add(job)
				end
			end
			Kit.heading(list, "Closed for now")
			for _, job in jobs do
				if not job.open then
					add(job)
				end
			end
			Kit.heading(list, "Places nearby")
			local here = Jobs.here()
			for _, place in PLACES do
				local best: Instance?, away = nil, math.huge
				for _, b in blips do
					local at = b.cfg:GetAttribute("Position")
					if b.kind == place[1] and typeof(at) == "Vector3" and (at - here).Magnitude < away then
						best, away = b.cfg, (at - here).Magnitude
					end
				end
				if best then
					local cfg = best
					Kit.row(list, {
						icon = Art.blips[place[1]],
						iconColor = COLOR[place[1]],
						title = place[2],
						sub = `{cfg:GetAttribute("Label")}, {Route.distance(away)}`,
						buttons = {
							{
								text = "Go",
								tap = function()
									local at = cfg:GetAttribute("Position") :: Vector3
									mark(at, tostring(cfg:GetAttribute("Label")))
									setRaised(false)
									follow = false
									look(at)
								end,
							},
						},
					})
				end
			end
		end
		for _, job in jobs do
			local r = rows[job.id]
			if r then
				r.sub.Text = `{job.status}, {Route.distance(job.away)}`
			end
		end
	end
	fill()

	-- Fingers and mouse ------------------------------------------------------------------------------------------------
	local touchpad = Instance.new("TextButton")
	touchpad.Name = "Touchpad"
	touchpad.AutoButtonColor = false
	touchpad.BackgroundTransparency = 1
	touchpad.Text = ""
	touchpad.Size = UDim2.fromScale(1, 1)
	touchpad.ZIndex = 8
	touchpad.Parent = page

	local held: Vector2? = nil
	local moved = 0
	local function tap(at: Vector2)
		local p = (at - page.AbsolutePosition) / phone.scale()
		for _, b in blips do
			if b.icon.Visible then
				local x, y = toMap(b.cfg:GetAttribute("Position") :: Vector3)
				if (Vector2.new(x, y) - p).Magnitude < 13 then
					if b.job then
						mark(nil, nil, b.job)
					else
						mark(b.cfg:GetAttribute("Position") :: Vector3, tostring(b.cfg:GetAttribute("Label")))
					end
					return
				end
			end
		end
		mark(toWorld(at), "Marker")
	end
	table.insert(
		connections,
		touchpad.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				held, moved = Vector2.new(input.Position.X, input.Position.Y), 0
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if
				held
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				local at = Vector2.new(input.Position.X, input.Position.Y)
				local by = at - (held :: Vector2)
				held = at
				moved += by.Magnitude
				if moved > 6 then
					follow = false
					look(centre - Vector3.new(by.X, 0, by.Y) / phone.scale() / scale)
				end
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if
				held
				and (
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				local at = held :: Vector2
				held = nil
				if moved <= 6 then
					tap(at)
				end
			end
		end)
	)
	table.insert(
		connections,
		touchpad.InputChanged:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				zoom(1.25 ^ input.Position.Z, Vector2.new(input.Position.X, input.Position.Y))
			end
		end)
	)
	local pinched = 1
	table.insert(
		connections,
		touchpad.TouchPinch:Connect(function(_, factor: number, _, state: Enum.UserInputState)
			if state == Enum.UserInputState.Begin then
				pinched = 1
			end
			held = nil
			zoom(factor / pinched)
			pinched = factor
		end)
	)

	-- Drawing ----------------------------------------------------------------------------------------------------------
	local due = 0
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt: number)
			local character = player.Character
			local pivot = if character then character:GetPivot() else CFrame.identity
			if follow then
				look(pivot.Position)
			end
			local s = size()
			local tile = Art.MAP.tile * scale
			for _, t in tiles do
				local x, y = toMap(Vector3.new(Art.MAP.x + t.x * Art.MAP.tile, 0, Art.MAP.z + t.z * Art.MAP.tile))
				local on = x < s.X and y < s.Y and x + tile > 0 and y + tile > 0
				t.label.Visible = on
				if on then
					t.label.Position = UDim2.fromOffset(x, y)
					t.label.Size = UDim2.fromOffset(tile + 1, tile + 1)
				end
			end
			local px = math.clamp(15 + scale * 45, 17, 26)
			for _, b in blips do
				local x, y = toMap(b.cfg:GetAttribute("Position") :: Vector3)
				-- Zoomed far out only the jobs stay.
				local on = x > -10 and y > -10 and x < s.X + 10 and y < s.Y + 10 and (b.job ~= nil or scale > 0.055)
				b.icon.Visible = on
				if on then
					b.icon.Position = UDim2.fromOffset(x, y)
					b.icon.Size = UDim2.fromOffset(px, px)
					if b.job then
						local state = b.cfg:GetAttribute("State")
						b.icon.ImageColor3 = if state == "COOLDOWN" or state == "CLOSED" then SHUT else Kit.ORANGE
					end
				end
			end
			local x, y = toMap(pivot.Position)
			me.Position = UDim2.fromOffset(x, y)
			local ahead = pivot.LookVector
			me.Rotation = math.deg(math.atan2(ahead.X, -ahead.Z))
			local target = RouteStore.target
			pin.Visible = target ~= nil
			card.Visible = target ~= nil
			if target then
				local tx, ty = toMap(target)
				pin.Position = UDim2.fromOffset(tx, ty)
				cardTitle.Text = RouteStore.label
				local left = if RouteStore.left > 0 then RouteStore.left else (target - pivot.Position).Magnitude
				cardSub.Text = `{Route.distance(left)} by road`
			end
			line:draw(RouteStore.line, toMap, math.clamp(2.5 + scale * 12, 3.5, 8), 0, 0, s.X, s.Y)
			due += dt
			if due > 0.5 then
				due = 0
				fill()
			end
		end)
	)

	return function()
		for _, c in connections do
			c:Disconnect()
		end
	end
end

return { id = "maps", title = "Maps", icon = Art.apps.maps, order = 1, full = true, open = open }
