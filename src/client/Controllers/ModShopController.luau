--!strict
-- ModShopController: a garage from behind the wheel. Stop in the bay behind the shutter and the menu opens: kinds of
-- work on the left, what there is of it beside them. Pointing at something shows it on the car at once (on this screen
-- only); buying it goes through the server (ModShopService). The camera walks around the car and can be dragged; the
-- walls between it and the car are gone for the while, on this screen only.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local CarConfig = require(ReplicatedStorage.Shared.Config.CarMods)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Garage = require(ReplicatedStorage.Shared.Logic.Garage)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Mods = require(ReplicatedStorage.Shared.Vehicles.Mods)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Wheels = require(ReplicatedStorage.Shared.Vehicles.Wheels)
local Kit = require(script.Parent.Parent.Phone.Kit)

local ModShopController = {}

local ORANGE = Color3.fromRGB(255, 176, 64)
local PREVIEW = "ModPreview"
local RENDER = "VeranoGarageCamera"

type Tab = { id: string, name: string, yaw: number, near: number }
local TABS: { Tab } = {
	{ id = "paint", name = "Paint", yaw = 38, near = 1 },
	{ id = "finish", name = "Finish", yaw = 38, near = 1 },
	{ id = "wheels", name = "Wheels", yaw = 78, near = 0.86 },
	{ id = "rims", name = "Rim color", yaw = 78, near = 0.86 },
	{ id = "tint", name = "Window tint", yaw = 62, near = 0.8 },
	{ id = "neon", name = "Neon", yaw = 60, near = 1 },
	{ id = "spoiler", name = "Spoiler", yaw = 142, near = 1.05 },
	{ id = "tuning", name = "Tuning", yaw = 20, near = 0.9 },
	{ id = "service", name = "Service", yaw = 38, near = 1 },
}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local scaler: UIScale
local tabList: Frame
local grid: ScrollingFrame
local title: TextLabel
local cash: TextLabel
local car: Model? = nil
local links: { RBXScriptConnection } = {}
local current = TABS[1]
local showing: CarMods.Mods? = nil
local doneBay: BasePart? = nil -- the bay just used: it opens again after leaving it
local yaw, pitch, reach = 38, 14, 1
local dragging = false
local handsOff = 0
local home: CFrame? = nil -- where the car really stands; it turns on the spot for the camera
local HIDE = { "Hud", "DrivingHud", "WeaponHud" }
local hidden: { ScreenGui } = {}
local lamps: Model
local CAMERA_YAW = 24
local FOV = 68
local context: InputContext
-- The garage around the car: its groups of parts (GarageKit) that are out of the camera's way.
local room: Instance? = nil
local cut: { [Instance]: boolean } = {}
-- The work that is heard when what was asked for is done.
local WORK = {
	paint = Interface.spray,
	finish = Interface.spray,
	rims = Interface.spray,
	tint = Interface.spray,
	neon = Interface.tune,
	spoiler = Interface.tune,
	wheels = Interface.wheels,
	tuning = Interface.tune,
	repair = Interface.repair,
	tracker = Interface.tune,
	register = Interface.keys,
}
local ordered: string? = nil -- the kind of work just asked for
local paid = false

local function request(kind: string, price: number)
	local short = ((player:GetAttribute("Cash") :: number?) or 0) < price
	if short then
		Sfx.flat(Interface.denied)
	end
	ordered, paid = if short then nil else kind, price > 0
end

-- The car changed: if that was what was asked for, the work and the till.
local function delivered()
	local kind = ordered
	ordered = nil
	if kind then
		Sfx.flat((WORK :: any)[kind])
		if paid then
			Sfx.flat(Interface.buy)
		end
	end
end

local function money(n: number): string
	local text = tostring(math.floor(n))
	repeat
		local k
		text, k = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return "$" .. text
end

local function specOf(model: Model): Vehicles.VehicleSpec
	return Vehicles[model:GetAttribute("VehicleId") :: string]
end

