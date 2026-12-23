--!strict
-- Building blocks of a quick-time event's picture. A Scene is a 1000 x 600 stage in the middle of the screen, in its own
-- pixels; everything is placed on it by its centre. It also flies the sparks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local QteArt = require(ReplicatedStorage.Shared.Config.QteArt)

local Kit = {}
Kit.W, Kit.H = 1000, 600
Kit.WHITE = Color3.fromRGB(246, 246, 242)
Kit.INK = Color3.fromRGB(18, 20, 26)
Kit.GREY = Color3.fromRGB(150, 154, 162)
Kit.GOLD = Color3.fromRGB(255, 205, 84)
Kit.GREEN = Color3.fromRGB(104, 232, 128)
Kit.RED = Color3.fromRGB(255, 84, 74)
Kit.CYAN = Color3.fromRGB(150, 226, 255)

-- Buttons shown on a gamepad.
local PAD: { [string]: Enum.KeyCode } = {
	E = Enum.KeyCode.ButtonX,
	F = Enum.KeyCode.ButtonY,
	Q = Enum.KeyCode.ButtonB,
	R = Enum.KeyCode.ButtonA,
	W = Enum.KeyCode.DPadUp,
	A = Enum.KeyCode.DPadLeft,
	S = Enum.KeyCode.DPadDown,
	D = Enum.KeyCode.DPadRight,
	["1"] = Enum.KeyCode.ButtonX,
	["2"] = Enum.KeyCode.ButtonY,
	["3"] = Enum.KeyCode.ButtonB,
	["4"] = Enum.KeyCode.ButtonA,
}
Kit.arrows = { W = "\u{2191}", A = "\u{2190}", S = "\u{2193}", D = "\u{2192}" }

export type Handlers = { press: (key: string) -> (), release: (key: string) -> (), cancel: () -> () }
type Spark = { f: Frame, x: number, y: number, vx: number, vy: number, born: number, life: number, spin: number }
export type Scene = {
	group: CanvasGroup,
	root: Frame,
	handlers: Handlers,
	theme: QteArt.Theme,
	pick: number, -- which of the theme's loot
	sparks: { Spark },
	last: number,
}
type Opts = { parent: Instance?, z: number?, rot: number?, color: Color3?, clear: number?, h: number? }

function Kit.touching(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

function Kit.new(class: string, props: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class) :: any
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end
local new = Kit.new

function Kit.tween(
	object: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local t = TweenService:Create(
		object,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

function Kit.scene(
	gui: Instance,
	name: string,
	scale: number,
	handlers: Handlers,
	theme: QteArt.Theme,
	pick: number
): Scene
	local group = new("CanvasGroup", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 5,
	}, gui)
	local root = new("Frame", {
		Name = "Scene",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -46),
		Size = UDim2.fromOffset(Kit.W, Kit.H),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, group)
	new("UIScale", { Scale = scale }, root)
	return {
		group = group,
		root = root,
		handlers = handlers,
		theme = theme,
		pick = pick,
		sparks = {},
		last = os.clock(),
	}
end

function Kit.at(x: number, y: number): UDim2
	return UDim2.fromOffset(x, y)
end

function Kit.box(s: Scene, x: number, y: number, w: number, h: number, color: Color3, radius: number?, o: Opts?): Frame
	local opts: Opts = o or {}
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Kit.at(x, y),
		Size = Kit.at(w, h),
		BackgroundColor3 = color,
		BackgroundTransparency = opts.clear or 0,
		BorderSizePixel = 0,
		Rotation = opts.rot or 0,
		ZIndex = opts.z or 1,
	}, opts.parent or s.root)
	if radius then
		new("UICorner", { CornerRadius = UDim.new(0, radius) }, f)
	end
	return f
end

-- A picture `w` wide.
function Kit.image(s: Scene, name: string, x: number, y: number, w: number, o: Opts?): ImageLabel
	local opts: Opts = o or {}
	local pic = QteArt.pictures[name]
	return new("ImageLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Kit.at(x, y),
		Size = Kit.at(w, opts.h or w * pic.h / pic.w),
		BackgroundTransparency = 1,
		Image = pic.image,
		ImageColor3 = opts.color or Color3.new(1, 1, 1),
		ImageTransparency = opts.clear or 0,
		Rotation = opts.rot or 0,
		ZIndex = opts.z or 1,
	}, opts.parent or s.root)
end

