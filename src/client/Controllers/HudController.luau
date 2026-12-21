--!strict
-- HudController (GAME_PROMPT 7.10): the Phase 3 HUD.
--   Top-left: banked cash, and the bag in orange while you carry one.
--   Top-right: a north-up rounded-square minimap (220 px, 140 on touch) drawn from
--   City.network() (no tiles yet), with blips and the evade search circle; the HEAT bar
--   (five segments) under it, flashing while police see you, dimmed while evading.
--   Top-centre: toasts from Notify, and the jail / downed timers.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Police = require(ReplicatedStorage.Shared.Config.Police)

local ACCENT = Color3.fromRGB(255, 140, 0)
local PANEL = Color3.fromRGB(20, 22, 26)
local STREET = Color3.fromRGB(92, 96, 104)
local GROUND = Color3.fromRGB(38, 44, 40)
local SCALE = 0.3 -- minimap pixels per stud (220 px shows about 730 studs)
local TOAST_SECONDS = 3.5
local MAX_TOASTS = 3

local TOAST_COLORS = {
	info = Color3.fromRGB(235, 235, 235),
	good = Color3.fromRGB(110, 220, 120),
	bad = Color3.fromRGB(255, 105, 95),
	heat = ACCENT,
}

local BLIP_STYLE: { [string]: { color: Color3, text: string } } = {
	store = { color = ACCENT, text = "$" },
	safehouse = { color = Color3.fromRGB(80, 160, 255), text = "H" },
	gunshop = { color = Color3.fromRGB(220, 70, 60), text = "G" },
	hospital = { color = Color3.fromRGB(240, 240, 240), text = "+" },
	jewelry = { color = ACCENT, text = "J" },
	bank = { color = ACCENT, text = "B" },
	dealer = { color = Color3.fromRGB(120, 200, 255), text = "C" },
	police = { color = Color3.fromRGB(60, 120, 255), text = "P" },
}

local HudController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local cashLabel: TextLabel
local bagLabel: TextLabel
local mapFrame: Frame
local canvas: Frame
local overlay: Frame
local arrow: TextLabel
local searchCircle: Frame
local heatBar: Frame
local heatSegments: { Frame } = {}
local heatLabel: TextLabel
local toastList: Frame
local timerLabel: TextLabel
local minX, minZ = 0, 0
local policeBlips: { Frame } = {}
local carBlip: Frame
-- Server blips (Phase 4): wanted players for police, crew members for crews.
local netBlips: { Frame } = {}
local netData: { { kind: string, x: number, z: number, heat: number } } = {}

local function commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end