local function real(): CarMods.Mods
	return CarMods.decode(car and car:GetAttribute("Mods"))
end

local function hideReal(model: Model, hide: boolean)
	local parts = model:FindFirstChild("ModParts")
	for _, inst in if parts then parts:GetDescendants() else {} do
		if inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if hide then 1 else 0
		elseif inst:IsA("Light") then
			inst.Enabled = not hide
		end
	end
end

-- The car as it would look; nil shows it as it is.
local function preview(mods: CarMods.Mods?)
	local model = car
	if model == nil then
		return
	end
	showing = mods
	local look = mods or real()
	Mods.apply(model, look, PREVIEW)
	hideReal(model, true)
	model:SetAttribute("ModsPreview", CarMods.encode(look))
end

local function cardStroke(parent: Instance, color: Color3, thick: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness = color, thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function wheelPicture(parent: Instance, spec: Vehicles.VehicleSpec, mods: CarMods.Mods)
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Position, view.Size = UDim2.new(0.5, -34, 0, 4), UDim2.fromOffset(68, 68)
	view.Ambient, view.LightColor = Color3.fromRGB(180, 184, 194), Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -0.6, -0.4)
	local wheel = Wheels.make(spec, mods)
	wheel.Anchored = true
	wheel.CFrame = CFrame.new()
	wheel.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	camera.CFrame =
		CFrame.lookAt(Vector3.new(spec.wheelRadius * 5.1, spec.wheelRadius * 0.9, spec.wheelRadius * 1.4), Vector3.zero)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
end