-- A soft light.
function Kit.glow(s: Scene, x: number, y: number, w: number, color: Color3, o: Opts?): ImageLabel
	local opts: Opts = o or {}
	return new("ImageLabel", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Kit.at(x, y),
		Size = Kit.at(w, opts.h or w),
		BackgroundTransparency = 1,
		Image = Art.glow,
		ImageColor3 = color,
		ImageTransparency = opts.clear or 0,
		ZIndex = opts.z or 1,
	}, opts.parent or s.root)
end

function Kit.circle(s: Scene, x: number, y: number, size: number, color: Color3, thick: boolean, o: Opts?): ImageLabel
	local opts: Opts = o or {}
	return new("ImageLabel", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Kit.at(x, y),
		Size = Kit.at(size, size),
		BackgroundTransparency = 1,
		Image = if thick then Art.ringThick else Art.ringThin,
		ImageColor3 = color,
		ImageTransparency = opts.clear or 0,
		ZIndex = opts.z or 1,
	}, opts.parent or s.root)
end

function Kit.words(
	s: Scene,
	x: number,
	y: number,
	w: number,
	h: number,
	text: string,
	size: number,
	color: Color3,
	o: any?
): TextLabel
	local opts = o or {}
	return new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = Kit.at(x, y),
		Size = Kit.at(w, h),
		BackgroundTransparency = 1,
		Font = opts.font or Enum.Font.GothamBlack,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		TextTransparency = opts.clear or 0,
		TextXAlignment = opts.align or Enum.TextXAlignment.Center,
		ZIndex = opts.z or 1,
	}, opts.parent or s.root)
end

function Kit.shade(f: GuiObject, from: Color3, to: Color3, turn: number?)
	new("UIGradient", { Color = ColorSequence.new(from, to), Rotation = turn or 90 }, f)
end

-- A key you can feel: a white cap on its dark well. set(color) tints it, down(true) presses it, pop() makes it jump.
export type Cap = { frame: Frame, set: (color: Color3) -> (), down: (boolean) -> (), pop: () -> () }
function Kit.cap(s: Scene, key: string, x: number, y: number, size: number?, z: number?, parent: Instance?): Cap
	local side = size or 60
	local well = Kit.box(s, x, y, side + 8, side + 12, Kit.INK, side * 0.24, { z = z or 6, parent = parent })
	new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.8, Thickness = 1.5 }, well)
	local zoom = new("UIScale", {}, well)
	local skirt = Kit.box(s, 0, 0, side, side, Kit.GREY, side * 0.2, { parent = well })
	skirt.Position = UDim2.new(0.5, 0, 0.5, 4)
	local face = Kit.box(s, 0, 0, side, side, Kit.WHITE, side * 0.2, { parent = well, z = 2 })
	face.Position = UDim2.new(0.5, 0, 0.5, -3)
	Kit.shade(face, Color3.new(1, 1, 1), Color3.fromRGB(206, 208, 214))
	local image = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and PAD[key]
		then UserInputService:GetImageForKeyCode(PAD[key])
		else ""
	if image ~= "" then
		new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.84, 0.84),
			BackgroundTransparency = 1,
			Image = image,
			ImageColor3 = Kit.INK,
		}, face)
	else
		local tap = Kit.touching() and tonumber(key) == nil and Kit.arrows[key] == nil
		local text = if tap then "TAP" elseif Kit.touching() and Kit.arrows[key] then Kit.arrows[key] else key
		local label =
			Kit.words(s, 0, 0, side, side, text, if tap then side * 0.3 else side * 0.56, Kit.INK, { parent = face })
		label.Position = UDim2.fromScale(0.5, 0.5)
	end
	local pressed = false
	return {
		frame = well,
		set = function(color: Color3)
			face.BackgroundColor3 = color
			skirt.BackgroundColor3 = color:Lerp(Color3.new(), 0.45)
		end,
		down = function(on: boolean)
			if on ~= pressed then
				pressed = on
				face.Position = UDim2.new(0.5, 0, 0.5, if on then 3 else -3)
			end
		end,
		pop = function()
			zoom.Scale = 1.22
			Kit.tween(zoom, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		end,
	}
end

-- An invisible button that reports a key going down and up. Sizes in the scene, or of the whole screen.
function Kit.button(s: Scene, parent: Instance, at: UDim2, size: UDim2, key: string, order: number): TextButton
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = size,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = order,
	}, parent)
	local function mine(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	b.InputBegan:Connect(function(input: InputObject)
		if mine(input) then
			s.handlers.press(key)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if mine(input) then
			s.handlers.release(key)
		end
	end)
	return b
end

-- Touch: the whole screen is the button, or its two halves are A and D.
function Kit.touchArea(s: Scene, halves: boolean)
	if not Kit.touching() then
		return
	end
	if halves then
		Kit.button(s, s.group, UDim2.fromScale(0.25, 0.5), UDim2.fromScale(0.5, 1), "A", 0)
		Kit.button(s, s.group, UDim2.fromScale(0.75, 0.5), UDim2.fromScale(0.5, 1), "D", 0)
	else
		Kit.button(s, s.group, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), "E", 0)
	end