local function text(name: string, parent: Instance, size: number, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamBold
	l.TextSize = size
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.5
	l.Parent = parent
	return l
end

local function round(frame: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = frame
end

local function canvasPos(x: number, z: number): UDim2
	return UDim2.fromOffset((x - minX) * SCALE, (z - minZ) * SCALE)
end

local function rect(parent: Instance, x0: number, z0: number, x1: number, z1: number, color: Color3)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = canvasPos(math.min(x0, x1), math.min(z0, z1))
	f.Size = UDim2.fromOffset(math.abs(x1 - x0) * SCALE, math.abs(z1 - z0) * SCALE)
	f.Parent = parent
end

local function blip(parent: Instance, color: Color3, label: string, size: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	round(f, UDim.new(0.5, 0))
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1
	stroke.Parent = f
	if label ~= "" then
		local t = text("T", f, size - 3, Enum.Font.GothamBlack)
		t.Size = UDim2.fromScale(1, 1)
		t.TextColor3 = Color3.new(0, 0, 0)
		t.TextStrokeTransparency = 1
		t.Text = label
	end
	f.Parent = parent
	return f
end

-- Streets and intersections from the city data, on a canvas in world layout.
local function drawStreets()
	local ints, segs = City.network()
	local maxX, maxZ = -math.huge, -math.huge
	minX, minZ = math.huge, math.huge
	for _, it in ints do
		minX, minZ = math.min(minX, it.x), math.min(minZ, it.z)
		maxX, maxZ = math.max(maxX, it.x), math.max(maxZ, it.z)
	end
	local pad = 400
	minX, minZ, maxX, maxZ = minX - pad, minZ - pad, maxX + pad, maxZ + pad
	canvas.Size = UDim2.fromOffset((maxX - minX) * SCALE, (maxZ - minZ) * SCALE)
	local half = City.Downtown.streetWidth / 2
	for _, seg in segs do
		local a, b = ints[seg.a], ints[seg.b]
		if a and b then
			rect(
				canvas,
				math.min(a.x, b.x) - half,
				math.min(a.z, b.z) - half,
				math.max(a.x, b.x) + half,
				math.max(a.z, b.z) + half,
				STREET
			)
		end
	end
end

-- The winding roads outside the grid, from the island plan: one turned bar for every few road samples.
local function drawCoastRoads()
	local step = 3
	for _, samples in Island.roadSamples() do
		for i = 1, #samples - 1, step do
			local a, b = samples[i].pos, samples[math.min(i + step, #samples)].pos
			local dx, dz = b.X - a.X, b.Z - a.Z
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = STREET
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = canvasPos((a.X + b.X) / 2, (a.Z + b.Z) / 2)
			f.Size = UDim2.fromOffset(math.sqrt(dx * dx + dz * dz) * SCALE + 2, Island.ROAD_WIDTH * SCALE)
			f.Rotation = math.deg(math.atan2(dz, dx))
			f.Parent = canvas
		end
	end
end

local function drawFixedBlips()
	local folder = ReplicatedStorage:WaitForChild("MapBlips", 15)
	if folder == nil then
		return
	end
	local function addBlip(cfg: Instance)
		local kind = cfg:GetAttribute("Kind")
		local pos = cfg:GetAttribute("Position")
		local style = if type(kind) == "string" then BLIP_STYLE[kind] else nil
		if style == nil or typeof(pos) ~= "Vector3" then
			return
		end
		local b = blip(canvas, style.color, style.text, 14)
		b.Position = canvasPos(pos.X, pos.Z)
		if cfg:GetAttribute("RobberyId") ~= nil then
			local function sync()
				local state = cfg:GetAttribute("State")
				local open = state ~= "COOLDOWN" and state ~= "CLOSED"
				b.BackgroundColor3 = if open then style.color else Color3.fromRGB(110, 110, 110)
			end
			sync()
			cfg:GetAttributeChangedSignal("State"):Connect(sync)
		end
	end
	for _, cfg in folder:GetChildren() do
		addBlip(cfg)
	end
	folder.ChildAdded:Connect(addBlip)
end

-- Minimap and HEAT bar size follow PreferredInput (140 px on touch, 220 otherwise).
local function applyMapSize()
	local size = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 140 else 220
	mapFrame.Size = UDim2.fromOffset(size, size)
	heatBar.Position = UDim2.new(1, -16, 0, 8 + size + 8)
	heatBar.Size = UDim2.fromOffset(size, 22)
	local segWidth = (size - 50 - 4 * 4) / 5
	for i, seg in heatSegments do
		seg.Position = UDim2.fromOffset(50 + (i - 1) * (segWidth + 4), 3)
		seg.Size = UDim2.fromOffset(segWidth, 16)
	end
end

local function buildMinimap()
	mapFrame = Instance.new("Frame")
	mapFrame.Name = "Minimap"
	mapFrame.AnchorPoint = Vector2.new(1, 0)
	mapFrame.Position = UDim2.new(1, -16, 0, 8)
	mapFrame.BackgroundColor3 = GROUND
	mapFrame.ClipsDescendants = true
	round(mapFrame, UDim.new(0, 18))
	local stroke = Instance.new("UIStroke")
	stroke.Color = PANEL
	stroke.Thickness = 3
	stroke.Parent = mapFrame
	mapFrame.Parent = gui

	canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.Parent = mapFrame

	searchCircle = Instance.new("Frame")
	searchCircle.Name = "Search"
	searchCircle.AnchorPoint = Vector2.new(0.5, 0.5)
	searchCircle.BackgroundColor3 = ACCENT
	searchCircle.BackgroundTransparency = 0.9
	searchCircle.Visible = false
	round(searchCircle, UDim.new(0.5, 0))
	local ss = Instance.new("UIStroke")
	ss.Color = ACCENT
	ss.Thickness = 2
	ss.Parent = searchCircle
	searchCircle.Parent = canvas

	overlay = Instance.new("Frame")
	overlay.Name = "Overlay"
	overlay.BackgroundTransparency = 1
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.ZIndex = 5
	overlay.Parent = mapFrame

	carBlip = blip(overlay, Color3.fromRGB(120, 230, 255), "", 10)
	carBlip.Visible = false
	for i = 1, 12 do
		local p = blip(overlay, Color3.fromRGB(60, 120, 255), "", 9)
		p.Name = `Police{i}`
		p.Visible = false
		policeBlips[i] = p
	end

	arrow = text("You", overlay, 24, Enum.Font.GothamBlack)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(18, 18)
	arrow.Text = "^"
	arrow.TextColor3 = Color3.new(1, 1, 1)
	arrow.TextStrokeTransparency = 0
	arrow.ZIndex = 6

	-- HEAT bar under the map.
	local bar = Instance.new("Frame")
	bar.Name = "Heat"
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	heatBar = bar
	heatLabel = text("Label", bar, 14, Enum.Font.GothamBlack)
	heatLabel.Size = UDim2.fromOffset(46, 22)
	heatLabel.Text = "HEAT"
	heatLabel.TextXAlignment = Enum.TextXAlignment.Left
	for i = 1, 5 do
		local seg = Instance.new("Frame")
		seg.Name = `Seg{i}`
		seg.BackgroundColor3 = PANEL
		seg.BorderSizePixel = 0
		round(seg, UDim.new(0, 3))
		seg.Parent = bar
		heatSegments[i] = seg
	end
	applyMapSize()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyMapSize)

	drawStreets()
	drawCoastRoads()
	task.spawn(drawFixedBlips)
end

local function buildMoney()
	cashLabel = text("Cash", gui, 26, Enum.Font.GothamBlack)
	cashLabel.Position = UDim2.fromOffset(16, 8)
	cashLabel.Size = UDim2.fromOffset(260, 30)
	cashLabel.TextXAlignment = Enum.TextXAlignment.Left
	bagLabel = text("Bag", gui, 20, Enum.Font.GothamBold)
	bagLabel.Position = UDim2.fromOffset(16, 40)
	bagLabel.Size = UDim2.fromOffset(260, 24)
	bagLabel.TextXAlignment = Enum.TextXAlignment.Left
	bagLabel.TextColor3 = ACCENT
	local function refresh()
		local cash = player:GetAttribute("Cash")
		cashLabel.Text = if type(cash) == "number" then `${commas(cash)}` else "$..."
		local bag = player:GetAttribute("Bag")
		local cap = player:GetAttribute("BagCap")
		bagLabel.Visible = type(bag) == "number" and bag > 0
		bagLabel.Text = `BAG ${commas((bag :: number?) or 0)} / ${commas((cap :: number?) or 0)}`
	end
	for _, attr in { "Cash", "Bag", "BagCap" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	refresh()
end

local function toast(message: string, kind: string?)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(420, 34)
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 0.15
	frame.LayoutOrder = math.floor(os.clock() * 1000)
	round(frame, UDim.new(0, 8))
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 4, 1, -10)
	bar.Position = UDim2.fromOffset(6, 5)
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = TOAST_COLORS[kind or "info"] or TOAST_COLORS.info
	bar.Parent = frame
	local t = text("Text", frame, 17)
	t.Position = UDim2.fromOffset(18, 0)
	t.Size = UDim2.new(1, -24, 1, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Text = message
	frame.Parent = toastList
	local frames = {}
	for _, child in toastList:GetChildren() do
		if child:IsA("Frame") then
			table.insert(frames, child)
		end
	end
	table.sort(frames, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #frames - MAX_TOASTS do
		frames[i]:Destroy()
	end
	task.delay(TOAST_SECONDS, function()
		frame:Destroy()
	end)
end

local function buildToasts()
	toastList = Instance.new("Frame")
	toastList.Name = "Toasts"
	toastList.AnchorPoint = Vector2.new(0.5, 0)
	toastList.Position = UDim2.new(0.5, 0, 0, 8)
	toastList.Size = UDim2.fromOffset(420, 3 * 40)
	toastList.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = toastList
	toastList.Parent = gui

	timerLabel = text("Timer", gui, 24, Enum.Font.GothamBlack)
	timerLabel.AnchorPoint = Vector2.new(0.5, 0)
	timerLabel.Position = UDim2.new(0.5, 0, 0, 140)
	timerLabel.Size = UDim2.fromOffset(500, 34)
	timerLabel.Visible = false
end

local downedSince: number? = nil

local function update()
	local now = os.clock()
	-- HEAT bar.
	local heat = (player:GetAttribute("Heat") :: number?) or 0
	local seen = player:GetAttribute("HeatSeen") == true
	local flashOff = seen and math.floor(now * 4) % 2 == 1
	for i, seg in heatSegments do
		local lit = i <= heat
		seg.BackgroundColor3 = if lit then ACCENT else PANEL
		seg.BackgroundTransparency = if not lit then 0.2 elseif flashOff then 0.7 elseif not seen then 0.45 else 0
	end
	heatLabel.TextColor3 = if heat > 0 then ACCENT else Color3.new(1, 1, 1)

	-- Timers.
	local serverNow = Workspace:GetServerTimeNow()
	if player:GetAttribute("Jailed") == true then
		local left = math.max(0, math.ceil(((player:GetAttribute("JailUntil") :: number?) or 0) - serverNow))
		timerLabel.Text = string.format("VERANO COUNTY LOCKUP  %d:%02d", left // 60, left % 60)
		timerLabel.TextColor3 = Color3.new(1, 1, 1)
		timerLabel.Visible = true
	elseif player:GetAttribute("Downed") == true then
		downedSince = downedSince or now
		timerLabel.Text = `YOU'RE DOWN  {math.max(0, math.ceil(12 - (now - (downedSince :: number))))}`
		timerLabel.TextColor3 = Color3.fromRGB(255, 105, 95)
		timerLabel.Visible = true
	else
		downedSince = nil
		timerLabel.Visible = false
	end

	-- Minimap.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	local pos = root.Position
	local size = mapFrame.AbsoluteSize
	canvas.Position = UDim2.fromOffset(size.X / 2 - (pos.X - minX) * SCALE, size.Y / 2 - (pos.Z - minZ) * SCALE)
	local camLook = Workspace.CurrentCamera.CFrame.LookVector
	arrow.Rotation = math.deg(math.atan2(camLook.X, -camLook.Z))

	local function place(b: Frame, at: Vector3)
		local x = size.X / 2 + (at.X - pos.X) * SCALE
		local y = size.Y / 2 + (at.Z - pos.Z) * SCALE
		b.Position = UDim2.fromOffset(x, y)
		b.Visible = x > 0 and y > 0 and x < size.X and y < size.Y
	end

	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	carBlip.Visible = false
	if seat then
		place(carBlip, seat.Position)
		carBlip.Visible = false -- you are the car; the arrow covers it
	end

	local i = 0
	for _, unit in CollectionService:GetTagged("PoliceUnit") do
		local r = (unit :: Model).PrimaryPart
		if r and (r.Position - pos).Magnitude <= Police.directRadius and i < #policeBlips then
			i += 1
			place(policeBlips[i], r.Position)
			policeBlips[i].BackgroundColor3 = if math.floor(now * 3) % 2 == 0
				then Color3.fromRGB(60, 120, 255)
				else Color3.fromRGB(255, 60, 60)
		end
	end
	for k = i + 1, #policeBlips do
		policeBlips[k].Visible = false
	end

	for k, b in netData do
		local frame = netBlips[k]
		if frame == nil then
			frame = blip(overlay, Color3.new(1, 1, 1), "", 11)
			netBlips[k] = frame
		end
		place(frame, Vector3.new(b.x, 0, b.z))
		frame.BackgroundColor3 = if b.kind == "crew"
			then Color3.fromRGB(90, 220, 120)
			elseif math.floor(now * 4) % 2 == 0 then Color3.fromRGB(255, 60, 60)
			else ACCENT
	end
	for k = #netData + 1, #netBlips do
		netBlips[k].Visible = false
	end

	local r = (player:GetAttribute("SearchR") :: number?) or 0
	if heat > 0 and not seen and r > 0 then
		local sx = (player:GetAttribute("SearchX") :: number?) or pos.X
		local sz = (player:GetAttribute("SearchZ") :: number?) or pos.Z
		searchCircle.Position = canvasPos(sx, sz)
		searchCircle.Size = UDim2.fromOffset(r * 2 * SCALE, r * 2 * SCALE)
		searchCircle.Visible = true
	else
		searchCircle.Visible = false
	end
end

function HudController:Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1
	buildMoney()
	buildMinimap()
	buildToasts()
	Net.onClientEvent("Notify", function(message: string, kind: string?)
		toast(message, kind)
	end)
	Net.onClientEvent("Blips", function(list: any)
		if type(list) == "table" then
			netData = list
		end
	end)
	RunService.RenderStepped:Connect(update)
	-- A sniper scope fills the screen: the minimap, money and toasts hide while it is up.
	player:GetAttributeChangedSignal("Scoped"):Connect(function()
		gui.Enabled = player:GetAttribute("Scoped") ~= true
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

return HudController