local function wingPicture(parent: Instance, spec: Vehicles.VehicleSpec, kind: string, color: Color3)
	if kind == "Stock" then
		Kit.icon(parent, Art.apps.garage, UDim2.new(0.5, -16, 0, 9), 32)
		return
	end
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Position, view.Size = UDim2.fromOffset(6, 2), UDim2.new(1, -12, 0, 46)
	view.Ambient, view.LightColor = Color3.fromRGB(190, 194, 204), Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.6, -1, -0.7)
	local model = Instance.new("Model")
	Mods.wing(model, spec, kind, color)
	model.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 13
	camera.CFrame = CFrame.lookAt(Vector3.new(7, 6, 15), Vector3.new(0, 0.6, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
end

-- One thing on offer. `owned`: it is on the car. onPoint: shown while pointed at.
local function tile(
	order: number,
	name: string,
	price: number?,
	owned: boolean,
	w: number,
	h: number,
	onPoint: (() -> ())?,
	onBuy: () -> ()
): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.LayoutOrder = order
	b.Text = ""
	b.AutoButtonColor = not owned
	b.BackgroundColor3 = Kit.CARD
	b.Size = UDim2.fromOffset(w, h)
	Kit.round(b, 10)
	local rim = cardStroke(b, if owned then ORANGE else Kit.LINE, if owned then 3 else 1.5)
	Kit.text(b, name, 15, {
		font = Kit.BOLD,
		align = Enum.TextXAlignment.Center,
		at = UDim2.new(0, 2, 1, -38),
		size = UDim2.new(1, -4, 0, 18),
	})
	Kit.text(b, if owned then "Fitted" elseif price then money(price) else "", 14, {
		color = if owned then ORANGE else Kit.SOFT,
		align = Enum.TextXAlignment.Center,
		at = UDim2.new(0, 2, 1, -21),
		size = UDim2.new(1, -4, 0, 16),
	})
	b.MouseEnter:Connect(function()
		if not owned then
			rim.Color = Kit.WHITE
			if onPoint then
				Sfx.flat(Interface.preview)
			end
		end
		if onPoint then
			onPoint()
		end
	end)
	b.MouseLeave:Connect(function()
		rim.Color = if owned then ORANGE else Kit.LINE
	end)
	b.SelectionGained:Connect(function()
		if onPoint and not owned then
			Sfx.flat(Interface.preview)
		end
		if onPoint then
			onPoint()
		end
	end)
	if not owned then
		Kit.tapped(b)
		b.Activated:Connect(onBuy)
	end
	b.Parent = grid
	return b
end

local function wide(
	order: number,
	icon: any,
	name: string,
	about: string,
	price: string,
	active: boolean,
	onTap: () -> ()
)
	local b = Instance.new("TextButton")
	b.LayoutOrder = order
	b.Text = ""
	b.AutoButtonColor = active
	b.BackgroundColor3 = Kit.CARD
	b.Size = UDim2.fromOffset(352, 74)
	Kit.round(b, 10)
	cardStroke(b, Kit.LINE, 1.5)
	local x = 14
	if icon then
		Kit.icon(b, icon, UDim2.new(0, 12, 0.5, -23), 46)
		x = 68
	end
	Kit.text(b, name, 18, { font = Kit.BOLD, at = UDim2.fromOffset(x, 12), size = UDim2.new(1, -x - 100, 0, 22) })
	Kit.text(
		b,
		about,
		14,
		{ color = Kit.SOFT, at = UDim2.fromOffset(x, 35), size = UDim2.new(1, -x - 96, 0, 34), wrap = true }
	)
	Kit.text(b, price, 17, {
		font = Kit.BOLD,
		color = if active then Kit.GREEN else Kit.SOFT,
		align = Enum.TextXAlignment.Right,
		at = UDim2.new(1, -112, 0, 0),
		size = UDim2.new(0, 98, 1, 0),
	})
	if active then
		Kit.tapped(b)
		b.Activated:Connect(onTap)
	end
	b.Parent = grid
	return b
end

local fill: () -> ()

local function fillTuning(_model: Model, spec: Vehicles.VehicleSpec, mods: any)
	for i, t in CarConfig.tuning do
		local level = mods[t.id]
		local nextLevel = level + 1
		local top = level >= 3
		local row = wide(
			i,
			nil,
			`{t.name}: {CarConfig.levelNames[level]}`,
			if top then "As good as it gets" else `{CarConfig.levelNames[nextLevel]}. {t.what}`,
			if top then "Fitted" else money(CarMods.price(spec, t.id, nextLevel)),
			not top,
			function()
				request("tuning", CarMods.price(spec, t.id, nextLevel))
				Net.fireServer("ModBuy", t.id, tostring(nextLevel))
			end
		)
		for k = 1, 3 do
			Kit.frame(
				row,
				UDim2.new(1, -112 + (k - 1) * 33, 1, -13),
				UDim2.fromOffset(30, 5),
				if k <= level then ORANGE else Kit.LINE,
				2
			)
		end
	end
end

local function fillService(model: Model, spec: Vehicles.VehicleSpec)
	local health = ((model:GetAttribute("Health") :: number?) or 1)
		/ math.max(1, (model:GetAttribute("MaxHealth") :: number?) or 1)
	local broken = health < 0.995 or model:GetAttribute("Crumple") ~= nil
	wide(
		1,
		Art.apps.mechanic,
		"Repair",
		if broken then `{math.floor(health * 100)}% left. Dents out, engine fixed.` else "Nothing to fix",
		if broken then money(CarMods.repairPrice(spec, 1 - health)) else "",
		broken,
		function()
			request("repair", CarMods.repairPrice(spec, 1 - health))
			Net.fireServer("ModBuy", "repair", "")
		end
	)
	local tracked = model:GetAttribute("Tracker") == true
	wide(
		2,
		Art.apps.scanner,
		"Tracker removal",
		if tracked then "The police see where this car is until it's out." else "No tracker in this one",
		if tracked then money(CarMods.trackerPrice(spec)) else "",
		tracked,
		function()
			request("tracker", CarMods.trackerPrice(spec))
			Net.fireServer("ModBuy", "tracker", "")
		end
	)
	local owner = model:GetAttribute("OwnerUserId")
	local free = owner == nil and model:GetAttribute("PersonalCar") ~= true
	wide(
		3,
		Art.apps.garage,
		"Make it yours",
		if owner == player.UserId
			then "This car is yours"
			elseif not free then "It belongs to somebody else"
			elseif tracked then "The tracker has to come out first"
			else "New plates and papers. It goes to your garage.",
		if free then money(CarMods.registerPrice(spec)) else "",
		free and not tracked,
		function()
			request("register", CarMods.registerPrice(spec))
			Net.fireServer("ModBuy", "register", "")
		end
	)
end

fill = function()
	local model = car
	if model == nil then
		return
	end
	local at = grid.CanvasPosition
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local spec = specOf(model)
	local mods: any = real()
	title.Text = current.name
	local id = current.id
	if id == "tuning" then
		fillTuning(model, spec, mods)
	elseif id == "service" then
		fillService(model, spec)
	else
		local small = id == "paint" or id == "rims" or id == "neon"
		for i, entry in CarMods.lists[id] do
			local with = CarMods.with(mods, id, entry.id) :: CarMods.Mods
			local b = tile(
				i,
				entry.name,
				CarMods.price(spec, id, entry.id),
				mods[id] == entry.id,
				if small then 82 else 112,
				if id == "wheels" then 114 elseif small then 88 else 84,
				function()
					preview(with)
				end,
				function()
					request(id, CarMods.price(spec, id, entry.id))
					Net.fireServer("ModBuy", id, entry.id)
				end
			)
			if id == "wheels" then
				wheelPicture(b, spec, with)
			elseif id == "spoiler" then
				wingPicture(
					b,
					spec,
					entry.id,
					if mods.paint == "Stock" then spec.color else CarMods.find("paint", mods.paint).color
				)
			else
				local color = if id == "finish"
					then (if mods.paint == "Stock" then spec.color else CarMods.find("paint", mods.paint).color)
					elseif entry.id == "Stock" and id == "paint" then spec.color
					else entry.color
				local dot = Kit.frame(b, UDim2.new(0.5, -18, 0, 8), UDim2.fromOffset(36, 36), color, 18)
				cardStroke(dot, Color3.new(1, 1, 1), 1).Transparency = 0.6
				if id == "finish" then
					local g = Instance.new("UIGradient")
					g.Rotation = 60
					local shine = math.clamp(entry.shine, 0, 0.75)
					g.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1):Lerp(Color3.new(0.25, 0.25, 0.3), shine)),
						ColorSequenceKeypoint.new(1, Color3.new(0.75, 0.75, 0.78)),
					})
					g.Parent = dot
				elseif id == "tint" and entry.see >= 0 then
					dot.BackgroundTransparency = entry.see * 0.6
				end
			end
		end
	end
	task.defer(function()
		grid.CanvasPosition = at
	end)
