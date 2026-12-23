--!strict
-- WheelController: the item wheel. Hold Tab (gamepad L1, or the round touch button), point at a segment, let go: the
-- weapon goes into the hands (a quick tap puts the weapon away, or takes the last one out again). Details: the
-- weapon goes into the hands, a consumable is used once, an empty segment means bare hands. The mouse wheel and 1 to 8
-- pick as well; 1 to 8 also work with the wheel shut (the weapon already in the hands is put away).
--   The wheel is a SurfaceGui on an invisible client-only part held in front of the camera, so leaning the part toward
--   the pointer gives true perspective. Shapes and angles come from Logic/PanelMath, contents from InventoryStore.
-- Roblox's own backpack bar and player list are switched off here: this replaces the one and shares Tab with the other.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Art = require(Shared.Config.Art)
local Items = require(Shared.Config.Items)
local Armor = require(Shared.Logic.Armor)
local CameraFeel = require(Shared.Logic.CameraFeel)
local Inventory = require(Shared.Logic.Inventory)
local PanelMath = require(Shared.Logic.PanelMath)
local Net = require(Shared.Net.Net)
local InventoryStore = require(Shared.Util.InventoryStore)
local ItemPicture = require(Shared.Util.ItemPicture)
local Modal = require(Shared.Util.Modal)

local SEGMENTS = PanelMath.SEGMENTS
local CANVAS = 660 -- design units; the ring is RING wide in its middle
local RING = 560
local CENTRE = CANVAS / 2
local MID = RING / 2 * 0.735 -- radius of the icons
local ICON = 122
local DEAD = RING / 2 * 0.2 -- pointer this close to the centre changes nothing
local DISTANCE = 6 -- studs from the camera
local TILT_SETTLE = 0.28 -- seconds
local HOVER_TAU = 0.05
local HOVER_SCALE = 0.07
local HOVER_PUSH = 10
local BLUR = 14
local MOUSE_WAKE = 5 -- pixels the mouse must move to take over from the number keys
local STICK_DEAD = 0.45
local HOLD_SECONDS = 0.17 -- the key held this long is a hold, let go before is a tap
local PANEL_GUIS = { "Dealer" } -- the phone tells Modal

local GREY = Color3.fromRGB(96, 102, 114)
local RIM = Color3.fromRGB(26, 28, 34)
local DIVIDER = Color3.fromRGB(236, 240, 250)
local HOVER = Color3.fromRGB(126, 196, 240)
local BLUE = Color3.fromRGB(66, 156, 255)
local INK = Color3.fromRGB(16, 18, 24)
local FONT = Font.new(Font.fromEnum(Enum.Font.Oswald).Family, Enum.FontWeight.Bold)

type Segment = {
	root: Frame,
	scale: UIScale,
	base: ImageLabel,
	fill: ImageLabel,
	wipe: UIGradient,
	arc: ImageLabel,
	icon: ImageLabel,
	ammo: TextLabel,
	hover: number, -- 0..1
	body: { ImageLabel },
}

local WheelController = {}

-- The screen as this controller sees it. Tests set Screen where no window is drawn (its real size is then 1 x 1).
WheelController.Screen = nil :: Vector2?

local function viewportOf(camera: Camera): Vector2
	return WheelController.Screen or camera.ViewportSize
end

local player = Players.LocalPlayer
local state = "closed" -- closed, open, closing
local since = 0 -- os.clock() when the state began
local hovered = 1
local touchMode = false
local manual: Vector2? = nil -- mouse position when a key picked the segment; the mouse takes over once it moves
local pointer: Vector2? = nil -- viewport pixels, nil = resting in the middle
local pitch, pitchVel, yaw, yawVel = 0, 0, 0, 0
local scale = 1
local view: { [number]: Inventory.WheelEntry } = {}

local part: Part
local gui: SurfaceGui
local rootScale: UIScale
local segments: { Segment } = {}
local nameLabel: TextLabel
local countLabel: TextLabel
local lineLabel: TextLabel
local armorLabel: TextLabel
local badge: Frame
local blur: BlurEffect
local openContext: InputContext
local stick: InputAction
local touchGui: ScreenGui
local catcher: TextButton

