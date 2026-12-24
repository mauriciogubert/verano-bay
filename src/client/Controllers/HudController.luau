--!strict
-- HudController: the head-up display.
--   Top right, downwards: five wanted stars (and one more that only shows once somebody has it), the lit ones on fire (they go out and blink while the police have lost
--     you); red discs for what the police know (seen now, clothes, face, car); rounds in the magazine and in reserve;
--     the weapon in the hands. Cash shows for a moment when it changes and while a panel is open; the bag while carried.
--   Bottom left: a blue map that turns with the camera, N on its rim; on top of it the body, limb by limb (Util/LimbFigure).
-- Text messages are not here: they are captions (Util.Caption). Sizes come from Logic/HudLayout.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Police = require(ReplicatedStorage.Shared.Config.Police)
local Caption = require(ReplicatedStorage.Shared.Util.Caption)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local RouteLine = require(ReplicatedStorage.Shared.Util.RouteLine)
local RouteStore = require(ReplicatedStorage.Shared.Util.RouteStore)
local Armor = require(ReplicatedStorage.Shared.Logic.Armor)
local LimbFigure = require(ReplicatedStorage.Shared.Util.LimbFigure)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local WHITE = Color3.new(1, 1, 1)
local SEA = Color3.fromRGB(26, 84, 164)
local ORANGE = Color3.fromRGB(255, 176, 74)
local RED = Color3.fromRGB(255, 74, 64)
local BLUE = Color3.fromRGB(82, 150, 255)
local SHUT = Color3.fromRGB(138, 146, 160) -- a job that is closed for now
local ON_FOOT, DRIVING = 0.4, 0.27 -- map pixels per stud at scale 1
local ME = Vector2.new(0.51, 0.72) -- where you are on the map
local STARS = 6 -- the last one stays a secret until it is lit
local KNOWN_STARS = 5
local STAR = 31 -- px between stars at scale 1
local STAR_CANVAS = 66 -- the star's picture; the star itself fills about half of it
local STAR_AT = Vector2.new(0.5, 0.625) -- its middle in the picture
local FLAME_FRAMES, FLAME_FPS = 16, 18
local CASH_SECONDS = 5
local ARRIVED = 60 -- studs: the marker has done its work

-- Colours of the map's symbols; the shapes are Art.blips.
local BLIP: { [string]: Color3 } = {
	store = ORANGE,
	jewelry = ORANGE,
	bank = ORANGE,
	watches = ORANGE,
	casino = ORANGE,
	airport = ORANGE,
	exotic = ORANGE,
	train = ORANGE,
	safehouse = Color3.fromRGB(120, 230, 140),
	gunshop = WHITE,
	hospital = WHITE,
	garage = Color3.fromRGB(196, 160, 255),
	mods = Color3.fromRGB(255, 176, 64),
	buyer = Color3.fromRGB(255, 214, 92),
	bike = Color3.fromRGB(150, 235, 200),
	dealer = Color3.fromRGB(150, 215, 255),
	police = BLUE,
	army = Color3.fromRGB(150, 176, 104),
	atm = Color3.fromRGB(130, 220, 130),
}

type Blip = { icon: ImageLabel, at: Vector3, kind: string, always: boolean }

local HudController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local k = 1
local touch = false

local corner: Frame -- the top right stack
local starRow: Frame
local stars: { { flame: ImageLabel, lit: ImageLabel, dim: ImageLabel } } = {}
local knownRow: Frame
local known: { [string]: ImageLabel } = {}
local ammoRow: Frame
local magLabel: TextLabel
local reserveLabel: TextLabel
local gunImage: ImageLabel
local cashLabel: TextLabel
local bagLabel: TextLabel
local cashUntil = 0

local mapBox: Frame
local mapGroup: CanvasGroup
local rotor: Frame
local world: Frame
local searchCircle: Frame
local overlay: Frame
local me: ImageLabel
local north: Frame
local body: LimbFigure.Figure
local tiles: { { label: ImageLabel, x: number, z: number } } = {}
local mapScale = ON_FOOT

local blips: { Blip } = {}
local jobs: { [string]: Instance } = {} -- MapBlips entries by RobberyId
local jobBlip: ImageLabel
local routeLayer: Frame
local routeLine: any
local dots: { Frame } = {} -- police, crew, wanted players
local netData: { { kind: string, x: number, z: number, heat: number } } = {}

local function commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end