end

local function pick(tab: Tab)
	current = tab
	handsOff = 0
	for _, b in tabList:GetChildren() do
		if b:IsA("TextButton") then
			local on = b.Name == tab.id
			b.BackgroundColor3 = if on then ORANGE else Kit.CARD
			b.TextColor3 = if on then Color3.fromRGB(24, 20, 10) else Kit.WHITE
		end
	end
	grid.CanvasPosition = Vector2.zero
	preview(nil)
	fill()
end

local function layout()
	local camera = Workspace.CurrentCamera
	scaler.Scale = math.clamp(camera.ViewportSize.Y / 860, 0.55, 1.6)
end

-- A wall, the roof or the shutter out of sight, and back.
local function hideWall(group: Instance, hide: boolean)
	for _, inst in group:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if hide then 1 else 0
		elseif inst:IsA("SurfaceGui") then
			inst.Enabled = not hide
		end
	end
	cut[group] = if hide then true else nil
end

-- The group of the garage a part belongs to; not its floor.
local function wallOf(part: Instance): Instance?
	local at: Instance? = part
	while at and at.Parent ~= room do
		at = at.Parent
	end
	return if at and at.Name ~= "Floor" then at else nil
end

-- Work lights over the bay, stronger after dark.
local function lights(at: CFrame)
	lamps = Instance.new("Model")
	lamps.Name = "GarageLights"
	for _, spot in { Vector3.new(-6, 8, -13), Vector3.new(6, 8, -13), Vector3.new(0, 9, 3) } do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency = 1
		part.Size = Vector3.one
		part.CFrame = at * CFrame.new(spot)
		local light = Instance.new("PointLight")
		light.Range = 32
		light.Color = Color3.fromRGB(255, 244, 226)
		local hour = Lighting.ClockTime
		light.Brightness = if hour < 6.6 or hour > 17.6 then 1.7 else 0.35
		light.Parent = part
		part.Parent = lamps
	end
	lamps.Parent = Workspace
