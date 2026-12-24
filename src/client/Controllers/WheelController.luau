--!strict
-- WheelController: the item wheel. Hold Tab (gamepad L1, or the round touch button), point at a segment, let go: the
-- weapon goes into the hands (a quick tap puts the weapon away, or takes the last one out again). Details: the
-- weapon goes into the hands, a consumable is used once, an empty segment means bare hands. The mouse wheel and 1 to 8
-- pick as well; 1 to 8 also work with the wheel shut (the weapon already in the hands is put away).
--   Press and hold a filled segment (left mouse button or a finger) to pick its item up: let go over another segment to
-- move or swap it, outside the ring to drop it, anywhere else to put it back. Police kit guns stay where they are.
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
local Interface = require(Shared.Config.Sounds.Interface)
local Items = require(Shared.Config.Items)
local Armor = require(Shared.Logic.Armor)
local CameraFeel = require(Shared.Logic.CameraFeel)
local Inventory = require(Shared.Logic.Inventory)
local PanelMath = require(Shared.Logic.PanelMath)
local Net = require(Shared.Net.Net)
local InventoryStore = require(Shared.Util.InventoryStore)
local ItemPicture = require(Shared.Util.ItemPicture)
local Modal = require(Shared.Util.Modal)
local Sfx = require(Shared.Util.Sfx)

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
local INNER = RING * 0.25 -- the ring's edges, for picking up and letting go (the outer one with some room to spare)
local OUTER = RING / 2 * 1.08
local DRAG_SECONDS = 0.15 -- a press this long picks the item up...
local DRAG_SECONDS_TOUCH = 0.25 -- ...a finger's a little longer, or slow taps would count
local DRAG_PIXELS = 8 -- ...and so does moving this far
local BASE_CLEAR = 0.42 -- transparency of a segment, and of one whose item is being dragged
local DIM_CLEAR = 0.72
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