local function image(parent: Instance, id: string, color: Color3, transparency: number, rotation: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Image = id
	label.ImageColor3 = color
	label.ImageTransparency = transparency
	label.Rotation = rotation
	label.Parent = parent
	return label
end

local function words(parent: Instance, name: string, x: number, y: number, w: number, h: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(w, h)
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.ZIndex = 8
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 2
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function buildSegment(parent: Instance, i: number): Segment
	local rotation = (i - 1) * 360 / SEGMENTS
	local dx, dy = PanelMath.segmentDir(i)
	local root = Instance.new("Frame")
	root.Name = `Segment{i}`
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromOffset(CENTRE, CENTRE)
	root.Size = UDim2.fromOffset(RING, RING)
	root.BackgroundTransparency = 1
	local grow = Instance.new("UIScale")
	grow.Parent = root

	local base = image(root, Art.wheel.fill, GREY, 0.42, rotation)
	base.Name = "Base"
	local fill = image(root, Art.wheel.fill, HOVER, 0.12, rotation)
	fill.Name = "Fill"
	fill.ZIndex = 2
	-- The hover colour wipes from the inner edge out: the gradient's step is moved with Offset.
	local wipe = Instance.new("UIGradient")
	wipe.Rotation = 90
	wipe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.49, 1),
		NumberSequenceKeypoint.new(0.51, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	wipe.Parent = fill
	local rim = image(root, Art.wheel.rim, RIM, 0.35, rotation)
	rim.Name = "Rim"
	rim.ZIndex = 3
	local line = image(root, Art.wheel.line, DIVIDER, 0.2, rotation)
	line.Name = "Line"
	line.ZIndex = 4
	local arc = image(root, Art.wheel.arc, BLUE, 0, rotation)
	arc.Name = "Arc"
	arc.ZIndex = 5
	arc.Visible = false

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromOffset(RING / 2 + dx * MID, RING / 2 + dy * MID - 8)
	icon.Size = UDim2.fromOffset(ICON, ICON)
	icon.BackgroundTransparency = 1
	icon.ResampleMode = Enum.ResamplerMode.Pixelated
	icon.ZIndex = 6
	icon.Parent = root
	local ammo = words(root, "Ammo", RING / 2 + dx * MID, RING / 2 + dy * MID + 42, 130, 40)
	root.Parent = parent
	return {
		root = root,
		scale = grow,
		base = base,
		fill = fill,
		wipe = wipe,
		arc = arc,
		icon = icon,
		ammo = ammo,
		hover = 0,
		body = { base, rim, line },
	}
end

local function buildWheel()
	part = Instance.new("Part")
	part.Name = "ItemWheel"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1

	gui = Instance.new("SurfaceGui")
	gui.Name = "ItemWheel"
	gui.ResetOnSpawn = false
	gui.Adornee = part
	gui.Face = Enum.NormalId.Back
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromOffset(CANVAS, CANVAS)
	root.BackgroundTransparency = 1
	rootScale = Instance.new("UIScale")
	rootScale.Parent = root
	root.Parent = gui

	for i = 1, SEGMENTS do
		segments[i] = buildSegment(root, i)
	end

	nameLabel = words(root, "ItemName", CENTRE, CENTRE - 34, 236, 42)
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	countLabel = words(root, "Count", CENTRE, CENTRE + 6, 200, 34)
	countLabel.RichText = true
	lineLabel = words(root, "Line", CENTRE, CENTRE + 40, 220, 26)
	lineLabel.TextColor3 = Color3.fromRGB(206, 210, 218)
	lineLabel.TextTruncate = Enum.TextTruncate.AtEnd

	badge = Instance.new("Frame")
	badge.Name = "ArmorBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromOffset(CENTRE + 246, CENTRE + 246)
	badge.Size = UDim2.fromOffset(74, 74)
	badge.BackgroundColor3 = Color3.fromRGB(70, 74, 84)
	badge.BackgroundTransparency = 0.3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = badge
	local shield = Instance.new("ImageLabel")
	shield.Name = "Shield"
	shield.AnchorPoint = Vector2.new(0.5, 0)
	shield.Position = UDim2.new(0.5, 0, 0, 8)
	shield.Size = UDim2.fromOffset(34, 34)
	shield.BackgroundTransparency = 1
	Art.set(shield, Art.icons.shield)
	shield.Parent = badge
	armorLabel = words(badge, "Value", 37, 54, 70, 24)
	badge.Parent = root

	blur = Instance.new("BlurEffect")
	blur.Name = "WheelBlur"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- The segment that is in use now: the held weapon's, else the bare-hands one.
local function currentSegment(): number
	local _, held = InventoryStore.held()
	if held ~= nil then
		for i, entry in view do
			if entry.id == held then
				return i
			end
		end
	end
	return Inventory.fistSlot(view) or 1
end

local function refreshCentre()
	local entry = view[hovered]
	local def = if entry ~= nil then Items.list[entry.id] else nil
	nameLabel.Text = if def ~= nil then def.name else "Fists"
	lineLabel.Text = if def ~= nil then def.lines[1] else "Empty hands"
	countLabel.Text = `<font color="#429cff">&lt;</font>  {hovered} / {SEGMENTS}  <font color="#429cff">&gt;</font>`
end

-- Icons, counts and the arc of the segment in use.
local function refresh()
	view = InventoryStore.view()
	local current = currentSegment()
	local fist = Inventory.fistSlot(view)
	for i, segment in segments do
		local entry = view[i]
		local def = if entry ~= nil then Items.list[entry.id] else nil
		if entry ~= nil and def ~= nil then
			ItemPicture.set(segment.icon, entry.id)
			segment.icon.ImageTransparency = 0
			if def.kind == "weapon" then
				local tool = InventoryStore.tool(entry.id)
				local mag = if tool then (tool:GetAttribute("Mag") :: number?) or 0 else 0
				local total = if tool then (tool:GetAttribute("Total") :: number?) or 0 else 0
				segment.ammo.Text = `{math.max(0, total - mag)} / {mag}`
			else
				segment.ammo.Text = `x{entry.n}`
			end
		elseif i == fist then
			ItemPicture.set(segment.icon, "fist")
			segment.icon.ImageTransparency = 0.25
			segment.ammo.Text = ""
		else
			ItemPicture.set(segment.icon, nil)
			segment.ammo.Text = ""
		end
		segment.arc.Visible = i == current
	end
	armorLabel.Text = tostring(math.ceil(Armor.total(player)))
	refreshCentre()
end

local function hover(i: number)
	if i ~= hovered then
		hovered = i
		refreshCentre()
	end
end

local function panelShown(): boolean
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, name in PANEL_GUIS do
		local screen = if playerGui then playerGui:FindFirstChild(name) else nil
		for _, child in if screen then screen:GetChildren() else {} do
			if child:IsA("Frame") and child.Visible then
				return true
			end
		end
	end
	return false
end

-- On foot, able, and nothing else on screen that wants the keys.
local function allowed(): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return false
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return false
	end
	return not Modal.any("Wheel") and not InventoryStore.typing() and not panelShown()
end

-- Puts what lies in a segment to use: weapon in hand, consumable used, nothing = bare hands.
local function choose(i: number)
	local entry = view[i]
	local _, held = InventoryStore.held()
	if entry == nil then
		if held ~= nil then
			Net.fireServer("InvEquip", 0)
		end
	elseif Items.list[entry.id].kind == "weapon" then
		if held ~= entry.id then
			Net.fireServer("InvEquip", i)
		end
	elseif entry.at ~= nil and held ~= entry.id then
		InventoryStore.use(entry.at)
	end
end

local function readPointer()
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	pointer = if pad or touchMode then nil else UserInputService:GetMouseLocation()
end

-- Sizes the canvas and its text for the screen as it is now.
local function layout(viewport: Vector2)
	scale = PanelMath.scale(math.min(viewport.X, viewport.Y), RING)
	rootScale.Scale = scale
	gui.CanvasSize = Vector2.new(CANVAS, CANVAS) * scale
	nameLabel.TextSize = PanelMath.text(32, scale)
	countLabel.TextSize = PanelMath.text(24, scale)
	lineLabel.TextSize = PanelMath.text(16, scale)
	armorLabel.TextSize = PanelMath.text(20, scale)
	for _, segment in segments do
		segment.ammo.TextSize = PanelMath.text(20, scale)
	end
end

-- One frame of the wheel. Also called by tests, where no frames are drawn.
function WheelController:Step(dt: number)
	local camera = Workspace.CurrentCamera
	if state == "closed" or camera == nil then
		return
	end
	local viewport = viewportOf(camera)
	local t = os.clock() - since
	if state == "closing" and t >= PanelMath.closeSeconds() then
		state = "closed"
		gui.Enabled = false
		part.Parent = nil
		blur.Enabled = false
		blur.Size = 0
		return
	end
	if state == "open" and not allowed() then
		WheelController:Close(false)
		return
	end

	-- Lean toward the pointer (or the stick).
	local nx, ny = 0, 0
	local half = math.min(viewport.X, viewport.Y) / 2
	local push = if state == "open" then stick:GetState() else nil
	local stickOn = typeof(push) == "Vector2" and push.Magnitude > STICK_DEAD
	if state == "open" then
		readPointer()
		if stickOn then
			nx, ny = (push :: Vector2).X, -(push :: Vector2).Y
		elseif pointer ~= nil then
			nx, ny = (pointer.X - viewport.X / 2) / half, (pointer.Y - viewport.Y / 2) / half
		elseif touchMode then
			nx, ny = PanelMath.segmentDir(hovered)
			nx, ny = nx * 0.6, ny * 0.6
		end
	end
	local wantPitch, wantYaw = PanelMath.tilt(nx, ny, PanelMath.MAX_TILT)
	pitch, pitchVel = CameraFeel.spring(pitch, pitchVel, wantPitch, dt, TILT_SETTLE)
	yaw, yawVel = CameraFeel.spring(yaw, yawVel, wantYaw, dt, TILT_SETTLE)
	local studs = CANVAS * scale * PanelMath.studsPerPixel(DISTANCE, camera.FieldOfView, viewport.Y)
	part.Size = Vector3.new(studs, studs, 0.05)
	part.CFrame = camera.CFrame * CFrame.new(0, 0, -DISTANCE) * CFrame.Angles(pitch, yaw, 0)

	-- What is pointed at. A number key holds until the mouse moves.
	if state == "open" then
		if stickOn then
			hover(PanelMath.segment((push :: Vector2).X, -(push :: Vector2).Y, 0) or hovered)
		elseif pointer ~= nil then
			if manual ~= nil and (pointer - manual).Magnitude > MOUSE_WAKE then
				manual = nil
			end
			if manual == nil then
				local picked = WheelController:SegmentAt(pointer)
				hover(picked or hovered)
			end
		end
	end

	for i, segment in segments do
		local on = state == "open" and i == hovered
		segment.hover = CameraFeel.damp(segment.hover, if on then 1 else 0, dt, HOVER_TAU)
		local h = segment.hover
		local pop = if state == "open" then PanelMath.popIn(i, t) else PanelMath.popOut(i, t)
		local size = pop * (1 + HOVER_SCALE * h)
		local dx, dy = PanelMath.segmentDir(i)
		-- The frame scales about the wheel's centre; the offset keeps the segment growing about its own middle.
		local out = MID * (1 - size) + HOVER_PUSH * h
		segment.scale.Scale = math.max(size, 0.001)
		segment.root.Position = UDim2.fromOffset(CENTRE + dx * out, CENTRE + dy * out)
		segment.root.Visible = pop > 0.01
		segment.root.ZIndex = if on then 3 else 1
		segment.fill.Visible = h > 0.01
		-- The wedge runs from 0.25 (inner edge) to 0.02 (outer edge) down the image.
		segment.wipe.Offset = Vector2.new(0, 0.26 - 0.25 * h - 0.5)
	end
	local shown = if state == "open"
		then math.clamp(t / 0.12, 0, 1)
		else math.clamp(1 - t / PanelMath.closeSeconds(), 0, 1)
	for _, label in { nameLabel, countLabel, lineLabel, armorLabel } do
		label.TextTransparency = 1 - shown
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 1 - shown
		end
	end
	badge.Visible = shown > 0.5
	blur.Size = BLUR * shown
end

-- The segment under a viewport position on the leaning wheel; nil in the middle.
function WheelController:SegmentAt(at: Vector2): number?
	local camera = Workspace.CurrentCamera
	local direction = PanelMath.viewRay(camera.CFrame, camera.FieldOfView, viewportOf(camera), at)
	local hit =
		PanelMath.toCanvas(part.CFrame, part.Size, Vector2.new(CANVAS, CANVAS), camera.CFrame.Position, direction)
	return if hit ~= nil then PanelMath.segment(hit.X - CENTRE, hit.Y - CENTRE, DEAD) else nil
end

function WheelController:IsOpen(): boolean
	return state == "open"
end

function WheelController:Open(byTouch: boolean?): boolean
	local camera = Workspace.CurrentCamera
	if state == "open" or camera == nil or not allowed() then
		return false
	end
	state = "open"
	since = os.clock()
	touchMode = byTouch == true
	manual = nil
	pitch, pitchVel, yaw, yawVel = 0, 0, 0, 0
	layout(viewportOf(camera))
	view = InventoryStore.view()
	hovered = currentSegment()
	refresh()
	for _, segment in segments do
		segment.hover = 0
	end
	part.Parent = camera
	gui.Enabled = true
	blur.Enabled = true
	openContext.Enabled = true
	catcher.Visible = touchMode
	Modal.set("Wheel", true, true)
	WheelController:Step(0)
	return true
end

-- Shuts the wheel; pick: put the hovered segment to use.
function WheelController:Close(pick: boolean)
	if state ~= "open" then
		return
	end
	state = "closing"
	since = os.clock()
	openContext.Enabled = false
	catcher.Visible = false
	Modal.set("Wheel", false)
	if pick then
		choose(hovered)
	end
end

-- A number key: on the open wheel it moves the hover, otherwise it acts at once.
function WheelController:Pick(i: number)
	if state == "open" then
		manual = UserInputService:GetMouseLocation()
		hover(i)
		return
	end
	if not allowed() then
		return
	end
	view = InventoryStore.view()
	local entry = view[i]
	local _, held = InventoryStore.held()
	if entry ~= nil and entry.id == held then
		Net.fireServer("InvEquip", 0)
	elseif entry ~= nil then
		choose(i)
	end
end

-- Puts the weapon away, or takes the last one out again.
local lastHeld: string? = nil
function WheelController:Holster()
	if not allowed() then
		return
	end
	local _, held = InventoryStore.held()
	if held ~= nil then
		lastHeld = held
		Net.fireServer("InvEquip", 0)
		return
	end
	view = InventoryStore.view()
	local first: number? = nil
	for i = 1, SEGMENTS do
		local entry = view[i]
		if entry ~= nil and Items.list[entry.id].kind == "weapon" then
			first = first or i
			if entry.id == lastHeld then
				first = i
				break
			end
		end
	end
	if first ~= nil then
		choose(first)
	end
end

local function newContext(name: string, priority: number, sink: boolean, enabled: boolean): InputContext
	local context = Instance.new("InputContext")
	context.Name = name
	context.Priority = priority
	context.Sink = sink
	context.Enabled = enabled
	context.Parent = player
	return context
end

local function newAction(
	context: InputContext,
	name: string,
	kind: Enum.InputActionType,
	keys: { Enum.KeyCode }
): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = kind
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

local function buildInput()
	local keys = newContext("ItemWheel", 600, false, true)
	local hold = newAction(keys, "Hold", Enum.InputActionType.Bool, { Enum.KeyCode.Tab, Enum.KeyCode.ButtonL1 })
	local pressedAt: number? = nil
	hold.Pressed:Connect(function()
		local at = os.clock()
		pressedAt = at
		task.delay(HOLD_SECONDS, function()
			if pressedAt == at then
				WheelController:Open(false)
			end
		end)
	end)
	hold.Released:Connect(function()
		local at = pressedAt
		pressedAt = nil
		if at == nil or touchMode then
			return
		end
		if state == "open" then
			WheelController:Close(true)
		elseif os.clock() - at < HOLD_SECONDS + 0.05 then
			WheelController:Holster()
		end
	end)
	local digits = {
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
		Enum.KeyCode.Seven,
		Enum.KeyCode.Eight,
	}
	for i, key in digits do
		newAction(keys, `Slot{i}`, Enum.InputActionType.Bool, { key }).Pressed:Connect(function()
			WheelController:Pick(i)
		end)
	end

	-- While open the right stick points instead of turning the camera, and the mouse wheel steps round the ring.
	openContext = newContext("ItemWheelOpen", 2000, true, false)
	stick = newAction(openContext, "Point", Enum.InputActionType.Direction2D, { Enum.KeyCode.Thumbstick2 })
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if state == "open" and input.UserInputType == Enum.UserInputType.MouseWheel and input.Position.Z ~= 0 then
			manual = UserInputService:GetMouseLocation()
			hover((hovered - 1 + (if input.Position.Z > 0 then -1 else 1)) % SEGMENTS + 1)
		end
	end)
end

local function buildTouch()
	touchGui = Instance.new("ScreenGui")
	touchGui.Name = "WheelTouch"
	touchGui.ResetOnSpawn = false
	touchGui.DisplayOrder = 3
	local button = Instance.new("ImageButton")
	button.Name = "OpenWheel"
	button.Position = UDim2.fromOffset(16, 150)
	button.Size = UDim2.fromOffset(52, 52)
	button.BackgroundColor3 = Color3.fromRGB(60, 64, 74)
	button.BackgroundTransparency = 0.25
	button.ResampleMode = Enum.ResamplerMode.Pixelated
	Art.set(button, Art.items.fist)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	button.Parent = touchGui
	button.Activated:Connect(function()
		WheelController:Open(true)
	end)

	local cover = Instance.new("ScreenGui")
	cover.Name = "WheelCover"
	cover.ResetOnSpawn = false
	cover.ScreenInsets = Enum.ScreenInsets.None
	cover.DisplayOrder = 20
	catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.BackgroundTransparency = 1
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.Visible = false
	catcher.Selectable = false
	catcher.Parent = cover
	-- Tap a segment to take it, anywhere else to leave.
	catcher.Activated:Connect(function(input: InputObject)
		local at = Vector2.new(input.Position.X, input.Position.Y) - catcher.AbsolutePosition
		local picked = WheelController:SegmentAt(at)
		if picked ~= nil then
			hover(picked)
		end
		WheelController:Close(picked ~= nil)
	end)

	local function show()
		touchGui.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not Modal.any()
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show)
	Modal.changed:Connect(show)
	show()
	local playerGui = player:WaitForChild("PlayerGui")
	touchGui.Parent = playerGui
	cover.Parent = playerGui
end

-- The CoreGui may not take calls in the first moments of a session.
local function hideCoreGui()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
end

function WheelController:Start()
	buildWheel()
	buildInput()
	buildTouch()
	task.spawn(hideCoreGui)
	Net.onClientEvent("InvSync", InventoryStore.set)
	InventoryStore.changed:Connect(function()
		if state == "open" then
			refresh()
		end
	end)
	for _, attribute in Armor.ATTRIBUTE do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if state == "open" then
				refresh()
			end
		end)
	end
	RunService:BindToRenderStep("ItemWheel", Enum.RenderPriority.Camera.Value + 50, function(dt)
		WheelController:Step(dt)
	end)
end

return WheelController