end

local function updateCamera(dt: number)
	local model = car
	local root = model and model.PrimaryPart
	if model == nil or root == nil then
		return
	end
	local spec = specOf(model)
	handsOff = math.max(0, handsOff - dt)
	if not dragging and handsOff == 0 then
		local k = 1 - math.exp(-dt * 3)
		yaw += (current.yaw + math.sin(os.clock() * 0.35) * 9 - yaw) * k
		pitch += (13 - pitch) * k
		reach += (current.near - reach) * k
	end
	-- The camera stays on the street side; the car turns under it.
	local stand = home or root.CFrame
	root.CFrame = stand * CFrame.Angles(0, math.rad(CAMERA_YAW - yaw), 0)
	local camera = Workspace.CurrentCamera
	local target = root.Position + Vector3.new(0, 0.4, 0)
	local around = stand.Rotation * CFrame.Angles(0, math.rad(CAMERA_YAW), 0) * CFrame.Angles(math.rad(-pitch), 0, 0)
	-- yaw 0 looks at the nose: the camera stands in front of the car.
	local dir = (around.LookVector * Vector3.new(1, -1, 1)).Unit
	local params = RaycastParams.new()
	local through: { Instance } = { model, player.Character :: Model }
	for group in cut do
		table.insert(through, group)
	end
	params.FilterDescendantsInstances = through
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- The menu covers the left: the car stands in the middle of the rest.
	local free = panel.AbsoluteSize.X / math.max(1, camera.ViewportSize.X)
	local halfWide = math.tan(math.rad(FOV / 2)) * (camera.ViewportSize.X / camera.ViewportSize.Y) * free
	local distance = (5 + spec.size.Z * 0.78) * reach
	local look = CFrame.lookAt(target + dir * distance, target)
	local eye = look * CFrame.new(-halfWide * distance, 0, 0)
	local hit = Workspace:Spherecast(target, 0.8, eye.Position - target, params)
	-- A wall of the garage between: away with it.
	for _ = 1, 4 do
		local wall = if hit and room and hit.Instance:IsDescendantOf(room) then wallOf(hit.Instance) else nil
		if wall == nil then
			break
		end
		hideWall(wall, true)
		table.insert(through, wall)
		params.FilterDescendantsInstances = through
		hit = Workspace:Spherecast(target, 0.8, eye.Position - target, params)
	end
	-- Trees and lamp posts: closer.
	if hit then
		distance = math.max(9, distance * (hit.Distance - 0.5) / (eye.Position - target).Magnitude)
		eye = CFrame.lookAt(target + dir * distance, target) * CFrame.new(-halfWide * distance, 0, 0)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	camera.CFrame = eye
end

local function close()
	local model = car
	car = nil
	RunService:UnbindFromRenderStep(RENDER)
	ordered = nil
	if model then
		Sfx.flat(Interface.shopClose)
	end
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	gui.Enabled = false
	context.Enabled = false
	Modal.set("ModShop", false)
	for _, screen in hidden do
		screen.Enabled = true
	end
	table.clear(hidden)
	if model and model.PrimaryPart and home and model.PrimaryPart.Anchored then
		model.PrimaryPart.CFrame = home
	end
	home = nil
	for group in table.clone(cut) do
		hideWall(group, false)
	end
	room = nil
	lamps:Destroy()
	if model and model.Parent then
		-- Back to what the server says.
		local mods = CarMods.decode(model:GetAttribute("Mods"))
		Mods.apply(model, mods, PREVIEW)
		local holder = model:FindFirstChild(PREVIEW)
		if holder then
			holder:Destroy()
		end
		hideReal(model, false)
		model:SetAttribute("ModsPreview", nil)
	end