end

-- A dark glass bar with a lit part. set(0..1, color?).
function Kit.meter(
	s: Scene,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	z: number?
): (number, Color3?) -> ()
	local track = Kit.box(s, x, y, w, h, Kit.INK, h / 2, { z = z, clear = 0.15 })
	new("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.82, Thickness = 1 }, track)
	local fill = new("Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(0, 0, 1, -4),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, track)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	Kit.shade(fill, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	return function(k: number, tint: Color3?)
		k = math.clamp(k, 0, 1)
		fill.Visible = k > 0.004
		fill.Size = UDim2.new(k, -4 * k, 1, -4)
		if tint then
			fill.BackgroundColor3 = tint
		end
	end
end

-- n little bars on an arc, from a0 to a1 degrees clockwise from the top.
function Kit.arc(
	s: Scene,
	x: number,
	y: number,
	r: number,
	n: number,
	a0: number,
	a1: number,
	long: number,
	wide: number,
	color: Color3,
	o: Opts?
): { Frame }
	local list = {}
	local closed = math.abs(a1 - a0) >= 359
	for i = 1, n do
		local a = a0 + (a1 - a0) * (i - 1) / (if closed then n else n - 1)
		local c = math.rad(a)
		local opts: any = table.clone((o or {}) :: any)
		opts.rot = a
		list[i] = Kit.box(s, x + math.sin(c) * r, y - math.cos(c) * r, wide, long, color, wide / 2, opts)
	end
	return list
end

-- A burst of sparks. power = pixels a second.
function Kit.spark(s: Scene, x: number, y: number, n: number, color: Color3, power: number, z: number?)
	for _ = 1, n do
		if #s.sparks > 90 then
			return
		end
		local a = math.random() * math.pi * 2
		local v = power * (0.35 + math.random() * 0.85)
		local size = 3 + math.random() * 6
		table.insert(s.sparks, {
			f = Kit.box(
				s,
				x,
				y,
				size,
				size,
				color:Lerp(Color3.new(1, 1, 1), math.random() * 0.6),
				nil,
				{ z = z or 9, rot = math.random(0, 90) }
			),
			x = x,
			y = y,
			vx = math.cos(a) * v,
			vy = math.sin(a) * v - power * 0.35,
			born = os.clock(),
			life = 0.3 + math.random() * 0.4,
			spin = math.random(-500, 500),
		})
	end
end

function Kit.update(s: Scene)
	local t = os.clock()
	local dt = math.min(0.05, t - s.last)
	s.last = t
	for i = #s.sparks, 1, -1 do
		local p = s.sparks[i]
		local k = (t - p.born) / p.life
		if k >= 1 then
			p.f:Destroy()
			s.sparks[i] = s.sparks[#s.sparks]
			s.sparks[#s.sparks] = nil
			continue
		end
		p.vy += 900 * dt
		p.x += p.vx * dt
		p.y += p.vy * dt
		p.f.Position = Kit.at(p.x, p.y)
		p.f.Rotation += p.spin * dt
		p.f.BackgroundTransparency = k * k
	end
end

-- Moves something along a curve into the bag (or wherever).
function Kit.fly(object: GuiObject, x: number, y: number, size: number, seconds: number, spin: number?)
	Kit.tween(
		object,
		seconds,
		{ Position = Kit.at(x, y), Size = Kit.at(size, size), Rotation = object.Rotation + (spin or 25) },
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.In
	)
end

function Kit.preload()
	local list = {}
	for _, pic in QteArt.pictures do
		local label = Instance.new("ImageLabel")
		label.Image = pic.image
		table.insert(list, label)
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(list :: { Instance })
	end)
	for _, label in list do
		label:Destroy()
	end
end

return Kit