-- The mouse button or a finger held down on a filled segment.
type Press = {
	i: number, -- the segment, and what lies in it
	id: string,
	slot: string,
	from: Vector2, -- viewport pixels: where it began and where it is now
	to: Vector2,
	since: number,
	finger: InputObject?, -- nil = the mouse
	dragging: boolean,
	target: number?, -- the segment it would go to
	outside: boolean,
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
local press: Press? = nil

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
local grabContext: InputContext
local stick: InputAction
local touchGui: ScreenGui
local catcher: TextButton
local ghost: ImageLabel -- the dragged item's picture, at the pointer
local dropLabel: TextLabel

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

	local base = image(root, Art.wheel.fill, GREY, BASE_CLEAR, rotation)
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

local function dim(segment: Segment, faded: boolean)
	local clear = if faded then DIM_CLEAR else 0
	segment.base.ImageTransparency = if faded then DIM_CLEAR else BASE_CLEAR
	segment.icon.ImageTransparency = clear
	local picture = segment.icon:FindFirstChildOfClass("ViewportFrame")
	if picture then
		picture.ImageTransparency = clear
	end
	segment.ammo.TextTransparency = clear
	local stroke = segment.ammo:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = clear
	end
end

-- Forgets the press; a dragged item is back in its segment.
local function stopPress()
	local p = press
	press = nil
	if p ~= nil and p.dragging then
		ghost.Visible = false
		dim(segments[p.i], false)
	end
end

-- Icons, counts and the arc of the segment in use.
local function refresh()
	view = InventoryStore.view()
	local pressed = press
	if pressed ~= nil then
		local entry = view[pressed.i]
		if entry == nil or entry.id ~= pressed.id or entry.at ~= pressed.slot then
			stopPress() -- the server took it from under the pointer
			pressed = nil
		end
	end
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
	if pressed ~= nil and pressed.dragging then
		dim(segments[pressed.i], true)
	end
	armorLabel.Text = tostring(math.ceil(Armor.total(player)))
	refreshCentre()
end

local ticked = 0 -- when the last segment ticked
local function hover(i: number)
	if i ~= hovered then
		if state == "open" and os.clock() - ticked >= 0.05 then
			ticked = os.clock()
			Sfx.flat(Interface.wheelTick)
		end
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
	-- These two are drawn on the screen itself, in pixels.
	ghost.Size = UDim2.fromOffset(ICON * scale, ICON * scale)
	dropLabel.TextSize = PanelMath.text(24, scale) * scale
end

-- A viewport position on the leaning wheel, measured from its centre in design units.
local function fromCentre(at: Vector2): Vector2?
	local camera = Workspace.CurrentCamera
	local direction = PanelMath.viewRay(camera.CFrame, camera.FieldOfView, viewportOf(camera), at)
	local hit =
		PanelMath.toCanvas(part.CFrame, part.Size, Vector2.new(CANVAS, CANVAS), camera.CFrame.Position, direction)
	return if hit ~= nil then hit - Vector2.new(CENTRE, CENTRE) else nil
end

-- The slot behind a segment. On duty only the player's own supplies have one: the kit does not move, and an empty
-- segment may hide a gun that was put aside.
local function slotOf(i: number): string?
	local entry = view[i]
	if entry ~= nil then
		return entry.at
	end
	return if player:GetAttribute("Police") == true then nil else `w{i}`
end

-- Picks the item up once the press is long or far enough, then keeps its picture at the pointer.
local function carry(p: Press)
	if not p.dragging then
		local wait = if p.finger ~= nil then DRAG_SECONDS_TOUCH else DRAG_SECONDS
		if os.clock() - p.since < wait and (p.to - p.from).Magnitude < DRAG_PIXELS then
			return
		end
		p.dragging = true
		Sfx.flat(Interface.pickUp)
		manual = nil
		hover(p.i)
		dim(segments[p.i], true)
		ItemPicture.set(ghost, p.id)
		ghost.Visible = true
	end
	local at = fromCentre(p.to)
	local reach = if at ~= nil then at.Magnitude else 0
	p.outside = reach > OUTER
	p.target = nil
	if at ~= nil and not p.outside then
		local i = PanelMath.segment(at.X, at.Y, INNER)
		p.target = if i ~= nil and slotOf(i) ~= nil then i else nil
	end
	ghost.Position = UDim2.fromOffset(p.to.X, p.to.Y)
	dropLabel.Visible = p.outside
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

	-- What is pointed at. A number key holds until the mouse moves. While an item is dragged the middle keeps its name.
	local pressed = press
	if pressed ~= nil then
		if pressed.finger == nil and pointer ~= nil then
			pressed.to = pointer
		end
		carry(pressed)
	end
	local dragged = if pressed ~= nil and pressed.dragging then pressed else nil
	if state == "open" and dragged == nil then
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
		local lit = if dragged ~= nil then dragged.target else hovered
		local on = state == "open" and i == lit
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
	local from = fromCentre(at)
	return if from ~= nil then PanelMath.segment(from.X, from.Y, DEAD) else nil
end

-- The mouse button or a finger goes down on the open wheel. Only something of the player's own can be picked up.
function WheelController:Press(at: Vector2, finger: InputObject?)
	if state ~= "open" or (finger ~= nil and press ~= nil) then
		return -- a second finger changes nothing
	end
	stopPress()
	local from = fromCentre(at)
	if from == nil or from.Magnitude > OUTER then
		return
	end
	local i = PanelMath.segment(from.X, from.Y, INNER)
	local entry = if i ~= nil then view[i] else nil
	if i == nil or entry == nil or entry.at == nil then
		return
	end
	press = {
		i = i,
		id = entry.id,
		slot = entry.at,
		from = at,
		to = at,
		since = os.clock(),
		finger = finger,
		dragging = false,
		target = nil,
		outside = false,
	}
end

-- It comes up again: a dragged item moves, drops or goes back.
function WheelController:Release(at: Vector2)
	local p = press
	if p == nil then
		return
	end
	p.to = at
	carry(p)
	stopPress()
	if not p.dragging then
		return
	end
	Sfx.flat(if p.outside then Interface.drop else Interface.putDown)
	if p.outside then
		InventoryStore.drop(p.slot)
	elseif p.target ~= nil and p.target ~= p.i then
		local to = slotOf(p.target)
		if to ~= nil then
			hover(p.target)
			InventoryStore.move(p.slot, to, 0)
		end
	end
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
	Sfx.flat(Interface.wheelOpen)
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
	grabContext.Enabled = not touchMode
	catcher.Visible = touchMode
	Modal.set("Wheel", true, true)
	WheelController:Step(0)
	return true
end

-- Shuts the wheel; pick: put the hovered segment to use. An item still being dragged only goes back.
function WheelController:Close(pick: boolean)
	if state ~= "open" then
		return
	end
	local dragging = press ~= nil and press.dragging
	stopPress()
	state = "closing"
	since = os.clock()
	Sfx.flat(Interface.wheelClose)
	openContext.Enabled = false
	grabContext.Enabled = false
	catcher.Visible = false
	Modal.set("Wheel", false)
	if pick and not dragging then
		choose(hovered)
	end
end

-- A number key: on the open wheel it moves the hover, otherwise it acts at once.
function WheelController:Pick(i: number)
	if state == "open" then
		if press == nil then
			manual = UserInputService:GetMouseLocation()
			hover(i)
		end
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
		if state ~= "open" or press ~= nil then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel and input.Position.Z ~= 0 then
			manual = UserInputService:GetMouseLocation()
			hover((hovered - 1 + (if input.Position.Z > 0 then -1 else 1)) % SEGMENTS + 1)
		end
	end)

	-- The left button drags. Goes ahead of a grenade in the hand, which sinks the click, but does not sink it itself:
	-- whoever saw the button go down must see it come up.
	grabContext = newContext("ItemWheelGrab", 2000, false, false)
	local grab = newAction(grabContext, "Grab", Enum.InputActionType.Bool, { Enum.KeyCode.MouseLeftButton })
	grab.Pressed:Connect(function()
		WheelController:Press(UserInputService:GetMouseLocation())
	end)
	grab.Released:Connect(function()
		WheelController:Release(UserInputService:GetMouseLocation())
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
	ghost = image(cover, "", Color3.new(1, 1, 1), 0, 0)
	ghost.Name = "Dragged"
	ghost.ResampleMode = Enum.ResamplerMode.Pixelated
	ghost.ZIndex = 2
	ghost.Visible = false
	dropLabel = words(ghost, "Drop", 0, 0, 120, 30)
	dropLabel.Position = UDim2.new(0.5, 0, 1, 8)
	dropLabel.Text = "Drop"

	local function at(input: InputObject): Vector2
		return Vector2.new(input.Position.X, input.Position.Y) - catcher.AbsolutePosition
	end
	-- Hold a segment to drag it. The end of a drag is no tap, whichever of the two events comes first.
	local dragged = false
	catcher.InputBegan:Connect(function(input: InputObject)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if press == nil and (touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragged = false
		end
		if touch then
			WheelController:Press(at(input), input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local p = press
		if p ~= nil and p.finger == input then
			p.to = at(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local p = press
		if p == nil or p.finger ~= input then
			return
		end
		if input.UserInputState == Enum.UserInputState.Cancel then
			stopPress()
		else
			WheelController:Release(at(input))
		end
		dragged = p.dragging
	end)
	-- Tap a segment to take it, anywhere else to leave.
	catcher.Activated:Connect(function(input: InputObject)
		if dragged or (press ~= nil and press.dragging) then
			return
		end
		local picked = WheelController:SegmentAt(at(input))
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