end

local function bayAt(pos: Vector3): BasePart?
	for _, inst in CollectionService:GetTagged("ModShop") do
		local bay = inst :: BasePart
		if Garage.inBay(bay.CFrame:PointToObjectSpace(pos), bay.Size) then
			return bay
		end
	end
	return nil
end

local function openFor(model: Model)
	if car == model then
		return
	end
	car = model
	ordered = nil
	Sfx.flat(Interface.shopOpen)
	home = (model.PrimaryPart :: BasePart).CFrame
	lights(home)
	local bay = bayAt(home.Position)
	room = if bay then bay.Parent else nil
	for _, name in { "Front", "Shutter", "Roof" } do
		local group = room and room:FindFirstChild(name)
		if group then
			hideWall(group, true)
		end
	end
	for _, name in HIDE do
		local screen = (player :: any).PlayerGui:FindFirstChild(name)
		if screen and screen.Enabled then
			screen.Enabled = false
			table.insert(hidden, screen)
		end
	end
	Modal.set("ModShop", true)
	context.Enabled = true
	gui.Enabled = true
	layout()
	yaw, pitch, reach = 10, 13, 1.1
	pick(TABS[1])
	for _, name in { "Mods", "Health", "Crumple", "Tracker", "OwnerUserId" } do
		table.insert(links, model:GetAttributeChangedSignal(name):Connect(delivered))
	end
	table.insert(
		links,
		model:GetAttributeChangedSignal("Mods"):Connect(function()
			task.wait() -- the parts come with the attribute
			if car == model then
				preview(nil)
				fill()
			end
		end)
	)
	for _, name in { "Health", "Crumple", "Tracker", "OwnerUserId" } do
		table.insert(
			links,
			model:GetAttributeChangedSignal(name):Connect(function()
				if car == model and current.id == "service" then
					fill()
				end
			end)
		)
	end
	table.insert(
		links,
		model.ChildAdded:Connect(function(child)
			if child.Name == "ModParts" then
				task.wait()
				if car == model then
					hideReal(model, true)
				end
			end
		end)
	)
	RunService:BindToRenderStep(RENDER, Enum.RenderPriority.Camera.Value + 5, updateCamera)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ModShop"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	panel = Kit.frame(gui, UDim2.new(0, 0, 0, 0), UDim2.new(0, 560, 1, 0))
	scaler = Instance.new("UIScale")
	scaler.Parent = panel
	local back = Kit.frame(panel, UDim2.fromOffset(18, 70), UDim2.fromOffset(536, 720), Kit.BACK, 16)
	back.BackgroundTransparency = 0.08
	cardStroke(back, ORANGE, 2).Transparency = 0.35
	Kit.icon(back, Art.apps.mechanic, UDim2.fromOffset(16, 14), 42)
	Kit.text(
		back,
		"TORQUE BROS AUTO",
		24,
		{ font = Kit.HEAVY, at = UDim2.fromOffset(68, 12), size = UDim2.fromOffset(280, 26) }
	)
	cash = Kit.text(
		back,
		"",
		18,
		{ font = Kit.BOLD, color = Kit.GREEN, at = UDim2.fromOffset(68, 38), size = UDim2.fromOffset(280, 20) }
	)
	Kit.button(back, "Drive out", ORANGE, function()
		Net.fireServer("ModClose")
	end, UDim2.fromOffset(118, 40), UDim2.new(1, -134, 0, 16)).TextColor3 =
		Color3.fromRGB(24, 20, 10)
	tabList = Kit.frame(back, UDim2.fromOffset(16, 78), UDim2.fromOffset(130, 620))
	local tl = Instance.new("UIListLayout")
	tl.Padding = UDim.new(0, 8)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tabList
	for i, tab in TABS do
		local b = Kit.button(tabList, tab.name, Kit.CARD, function()
			pick(tab)
		end, UDim2.fromOffset(130, 44), UDim2.new())
		b.Name = tab.id
		b.LayoutOrder = i
	end
	title =
		Kit.text(back, "", 20, { font = Kit.HEAVY, at = UDim2.fromOffset(162, 78), size = UDim2.fromOffset(352, 26) })
	grid = Instance.new("ScrollingFrame")
	grid.Name = "Offers"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position, grid.Size = UDim2.fromOffset(160, 110), UDim2.fromOffset(368, 594)
	grid.ScrollBarThickness = 5
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3), UDim.new(0, 8)
	pad.Parent = grid
	local flow = Instance.new("UIListLayout")
	flow.FillDirection = Enum.FillDirection.Horizontal
	flow.Wraps = true
	flow.Padding = UDim.new(0, 8)
	flow.SortOrder = Enum.SortOrder.LayoutOrder
	flow.Parent = grid
	grid.Parent = back
	-- Leaving the list shows the car as it is again.
	grid.MouseLeave:Connect(function()
		if car and showing then
			preview(nil)
		end
	end)
	local hint = HudText.new("Hint", gui, 20)
	hint.Text = "Drag to look around"
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.Position = UDim2.new(1, -24, 1, -20)
	hint.Size = UDim2.fromOffset(300, 26)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	gui.Parent = player:WaitForChild("PlayerGui")

	context = Instance.new("InputContext")
	context.Name = "ModShop"
	context.Priority = 3000
	context.Sink = true
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "DriveOut"
	action.Type = Enum.InputActionType.Bool
	for _, code in { Enum.KeyCode.E, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		Net.fireServer("ModClose")
	end)
	action.Parent = context
	context.Parent = player:WaitForChild("PlayerScripts")