local function image(name: string, parent: Instance, id: string): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Image = id
	l.Parent = parent
	return l
end

local function clear(name: string, parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function round(frame: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = frame
end

-- Top right ------------------------------------------------------------------------------------------------------------

local function buildCorner()
	corner = clear("Corner", gui)
	corner.AnchorPoint = Vector2.new(1, 0)
	corner.Size = UDim2.fromOffset(0, 0)

	starRow = clear("Stars", corner)
	for i = 1, STARS do
		local flame = image(`Fire{i}`, starRow, Art.flames)
		flame.ImageRectSize = Vector2.new(256, 256)
		flame.ZIndex = 2
		local dim = image(`Dim{i}`, starRow, Art.starFlat)
		dim.ImageColor3 = Color3.fromRGB(14, 18, 30)
		dim.ImageTransparency = 0.45
		local lit = image(`Star{i}`, starRow, Art.star)
		lit.ZIndex = 3
		for _, l in { flame, dim, lit } do
			l.AnchorPoint = STAR_AT
		end
		stars[i] = { flame = flame, lit = lit, dim = dim }
	end

	knownRow = clear("Known", corner)
	for _, name in { "seen", "clothes", "face", "car" } do
		local disc = image(name, knownRow, "")
		Art.set(disc, Art.known[name])
		disc.AnchorPoint = Vector2.new(1, 0)
		known[name] = disc
	end

	ammoRow = clear("Ammo", corner)
	magLabel = HudText.new("Mag", ammoRow, 27, HudText.NUMBERS, 17)
	reserveLabel = HudText.new("Reserve", ammoRow, 27, HudText.NUMBERS, 17)
	reserveLabel.TextColor3 = Color3.fromRGB(188, 190, 196)
	cashLabel = HudText.new("Cash", corner, 28, HudText.NUMBERS, 17)
	cashLabel.TextColor3 = Color3.fromRGB(150, 232, 150)
	bagLabel = HudText.new("Bag", corner, 22, HudText.NUMBERS, 14)
	bagLabel.TextColor3 = ORANGE
	for _, l in { magLabel, reserveLabel, cashLabel, bagLabel } do
		l.AnchorPoint = Vector2.new(1, 0)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.TextXAlignment = Enum.TextXAlignment.Right
	end
	gunImage = image("Gun", corner, "")
	gunImage.AnchorPoint = Vector2.new(1, 0)

	local lastCash: number? = nil
	local function money()
		local cash = player:GetAttribute("Cash")
		if type(cash) == "number" then
			cashLabel.Text = `${commas(cash)}`
			if lastCash ~= nil and lastCash ~= cash then
				cashUntil = os.clock() + CASH_SECONDS
				if cash > lastCash then
					Sfx.flat(Interface.moneyUp)
				elseif not Modal.any() then -- shops, the phone and the mod shop have a sound of their own
					Sfx.flat(Interface.moneyDown)
				end
			end
			lastCash = cash
		end
		local bag = (player:GetAttribute("Bag") :: number?) or 0
		bagLabel.Text = `BAG ${commas(bag)} / {commas((player:GetAttribute("BagCap") :: number?) or 0)}`
		bagLabel.Visible = bag > 0
	end
	for _, attribute in { "Cash", "Bag", "BagCap" } do
		player:GetAttributeChangedSignal(attribute):Connect(money)
	end
	money()

	local lastHeat = (player:GetAttribute("Heat") :: number?) or 0
	player:GetAttributeChangedSignal("Heat"):Connect(function()
		local heat = (player:GetAttribute("Heat") :: number?) or 0
		if heat > lastHeat then
			Sfx.flat(Interface.police, 0.8, 1 + 0.04 * heat) -- another star
		end
		lastHeat = heat
	end)
end

local function drawCorner(now: number)
	local y = 0
	-- Stars: all five while wanted, or while someone is on the phone to the police about you.
	local heat = (player:GetAttribute("Heat") :: number?) or 0
	local seen = player:GetAttribute("HeatSeen") == true
	local calls = (player:GetAttribute("WitnessCalls") :: number?) or 0
	starRow.Visible = heat > 0 or calls > 0
	if starRow.Visible then
		local blink = math.floor(now * 3) % 2 == 0
		for i, star in stars do
			local place = STARS - i + 1 -- lights up from the right
			local lit = place <= heat
			star.dim.Visible = not lit or (not seen and not blink)
			star.dim.ImageTransparency = if heat == 0 and place == 1 and blink then 0.1 else 0.45
			star.dim.ImageColor3 = if heat == 0 and place == 1 and blink then RED else Color3.fromRGB(14, 18, 30)
			star.lit.Visible = lit and (seen or blink)
			star.flame.Visible = lit and seen
			if place > KNOWN_STARS and not lit then
				star.dim.Visible, star.lit.Visible, star.flame.Visible = false, false, false
			end
			if star.flame.Visible then
				local frame = math.floor(now * FLAME_FPS + i * 5) % FLAME_FRAMES
				star.flame.ImageRectOffset = Vector2.new(frame % 4 * 256, frame // 4 * 256)
			end
		end
		y += 34 * k
	end

	local discs = 0
	for _, name in { "car", "face", "clothes", "seen" } do
		local on = heat > 0 and player:GetAttribute(`Know_{name}`) == true
		local disc = known[name]
		disc.Visible = on
		if on then
			disc.Position = UDim2.fromOffset(-discs * 29 * k, 0)
			discs += 1
		end
	end
	knownRow.Visible = discs > 0
	knownRow.Position = UDim2.fromOffset(0, y)
	if discs > 0 then
		y += 31 * k
	end

	local weapon = player:GetAttribute("HudWeapon")
	local gun = if type(weapon) == "string" then Art.guns[weapon] else nil
	-- A handgun wears its numbers on the barrel (GunAmmoController).
	local class = if gun then Weapons.list[weapon :: string].class else ""
	ammoRow.Visible = gun ~= nil and class ~= "pistol" and class ~= "revolver"
	gunImage.Visible = gun ~= nil
	if gun then
		local reserve = player:GetAttribute("HudReserve")
		ammoRow.Position = UDim2.fromOffset(0, y)
		magLabel.Text = tostring(player:GetAttribute("HudMag") or 0)
		magLabel.TextTransparency = if player:GetAttribute("HudReloading") == true then 0.55 else 0
		reserveLabel.Visible = reserve ~= nil
		reserveLabel.Text = tostring(reserve or "")
		magLabel.Position = UDim2.fromOffset(if reserve ~= nil then -reserveLabel.AbsoluteSize.X - 13 * k else 0, 0)
		if ammoRow.Visible then
			y += 31 * k
		end
		if gunImage.Image ~= gun.image or gunImage.ImageRectOffset ~= gun.offset then
			Art.set(gunImage, gun)
		end
		gunImage.Position = UDim2.fromOffset(4 * k, y)
		y += 68 * k
	end

	cashLabel.Visible = now < cashUntil
		or Modal.isOpen("Wheel")
		or player:GetAttribute("PhoneUp") == true
		or player:GetAttribute("ShowCash") == true
	cashLabel.Position = UDim2.fromOffset(0, y)
	if cashLabel.Visible then
		y += 33 * k
	end
	bagLabel.Position = UDim2.fromOffset(0, y)
end

-- The map --------------------------------------------------------------------------------------------------------------

local function symbol(kind: string): ImageLabel
	local icon = image(kind, overlay, "")
	Art.set(icon, Art.blips[kind])
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.ImageColor3 = BLIP[kind] or WHITE
	icon.Visible = false
	return icon
end

local function watchBlips()
	local folder = ReplicatedStorage:WaitForChild("MapBlips", 15)
	if folder == nil then
		return
	end
	local function add(cfg: Instance)
		local kind = cfg:GetAttribute("Kind")
		local pos = cfg:GetAttribute("Position")
		if type(kind) ~= "string" or Art.blips[kind] == nil or typeof(pos) ~= "Vector3" then
			return
		end
		local entry: Blip = { icon = symbol(kind), at = pos, kind = kind, always = false }
		table.insert(blips, entry)
		cfg:GetAttributeChangedSignal("Position"):Connect(function()
			local at = cfg:GetAttribute("Position")
			if typeof(at) == "Vector3" then
				entry.at = at
			end
		end)
		local id = cfg:GetAttribute("RobberyId")
		if type(id) == "string" then
			jobs[id] = cfg
			local function sync()
				local state = cfg:GetAttribute("State")
				entry.icon.ImageColor3 = if state == "COOLDOWN" or state == "CLOSED" then SHUT else BLIP[kind]
			end
			sync()
			cfg:GetAttributeChangedSignal("State"):Connect(sync)
		end
	end
	for _, cfg in folder:GetChildren() do
		add(cfg)
	end
	folder.ChildAdded:Connect(add)
end

local function buildMap()
	mapBox = clear("Minimap", gui)
	mapGroup = Instance.new("CanvasGroup") -- the one kind of frame that clips what is turned
	mapGroup.Name = "Map"
	mapGroup.Size = UDim2.fromScale(1, 1)
	mapGroup.BackgroundColor3 = SEA
	mapGroup.BorderSizePixel = 0
	mapGroup.GroupTransparency = 0.06
	round(mapGroup, UDim.new(0, 8))
	mapGroup.Parent = mapBox
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(150, 190, 240)
	rim.Transparency = 0.55
	rim.Thickness = 1
	rim.Parent = mapGroup

	rotor = clear("Rotor", mapGroup)
	rotor.Position = UDim2.fromScale(ME.X, ME.Y)
	world = clear("World", rotor)
	for key, id in Art.mapTiles do
		local at = string.split(key, "_")
		local label = image(key, world, id)
		label.Visible = false
		table.insert(tiles, { label = label, x = tonumber(at[1]) :: number, z = tonumber(at[2]) :: number })
	end
	routeLayer = clear("Route", rotor)
	routeLayer.ZIndex = 2
	routeLine = RouteLine.new(routeLayer, 1)
	searchCircle = clear("Search", rotor)
	searchCircle.AnchorPoint = Vector2.new(0.5, 0.5)
	searchCircle.BackgroundColor3 = RED
	searchCircle.BackgroundTransparency = 0.72
	searchCircle.Visible = false
	searchCircle.ZIndex = 3
	round(searchCircle, UDim.new(0.5, 0))

	overlay = clear("Overlay", mapBox)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 5
	for i = 1, 24 do
		local dot = Instance.new("Frame")
		dot.Name = `Dot{i}`
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BorderSizePixel = 0
		dot.Visible = false
		round(dot, UDim.new(0.5, 0))
		local s = Instance.new("UIStroke")
		s.Thickness = 1
		s.Parent = dot
		dot.Parent = overlay
		dots[i] = dot
	end
	jobBlip = image("MarkedJob", overlay, "")
	jobBlip.AnchorPoint = Vector2.new(0.5, 0.5)
	jobBlip.ZIndex = 7
	jobBlip.Visible = false
	me = image("Me", overlay, Art.me)
	me.AnchorPoint = Vector2.new(0.5, 0.5)
	me.Position = UDim2.fromScale(ME.X, ME.Y)
	me.ZIndex = 8

	north = clear("North", overlay)
	north.AnchorPoint = Vector2.new(0.5, 0.5)
	north.BackgroundTransparency = 0
	north.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	north.ZIndex = 9
	round(north, UDim.new(0.5, 0))
	local n = Instance.new("TextLabel")
	n.Size = UDim2.fromScale(1, 1)
	n.BackgroundTransparency = 1
	n.FontFace = HudText.BOLD
	n.TextScaled = true
	n.TextColor3 = WHITE
	n.Text = "N"
	n.ZIndex = 10
	n.Parent = north

	body = LimbFigure.new(gui)
	task.spawn(watchBlips)
end

local function drawMap(now: number, dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if root == nil or camera == nil then
		return
	end
	local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
	local pos = root.Position
	local flat = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local size = mapBox.AbsoluteSize
	local cx, cy = size.X * ME.X, size.Y * ME.Y

	-- Fast travel sees further ahead.
	local speed = root.AssemblyLinearVelocity.Magnitude
	local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
	local goal = if seated then DRIVING + (ON_FOOT - DRIVING) * (1 - math.clamp(speed / 70, 0, 1)) else ON_FOOT
	mapScale += (goal - mapScale) * (1 - math.exp(-dt * 2))
	local s = mapScale * math.max(k, 0.7)

	local tile = Art.MAP.tile * s
	world.Position = UDim2.fromOffset((Art.MAP.x - pos.X) * s, (Art.MAP.z - pos.Z) * s)
	rotor.Rotation = -math.deg(math.atan2(flat.X, -flat.Z))
	local reach = size.Magnitude / s
	local tx, tz = (pos.X - Art.MAP.x) / Art.MAP.tile, (pos.Z - Art.MAP.z) / Art.MAP.tile
	local r = reach / Art.MAP.tile
	for _, t in tiles do
		local on = t.x < tx + r and t.x + 1 > tx - r and t.z < tz + r and t.z + 1 > tz - r
		t.label.Visible = on
		if on then
			t.label.Position = UDim2.fromOffset(t.x * tile, t.z * tile)
			t.label.Size = UDim2.fromOffset(tile + 1, tile + 1)
		end
	end

	-- Where a world position is on the box, and whether that is inside it.
	local function at(p: Vector3): (number, number, boolean)
		local right, up = HudLayout.turn(p.X - pos.X, p.Z - pos.Z, flat.X, flat.Z)
		local x, y = cx + right * s, cy - up * s
		return x, y, x > 4 and y > 4 and x < size.X - 4 and y < size.Y - 4
	end

	routeLine:draw(RouteStore.line, function(p: Vector3): (number, number)
		return (p.X - pos.X) * s, (p.Z - pos.Z) * s
	end, math.max(3, 5 * k), -size.Magnitude, -size.Magnitude, size.Magnitude, size.Magnitude)

	local icon = math.max(13, 19 * k)
	for _, b in blips do
		local x, y, inside = at(b.at)
		b.icon.Visible = inside
		if inside then
			b.icon.Position = UDim2.fromOffset(x, y)
			b.icon.Size = UDim2.fromOffset(icon, icon)
		end
	end

	-- The marked place stays on the rim while it is further away.
	local target: any = player:GetAttribute("Waypoint")
	local marked = player:GetAttribute("MarkedJob")
	local cfg = if type(marked) == "string" then jobs[marked] else nil
	local kind = "store"
	if cfg then
		target = cfg:GetAttribute("Position")
		kind = (cfg:GetAttribute("Kind") :: string?) or kind
	end
	jobBlip.Visible = typeof(target) == "Vector3"
	if typeof(target) == "Vector3" then
		if cfg then
			Art.set(jobBlip, Art.blips[kind])
			jobBlip.ImageColor3 = Color3.fromRGB(255, 226, 80)
		else
			jobBlip.Image = Art.pin
			jobBlip.ImageRectSize = Vector2.zero
			jobBlip.ImageRectOffset = Vector2.zero
			jobBlip.ImageColor3 = Color3.fromRGB(88, 164, 255)
		end
		local x, y, inside = at(target)
		if not inside then
			local dx, dy = x - cx, y - cy
			x, y = HudLayout.edge(cx, cy, dx, dy, size.X, size.Y)
		end
		jobBlip.Position = UDim2.fromOffset(x, y)
		local big = icon * (if cfg then 1.25 + 0.12 * math.sin(now * 5) else 1.5)
		jobBlip.Size = UDim2.fromOffset(big, big)
		local dx, dz = target.X - pos.X, target.Z - pos.Z
		if dx * dx + dz * dz < ARRIVED * ARRIVED then
			player:SetAttribute(if cfg then "MarkedJob" else "Waypoint", nil)
		end
	end

	local used = 0
	local function dot(p: Vector3, color: Color3, px: number)
		local x, y, inside = at(p)
		if inside and used < #dots then
			used += 1
			local d = dots[used]
			d.Position = UDim2.fromOffset(x, y)
			d.Size = UDim2.fromOffset(px * k, px * k)
			d.BackgroundColor3 = color
			d.Visible = true
		end
	end
	local flash = math.floor(now * 3) % 2 == 0
	for _, unit in CollectionService:GetTagged("PoliceUnit") do
		local part = (unit :: Model).PrimaryPart
		if part and (part.Position - pos).Magnitude <= Police.directRadius then
			dot(part.Position, if flash then BLUE else RED, 9)
		end
	end
	for _, model in CollectionService:GetTagged("Witness") do
		local part = (model :: Model).PrimaryPart or model:FindFirstChild("HumanoidRootPart")
		if part and part:IsA("BasePart") then
			dot(part.Position, if flash then RED else WHITE, 10)
		end
	end
	for _, b in netData do
		dot(
			Vector3.new(b.x, 0, b.z),
			if b.kind == "crew" then Color3.fromRGB(90, 220, 120) elseif flash then RED else ORANGE,
			10
		)
	end
	for i = used + 1, #dots do
		dots[i].Visible = false
	end

	local heat = (player:GetAttribute("Heat") :: number?) or 0
	local radius = (player:GetAttribute("SearchR") :: number?) or 0
	if heat > 0 and player:GetAttribute("HeatSeen") ~= true and radius > 0 then
		local sx = (player:GetAttribute("SearchX") :: number?) or pos.X
		local sz = (player:GetAttribute("SearchZ") :: number?) or pos.Z
		searchCircle.Position = UDim2.fromOffset((sx - pos.X) * s, (sz - pos.Z) * s)
		searchCircle.Size = UDim2.fromOffset(radius * 2 * s, radius * 2 * s)
		searchCircle.BackgroundColor3 = if flash then RED else BLUE
		searchCircle.Visible = true
	else
		searchCircle.Visible = false
	end

	-- N sits on the rim, where north is.
	local nr, nu = HudLayout.turn(0, -1, flat.X, flat.Z)
	local nx, ny = HudLayout.edge(cx, cy, nr, -nu, size.X, size.Y)
	north.Position = UDim2.fromOffset(nx, ny)

	LimbFigure.show(body, character :: Model)
	for _, region in Armor.REGIONS do
		body:armor(region, Armor.share(player, region))
	end
end

local function layout()
	local viewport = gui.AbsoluteSize
	if viewport.X < 50 then
		return -- not on screen yet
	end
	touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	k = HudLayout.scale(viewport)
	local rect = HudLayout.map(viewport, touch)
	mapBox.Position = UDim2.fromOffset(rect.x, rect.y)
	mapBox.Size = UDim2.fromOffset(rect.w, rect.h)
	local figure = HudLayout.body(viewport, touch)
	body.frame.Position = UDim2.fromOffset(figure.x, figure.y)
	body.frame.Size = UDim2.fromOffset(figure.w, figure.h)
	local mark = math.max(15, 21 * k)
	me.Size = UDim2.fromOffset(mark, mark)
	north.Size = UDim2.fromOffset(math.max(12, 15 * k), math.max(12, 15 * k))

	corner.Position = UDim2.new(1, -27 * k, 0, 22 * k)
	for i, star in stars do
		for _, l in { star.flame, star.dim, star.lit } do
			l.Size = UDim2.fromOffset(STAR_CANVAS * k, STAR_CANVAS * k)
			l.Position = UDim2.fromOffset(-(STARS - i) * STAR * k - 14 * k, 15 * k)
		end
	end
	for _, disc in known do
		disc.Size = UDim2.fromOffset(24 * k, 24 * k)
	end
	for _, l in { magLabel, reserveLabel, cashLabel, bagLabel } do
		l.Size = UDim2.fromOffset(0, 28 * k)
	end
	gunImage.Size = UDim2.fromOffset(134 * k, 67 * k)
end

-- Countdowns -----------------------------------------------------------------------------------------------------------

local downedSince: number? = nil

local function drawTimers(now: number)
	if player:GetAttribute("Jailed") == true then
		local left = math.ceil(((player:GetAttribute("JailUntil") :: number?) or 0) - Workspace:GetServerTimeNow())
		left = math.max(0, left)
		local pockets = ""
		for item, name in { Cutters = "wire cutters", SheetRope = "a sheet rope", Keycard = "a keycard" } do
			if player:GetAttribute(item) == true then
				pockets ..= (if pockets == "" then " You have " else " and ") .. name
			end
		end
		if pockets ~= "" then
			pockets ..= "."
		end
		Caption.hold("jail", string.format("Verano Bay Prison. %d:%02d to go.%s", left // 60, left % 60, pockets), 1)
	else
		Caption.hold("jail", nil)
	end
	if player:GetAttribute("Downed") == true then
		downedSince = downedSince or now
		local left = math.max(0, math.ceil(12 - (now - (downedSince :: number))))
		Caption.hold("downed", `You're down. Back on your feet in {left}.`, 5)
	else
		downedSince = nil
		Caption.hold("downed", nil)
	end
end

-- Roblox's own health bar sits where the stars are.
local function hideCoreHealth()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end) then
			return
		end
		task.wait(0.5)
	end
end

function HudController:Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	buildCorner()
	buildMap()
	task.spawn(hideCoreHealth)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	-- The inventory uses the whole screen.
	Modal.changed:Connect(function()
		local shown = not Modal.isOpen("Inventory")
		mapBox.Visible = shown
		body.frame.Visible = shown
		corner.Visible = shown
	end)
	Net.onClientEvent("Blips", function(list: any)
		if type(list) == "table" then
			netData = list
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		drawCorner(now)
		drawMap(now, dt)
		drawTimers(now)
	end)
	-- A sniper scope fills the screen.
	player:GetAttributeChangedSignal("Scoped"):Connect(function()
		gui.Enabled = player:GetAttribute("Scoped") ~= true
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
end

return HudController