end

local function drivenCar(): Model?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return if seat and seat.Name == "DriverSeat" then seat:FindFirstAncestorOfClass("Model") else nil
end

function ModShopController:Start()
	build()
	UserInputService.InputBegan:Connect(function(input, used)
		if
			car
			and not used
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragging = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)
	local last: Vector3? = nil
	UserInputService.InputChanged:Connect(function(input)
		if car == nil then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			if dragging and last then
				local d = input.Position - last
				yaw -= d.X * 0.35
				pitch = math.clamp(pitch + d.Y * 0.2, 2, 60)
				handsOff = 6
			end
			last = input.Position
		elseif input.UserInputType == Enum.UserInputType.MouseWheel and dragging == false then
			local mouse = UserInputService:GetMouseLocation()
			if mouse.X > panel.AbsoluteSize.X then
				reach = math.clamp(reach - input.Position.Z * 0.08, 0.6, 1.5)
				handsOff = 6
			end
		end
	end)
	task.spawn(function()
		local still = 0
		while true do
			task.wait(0.15)
			local model = drivenCar()
			local root = model and model.PrimaryPart
			if car then
				if model ~= car or car:GetAttribute("InShop") ~= player.UserId then
					close()
				else
					cash.Text = money((player:GetAttribute("Cash") :: number?) or 0)
				end
				continue
			end
			if model == nil or root == nil then
				doneBay = nil
				continue
			end
			if model:GetAttribute("InShop") == player.UserId then
				doneBay = bayAt(root.Position)
				openFor(model)
				continue
			end
			local bay = bayAt(root.Position)
			if bay == nil then
				doneBay = nil
			elseif (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 2.5 then
				still = 0
			elseif still < 3 then
				still += 1 -- standing for a moment: the server has seen it stop as well
			elseif bay ~= doneBay then
				doneBay = bay -- asked once; refused or not, it takes driving in again
				Net.fireServer("ModOpen")
			end
		end
	end)
end

return ModShopController
