--!strict
-- What a quick-time event looks like: key caps, tracks, rings, dials and wires over the darkened game. It only draws a
-- Logic/Qte run; QteController owns the run. Touch buttons (and the wires, for the mouse) report through Handlers.
-- Each stage gets a CanvasGroup that fades in and out; `draw` moves it every frame, `mark` colours a hit or a miss.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local Qte = require(ReplicatedStorage.Shared.Logic.Qte)

local WHITE = Color3.fromRGB(246, 246, 242)
local INK = Color3.fromRGB(24, 26, 32)
local TRACK = Color3.fromRGB(26, 28, 34)
local GREY = Color3.fromRGB(150, 154, 162)
local GOLD = Color3.fromRGB(255, 205, 84)
local GREEN = Color3.fromRGB(104, 222, 120)
local RED = Color3.fromRGB(255, 92, 82)
local WIRES = {
	Color3.fromRGB(226, 66, 58),
	Color3.fromRGB(70, 146, 240),
	Color3.fromRGB(244, 202, 66),
	Color3.fromRGB(86, 204, 108),
}

local HINTS = {
	bar = "Stop it in the gold",
	pins = "Press as each pin meets the line",
	rings = "Press as each ring closes",
	mash = "Press fast",
	combo = "Enter the code",
	dial = "Hold to turn, let go on the gold mark",
	wires = "Watch, then cut in the same order",
	heat = "Hold, but stay out of the red",
	steady = "Keep it in the middle",
}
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
local ARROWS = { W = 0, D = 90, S = 180, A = 270 }

export type Handlers = { press: (key: string) -> (), release: (key: string) -> (), cancel: () -> () }
type StageView = {
	group: CanvasGroup,
	draw: (run: Qte.Run, s: any, t: number) -> (), -- s = nil until the stage begins; t in seconds of the event
	mark: (entry: Qte.Event) -> (),
	spot: (entry: Qte.Event) -> UDim2, -- where a word about it pops up
}

local QteView = {}

local gui: ScreenGui
local vignette: ImageLabel
local flash: Frame
local header: Frame
local titleLabel: TextLabel
local hintLabel: TextLabel
local leaveLabel: TextLabel
local leaveButton: TextButton
local handlers: Handlers
local current: StageView? = nil
local scale = 1
local session = 0

local function px(n: number): number
	return math.round(n * scale)
end

local function touching(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class) :: any
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function round(parent: Instance, radius: UDim)
	new("UICorner", { CornerRadius = radius }, parent)
end

local function box(parent: Instance, at: UDim2, size: UDim2, color: Color3, radius: number?): Frame
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = size,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, parent)
	if radius then
		round(f, UDim.new(0, px(radius)))
	end
	return f
end

local function disc(parent: Instance, at: UDim2, size: number, color: Color3, transparency: number): Frame
	local f = box(parent, at, UDim2.fromOffset(size, size), color)
	f.BackgroundTransparency = transparency
	round(f, UDim.new(0.5, 0))
	return f
end

local function words(parent: Instance, at: UDim2, size: UDim2, text: string, textSize: number, color: Color3): TextLabel
	return new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = size,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		Text = text,
		TextSize = Heist.textSize(textSize, scale),
		TextColor3 = color,
	}, parent)
end

-- A rounded white key cap. set(color) tints it; pop() makes it jump.
type Cap = { frame: Frame, set: (color: Color3) -> (), pop: () -> () }
local function cap(parent: Instance, key: string, at: UDim2, size: number?): Cap
	local side = math.max(px(size or 56), 30)
	local f = box(parent, at, UDim2.fromOffset(side, side), WHITE, 12)
	new("UIStroke", { Color = INK, Thickness = math.max(2, px(3)), Transparency = 0.35 }, f)
	local zoom = new("UIScale", {}, f)
	local image = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and PAD[key]
		then UserInputService:GetImageForKeyCode(PAD[key])
		else ""
	if image ~= "" then
		f.BackgroundColor3 = INK
		local icon = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = image }, f)
		return {
			frame = f,
			set = function(color: Color3)
				icon.ImageColor3 = color
			end,
			pop = function()
				zoom.Scale = 1.25
				TweenService:Create(zoom, TweenInfo.new(0.16), { Scale = 1 }):Play()
			end,
		}
	end
	local text = key
	if ARROWS[key] and touching() then
		text = "^"
	elseif touching() and tonumber(key) == nil then
		text = "TAP"
	end
	local label =
		words(f, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), text, if text == "TAP" then 15 else 26, INK)
	label.Rotation = if text == "^" then ARROWS[key] else 0
	return {
		frame = f,
		set = function(color: Color3)
			f.BackgroundColor3 = color
		end,
		pop = function()
			zoom.Scale = 1.25
			TweenService:Create(zoom, TweenInfo.new(0.16), { Scale = 1 }):Play()
		end,
	}
end

-- An invisible button that reports a key going down and up.
local function button(parent: Instance, at: UDim2, size: UDim2, key: string, order: number): TextButton
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = size,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = order,
	}, parent)
	b.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			handlers.press(key)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			handlers.release(key)
		end
	end)
	return b
end

-- Touch: the whole screen is the button, or its two halves are A and D.
local function touchArea(parent: Instance, halves: boolean)
	if not touching() then
		return
	end
	if halves then
		button(parent, UDim2.fromScale(0.25, 0.5), UDim2.fromScale(0.5, 1), "A", 0)
		button(parent, UDim2.fromScale(0.75, 0.5), UDim2.fromScale(0.5, 1), "D", 0)
	else
		button(parent, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), "E", 0)
	end
end

-- A dark rounded track with a filled part. set(0..1).
local function gauge(parent: Instance, at: UDim2, width: number, height: number, color: Color3): (number) -> ()
	local track = box(parent, at, UDim2.fromOffset(px(width), math.max(3, px(height))), TRACK, height / 2)
	track.BackgroundTransparency = 0.25
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, track)
	round(fill, UDim.new(0.5, 0))
	return function(k: number)
		fill.Size = UDim2.fromScale(math.clamp(k, 0, 1), 1)
	end
end

local function off(x: number, y: number, offX: number?, offY: number?): UDim2
	return UDim2.new(x, offX or 0, y, offY or 0)
end

local function fixed(spot: UDim2): (Qte.Event) -> UDim2
	return function()
		return spot
	end
end

-- When the stage began, or will.
local function startOf(run: Qte.Run): number
	return if run.s then run.at else run.nextAt
end

local function timeLeft(run: Qte.Run, stage: Qte.Stage, t: number): number
	return 1 - math.max(0, t - startOf(run)) / stage.limit
end

-- Stage views ------------------------------------------------------------------------------------

type Build = (
	group: CanvasGroup,
	stage: Qte.Stage
) -> ((run: Qte.Run, s: any, t: number) -> (), (entry: Qte.Event) -> (), (entry: Qte.Event) -> UDim2)
local builders: { [string]: Build } = {}

local function colorOf(entry: Qte.Event): Color3
	return if entry.what == "miss" then RED else GREEN
end

function builders.bar(group, stage)
	touchArea(group, false)
	local y = 0.62
	local key = cap(group, stage.key, off(0.5, y, 0, -px(62)))
	local track = box(group, off(0.5, y), UDim2.fromOffset(px(440), px(26)), TRACK, 13)
	new("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 0.7 }, track)
	local band = box(track, off(0.5, 0.5), UDim2.fromScale(0.1, 0.78), GOLD, 6)
	local core = box(band, off(0.5, 0.5), UDim2.fromScale(0.3, 1), WHITE, 4)
	core.BackgroundTransparency = 0.35
	local marker = disc(track, off(0, 0.5), px(30), WHITE, 0)
	new("UIStroke", { Color = INK, Thickness = 2, Transparency = 0.4 }, marker)
	local pips = {}
	if stage.marks > 1 then
		for i = 1, stage.marks do
			pips[i] = disc(group, off(0.5, y, px((i - (stage.marks + 1) / 2) * 20), px(30)), px(10), GREY, 0.2)
		end
	end
	local flashUntil, flashColor = 0, WHITE
	return function(_run, s, t)
		local i = if s then math.min(s.i, #stage.list) else 1
		local mark = stage.list[i]
		local at = if s then Qte.sweepAt(mark.sweep, t - s.from) else 0
		band.Position = UDim2.fromScale(mark.c, 0.5)
		band.Size = UDim2.fromScale(mark.good * 2 / mark.sweep, 0.78)
		core.Size = UDim2.fromScale(mark.perfect / mark.good, 1)
		marker.Position = UDim2.fromScale(at, 0.5)
		local due = math.abs(at - mark.c) * mark.sweep <= mark.good
		key.set(if t < flashUntil then flashColor elseif s and due then GOLD else WHITE)
		for k, pip in pips do
			pip.BackgroundColor3 = if k < i then GREEN else GREY
		end
	end,
		function(entry)
			flashUntil, flashColor = entry.t + 0.22, colorOf(entry)
			key.set(flashColor)
			key.pop()
		end,
		fixed(off(0.5, y, 0, -px(124)))
end

function builders.pins(group, stage)
	touchArea(group, false)
	local n = #stage.list
	local gapX, height = 62, 150
	local y = 0.5
	local body = box(group, off(0.5, y), UDim2.fromOffset(px(n * gapX + 40), px(height + 36)), TRACK, 16)
	body.BackgroundTransparency = 0.2
	new("UIStroke", { Color = GREY, Thickness = 2, Transparency = 0.5 }, body)
	local pins, bands = {}, {}
	for i, mark in stage.list do
		local slot =
			box(body, off(0.5, 0.5, px((i - (n + 1) / 2) * gapX)), UDim2.fromOffset(px(34), px(height)), INK, 8)
		slot.ClipsDescendants = true
		bands[i] = box(slot, UDim2.fromScale(0.5, 1 - mark.c), UDim2.fromScale(1, mark.good * 2 / mark.sweep), GOLD)
		pins[i] = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.94),
			Size = UDim2.fromScale(0.62, 1),
			BackgroundColor3 = GREY,
			BorderSizePixel = 0,
		}, slot)
		round(pins[i], UDim.new(0, px(6)))
	end
	local line = box(body, off(0.5, 0.5, 0, px((0.5 - stage.list[1].c) * height)), UDim2.new(1, -px(16), 0, 2), WHITE)
	line.BackgroundTransparency = 0.4
	local key = cap(group, stage.key, off(0.5, y, 0, px(height / 2 + 62)))
	local flashUntil, flashColor = 0, WHITE
	return function(_run, s, t)
		local live = if s then s.i else 1
		for i, pin in pins do
			local mark = stage.list[i]
			local at = if i < live then mark.c elseif i == live and s then Qte.sweepAt(mark.sweep, t - s.from) else 0.06
			pin.Position = UDim2.fromScale(0.5, 1 - at)
			local due = i == live and s ~= nil and math.abs(at - mark.c) * mark.sweep <= mark.good
			pin.BackgroundColor3 = if i < live then GREEN elseif due then GOLD elseif i == live then WHITE else GREY
			bands[i].BackgroundTransparency = if i == live then 0.35 else 0.85
			if i == live then
				key.set(if t < flashUntil then flashColor elseif due then GOLD else WHITE)
			end
		end
	end,
		function(entry)
			flashUntil, flashColor = entry.t + 0.22, colorOf(entry)
			if entry.what ~= "miss" then
				pins[entry.index].BackgroundColor3 = GREEN
			end
			key.set(flashColor)
			key.pop()
		end,
		fixed(off(0.5, y, 0, -px(height / 2 + 50)))
end

function builders.rings(group, stage)
	local target = px(104)
	local views = {}
	for i, ring in stage.list do
		local at = UDim2.fromScale(ring.x, ring.y)
		local holder = new("CanvasGroup", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = at,
			Size = UDim2.fromOffset(target * 3, target * 3),
			BackgroundTransparency = 1,
			GroupTransparency = 1,
			ZIndex = 10 - i,
		}, group)
		disc(holder, off(0.5, 0.5), target, Color3.fromRGB(96, 100, 108), 0.35)
		local band = disc(holder, off(0.5, 0.5), target, GOLD, 1)
		local bandStroke = new("UIStroke", { Color = GOLD, Thickness = math.max(3, px(7)), Transparency = 0.1 }, band)
		local closing = disc(holder, off(0.5, 0.5), target * 2.5, WHITE, 1)
		local closingStroke = new("UIStroke", { Color = WHITE, Thickness = math.max(2, px(3)) }, closing)
		local key = cap(holder, ring.key, off(0.5, 0.5), 52)
		if touching() then
			button(
				holder,
				off(0.5, 0.5),
				UDim2.fromOffset(math.max(target * 1.4, 72), math.max(target * 1.4, 72)),
				ring.key,
				5
			)
		end
		views[i] = {
			holder = holder,
			closing = closing,
			closingStroke = closingStroke,
			band = bandStroke,
			key = key,
			done = nil :: number?,
		}
	end
	return function(run, s, t)
		local at = t - startOf(run)
		for i, view in views do
			local ring = stage.list[i]
			if view.done then
				view.holder.GroupTransparency = math.clamp((t - view.done) / 0.22, 0, 1)
				continue
			end
			local live = s ~= nil and s.i == i
			local k = (ring.due - at) / Qte.RING_APPROACH
			local fadeIn = math.clamp((at - ring.show + 0.12) / 0.2, 0, 1)
			view.holder.GroupTransparency = 1 - fadeIn * (if live then 1 else 0.6)
			local size = target * (1 + 1.5 * math.clamp(k, -0.25, 1))
			view.closing.Size = UDim2.fromOffset(size, size)
			local due = live and math.abs(at - ring.due) <= stage.good
			view.key.set(if due then GOLD else WHITE)
		end
	end, function(entry)
		local view = views[entry.index]
		if view then
			view.done = entry.t
			local color = colorOf(entry)
			view.key.set(color)
			view.key.pop()
			view.band.Color = color
			view.closingStroke.Transparency = 1
		end
	end, function(entry)
		local ring = stage.list[entry.index]
		return off(ring.x, ring.y, 0, -px(84))
	end
end

function builders.mash(group, stage)
	touchArea(group, false)
	local y = 0.6
	local key = cap(group, stage.key, off(0.5, y, 0, -px(30)), 84)
	local fill = gauge(group, off(0.5, y, 0, px(44)), 320, 20, GOLD)
	local clock = gauge(group, off(0.5, y, 0, px(64)), 320, 5, WHITE)
	local seen = 0
	return function(run, s, t)
		local n = if s then s.n else 0
		if n ~= seen then
			seen = n
			key.pop()
		end
		fill(n / stage.count)
		clock(timeLeft(run, stage, t))
		key.set(if run.held[stage.key] or math.floor(t * 9) % 2 == 0 then GOLD else WHITE)
	end,
		function(entry)
			fill(if entry.what == "miss" then 0 else 1)
			key.set(colorOf(entry))
		end,
		fixed(off(0.5, y, 0, -px(110)))
end

function builders.combo(group, stage)
	local y = 0.5
	local n = #stage.keys
	local caps: { Cap } = {}
	for i, key in stage.keys do
		caps[i] = cap(group, key, off(0.5, y, px((i - (n + 1) / 2) * 68)))
	end
	local clock = gauge(group, off(0.5, y, 0, px(52)), n * 68, 6, WHITE)
	if touching() then
		local side = math.max(px(64), 52)
		for key, at in { W = { 0, -1 }, A = { -1, 0 }, S = { 0, 1 }, D = { 1, 0 } } do
			local spot = off(0.82, 0.68, at[1] * side, at[2] * side)
			local pad = cap(group, key, spot, side / scale - 4)
			pad.frame.BackgroundTransparency = 0.25
			button(group, spot, UDim2.fromOffset(side, side), key, 5)
		end
	end
	local wrongUntil = 0
	return function(run, s, t)
		local live = if s then s.i else 1
		for i, view in caps do
			view.set(if i < live then GREEN elseif i > live then GREY elseif t < wrongUntil then RED else GOLD)
		end
		clock(timeLeft(run, stage, t))
	end,
		function(entry)
			local view = caps[entry.index]
			if view then
				view.set(colorOf(entry))
				view.pop()
			end
			if entry.what == "miss" then
				wrongUntil = entry.t + 0.25
			end
		end,
		fixed(off(0.5, y, 0, -px(76)))
end

function builders.wires(group, stage)
	local n = #stage.order
	local rows = {}
	local width = 380
	local panel = box(group, off(0.5, 0.48), UDim2.fromOffset(px(width + 110), px(n * 58 + 28)), TRACK, 16)
	panel.BackgroundTransparency = 0.15
	for i = 1, n do
		local y = px((i - (n + 1) / 2) * 58)
		local left =
			box(panel, off(0.5, 0.5, px(40 - width / 4), y), UDim2.fromOffset(px(width / 2), px(16)), WIRES[i], 8)
		local right =
			box(panel, off(0.5, 0.5, px(40 + width / 4), y), UDim2.fromOffset(px(width / 2), px(16)), WIRES[i], 8)
		local glow = new("UIStroke", { Color = WHITE, Thickness = math.max(3, px(5)), Transparency = 1 }, left)
		local glow2 = new("UIStroke", { Color = WHITE, Thickness = math.max(3, px(5)), Transparency = 1 }, right)
		local key = cap(panel, tostring(i), off(0.5, 0.5, -px(width / 2 + 10), y), 44)
		button(panel, off(0.5, 0.5, 0, y), UDim2.new(1, 0, 0, px(56)), tostring(i), 5)
		rows[i] = { left = left, right = right, glow = glow, glow2 = glow2, key = key }
	end
	local clock = gauge(group, off(0.5, 0.48, 0, px(n * 29 + 30)), width, 6, WHITE)
	local wrongUntil = 0
	return function(run, s, t)
		local at = t - startOf(run)
		local shown = if at >= 0 and at < stage.show then stage.order[at // stage.flash + 1] else 0
		local lit = shown ~= 0 and (at % stage.flash) < stage.flash * 0.8
		local cut = {}
		for k = 1, (if s then s.i else 1) - 1 do
			cut[stage.order[k]] = true
		end
		for i, row in rows do
			local on = lit and i == shown
			row.glow.Transparency = if on then 0 else 1
			row.glow2.Transparency = if on then 0 else 1
			local dim = if at < stage.show and not on then 0.55 else 0
			row.left.BackgroundTransparency = dim
			row.right.BackgroundTransparency = dim
			row.left.Rotation = if cut[i] then 7 else 0
			row.right.Rotation = if cut[i] then -7 else 0
			row.key.set(
				if cut[i]
					then GREEN
					elseif on then GOLD
					elseif t < wrongUntil then RED
					elseif at < stage.show then GREY
					else WHITE
			)
		end
		clock(1 - math.max(0, at - stage.show) / (stage.limit - stage.show))
	end,
		function(entry)
			if entry.what == "miss" then
				wrongUntil = entry.t + 0.25
			end
		end,
		fixed(off(0.5, 0.48, 0, -px(n * 29 + 40)))
end

function builders.dial(group, stage)
	touchArea(group, true)
	local size = px(270)
	local centre = off(0.5, 0.48)
	local rim = disc(group, centre, size + px(22), Color3.fromRGB(58, 62, 70), 0)
	local face = disc(rim, off(0.5, 0.5), size, TRACK, 0)
	-- Numbers run against the clock, so turning right (D) counts up, as on a real safe.
	for i = 0, 49 do
		local spoke = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Rotation = -i * 7.2,
		}, face)
		local long = i % 5 == 0
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.02),
			Size = UDim2.fromOffset(if long then 3 else 1, px(if long then 14 else 8)),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = if long then 0 else 0.4,
			BorderSizePixel = 0,
		}, spoke)
		if long then
			words(spoke, off(0.5, 0.02, 0, px(26)), UDim2.fromOffset(px(40), px(18)), tostring(i * 2), 15, WHITE)
		end
	end
	local goal = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, face)
	local goalMark = box(goal, off(0.5, 0, 0, px(10)), UDim2.fromOffset(px(12), px(22)), GOLD, 4)
	local hub = disc(rim, off(0.5, 0.5), px(110), INK, 0)
	local hubStroke = new("UIStroke", { Color = GREY, Thickness = math.max(2, px(4)) }, hub)
	local number = words(hub, off(0.5, 0.5), UDim2.fromScale(1, 0.6), "", 34, WHITE)
	box(rim, off(0.5, 0, 0, px(2)), UDim2.fromOffset(px(8), px(26)), RED, 3)
	local left = cap(group, "A", off(0.5, 0.48, -size / 2 - px(66)))
	local right = cap(group, "D", off(0.5, 0.48, size / 2 + px(66)))
	local clock = gauge(group, off(0.5, 0.48, 0, size / 2 + px(30)), 270, 6, WHITE)
	return function(run, s, t)
		local target = stage.list[if s then math.min(s.i, #stage.list) else 1]
		local pos = if s then s.pos else 0
		face.Rotation = pos * 3.6
		goal.Rotation = -target.at * 3.6
		number.Text = tostring(target.at % 100)
		local near = math.abs(pos - target.at) <= stage.tol
		local color = if near then GOLD else WHITE
		number.TextColor3 = color
		hubStroke.Color = if near then GOLD else GREY
		goalMark.BackgroundColor3 = if near then GREEN else GOLD
		local way = if s and s.over then (if pos > target.at then -1 else 1) else target.dir
		left.set(if run.held.A then GREEN elseif way < 0 then GOLD else GREY)
		right.set(if run.held.D then GREEN elseif way > 0 then GOLD else GREY)
		clock(timeLeft(run, stage, t))
	end,
		function(entry)
			hubStroke.Color = colorOf(entry)
		end,
		fixed(off(0.5, 0.48))
end

function builders.heat(group, stage)
	touchArea(group, false)
	local y = 0.6
	local key = cap(group, stage.key, off(0.5, y, 0, -px(66)), 62)
	local track = box(group, off(0.5, y), UDim2.fromOffset(px(440), px(30)), TRACK, 10)
	local function zone(from: number, to: number, color: Color3)
		local f = box(track, UDim2.fromScale((from + to) / 2, 0.5), UDim2.fromScale(to - from, 0.72), color)
		f.BackgroundTransparency = 0.25
	end
	zone(stage.low, stage.red, GREEN)
	zone(stage.red, 1, RED)
	local needle = box(track, off(0, 0.5), UDim2.new(0, math.max(4, px(6)), 1, px(14)), WHITE, 3)
	local progress = gauge(group, off(0.5, y, 0, px(38)), 440, 14, GOLD)
	local clock = gauge(group, off(0.5, y, 0, px(54)), 440, 5, WHITE)
	return function(run, s, t)
		local temp = if s then s.temp else 0
		local stuck = s ~= nil and t < s.jam
		needle.Position = UDim2.fromScale(temp, 0.5)
		needle.BackgroundColor3 = if stuck then RED elseif temp >= stage.low then GREEN else WHITE
		progress(if s then s.progress / stage.need else 0)
		clock(timeLeft(run, stage, t))
		-- Gold while it should be held.
		key.set(if stuck then RED elseif temp > stage.top then WHITE else GOLD)
	end,
		function(entry)
			key.set(colorOf(entry))
			key.pop()
		end,
		fixed(off(0.5, y, 0, -px(130)))
end

function builders.steady(group, stage)
	touchArea(group, true)
	local y = 0.6
	local span = stage.zone * 1.7 -- half the track, in the marker's units
	local track = box(group, off(0.5, y), UDim2.fromOffset(px(440), px(26)), TRACK, 13)
	local zone = box(track, off(0.5, 0.5), UDim2.fromScale(stage.zone / span, 0.78), GOLD, 6)
	zone.BackgroundTransparency = 0.25
	local marker = disc(track, off(0.5, 0.5), px(30), WHITE, 0)
	new("UIStroke", { Color = INK, Thickness = 2, Transparency = 0.4 }, marker)
	local left = cap(group, "A", off(0.5, y, -px(270)))
	local right = cap(group, "D", off(0.5, y, px(270)))
	local progress = gauge(group, off(0.5, y, 0, px(36)), 440, 14, GREEN)
	local clock = gauge(group, off(0.5, y, 0, px(52)), 440, 5, WHITE)
	return function(run, s, t)
		local x = if s then s.x else 0
		local out = s ~= nil and t < s.slip
		marker.Position = UDim2.fromScale(0.5 + math.clamp(x / span, -1, 1) / 2, 0.5)
		marker.BackgroundColor3 = if out then RED elseif math.abs(x) > stage.zone * 0.7 then GOLD else WHITE
		left.set(if run.held.A then GREEN elseif x > stage.zone * 0.35 then GOLD else WHITE)
		right.set(if run.held.D then GREEN elseif x < -stage.zone * 0.35 then GOLD else WHITE)
		progress(if s then s.progress / stage.need else 0)
		clock(timeLeft(run, stage, t))
	end,
		function(entry)
			marker.BackgroundColor3 = colorOf(entry)
		end,
		fixed(off(0.5, y, 0, -px(70)))
end

-- The frame around the stages --------------------------------------------------------------------

function QteView.build()
	gui = new("ScreenGui", {
		Name = "Qte",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 30,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	})
	vignette = new("ImageLabel", {
		Name = "Vignette",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Image = Art.vignette,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ZIndex = 1,
	}, gui)
	flash = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, gui)
	header = new("Frame", {
		Name = "Header",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.84),
		Size = UDim2.new(1, -32, 0, 70),
		BackgroundTransparency = 1,
		ZIndex = 4,
	}, gui)
	local function line(y: number, font: Enum.Font, color: Color3): TextLabel
		return new("TextLabel", {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			Font = font,
			TextColor3 = color,
			TextStrokeTransparency = 0.5,
		}, header)
	end
	hintLabel = line(0, Enum.Font.GothamBlack, WHITE)
	titleLabel = line(24, Enum.Font.GothamMedium, Color3.fromRGB(206, 210, 216))
	leaveLabel = line(46, Enum.Font.GothamMedium, GREY)
	leaveButton = new("TextButton", {
		Name = "Leave",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(20, 56),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBlack,
		Text = "X",
		TextSize = 22,
		TextColor3 = WHITE,
		ZIndex = 20,
	}, gui)
	round(leaveButton, UDim.new(0.5, 0))
	leaveButton.Activated:Connect(function()
		handlers.cancel()
	end)
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

local function fadeOut(old: StageView)
	TweenService:Create(old.group, TweenInfo.new(0.22), { GroupTransparency = 1 }):Play()
	task.delay(0.24, old.group.Destroy, old.group)
end

function QteView.open(title: string, subtitle: string, given: Handlers)
	session += 1
	handlers = given
	if current then
		current.group:Destroy()
		current = nil
	end
	scale = Heist.scale(gui.AbsoluteSize)
	local touch = touching()
	leaveButton.Visible = touch
	leaveLabel.Visible = not touch
	leaveLabel.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		then "Left stick to let go"
		else "Backspace to let go"
	titleLabel.Text = `{title}  ·  {subtitle}`
	titleLabel.TextSize = Heist.textSize(15, scale)
	hintLabel.TextSize = Heist.textSize(20, scale)
	leaveLabel.TextSize = 14
	header.Visible = true
	vignette.ImageColor3 = Color3.new(0, 0, 0)
	gui.Enabled = true
	TweenService:Create(vignette, TweenInfo.new(0.2), { ImageTransparency = 0.1 }):Play()
end

-- Shows the run's current stage.
function QteView.stage(run: Qte.Run)
	if current then
		fadeOut(current)
	end
	local stage = run.plan.stages[run.stage]
	local group: CanvasGroup = new("CanvasGroup", {
		Name = stage.kind,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 5,
	}, gui)
	local draw, mark, spot = builders[stage.kind](group, stage)
	current = { group = group, draw = draw, mark = mark, spot = spot }
	hintLabel.Text = HINTS[stage.kind]
	draw(run, run.s, run.t)
	TweenService:Create(group, TweenInfo.new(0.15), { GroupTransparency = 0 }):Play()
end

function QteView.draw(run: Qte.Run, t: number)
	if current then
		current.draw(run, run.s, t)
	end
end

local function pop(text: string, color: Color3, at: UDim2)
	local l = words(gui, at, UDim2.fromOffset(300, 40), text, 28, color)
	l.ZIndex = 12
	l.TextStrokeTransparency = 0.3
	local zoom = new("UIScale", { Scale = 0.7 }, l)
	TweenService:Create(zoom, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(l, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Position = at + UDim2.fromOffset(0, -px(26)),
	}):Play()
	task.delay(0.5, l.Destroy, l)
end

local function wash(color: Color3, strength: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength
	TweenService:Create(flash, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
end

-- A hit, a perfect hit or a miss.
function QteView.event(entry: Qte.Event)
	local view = current
	if view == nil then
		return
	end
	view.mark(entry)
	local at = view.spot(entry)
	if entry.what == "perfect" then
		pop("PERFECT", GOLD, at)
		wash(GREEN, 0.12)
	elseif entry.what == "hit" then
		pop("GOOD", GREEN, at)
		wash(GREEN, 0.08)
	else
		pop("MISS", RED, at)
		wash(RED, 0.2)
		vignette.ImageColor3 = RED
		TweenService:Create(vignette, TweenInfo.new(0.35), { ImageColor3 = Color3.new(0, 0, 0) }):Play()
		-- Shake.
		local group = view.group
		local mine = session
		task.spawn(function()
			for i = 1, 6 do
				group.Position = UDim2.fromOffset((if i % 2 == 0 then 1 else -1) * px(12 - i * 2), 0)
				task.wait(0.03)
				if mine ~= session then
					return
				end
			end
			group.Position = UDim2.new()
		end)
	end
end

function QteView.result(ok: boolean)
	hintLabel.Text = if ok then "Done" else "It slipped. Try again"
	leaveLabel.Visible = false
end

-- Takes the whole thing off the screen after `delay` seconds.
function QteView.close(delay: number)
	local mine = session
	task.delay(delay, function()
		if mine ~= session then
			return -- the next one is already up
		end
		if current then
			fadeOut(current)
			current = nil
		end
		header.Visible = false
		leaveButton.Visible = false
		TweenService:Create(vignette, TweenInfo.new(0.2), { ImageTransparency = 1 }):Play()
		task.wait(0.24)
		if mine == session then
			gui.Enabled = false
		end
	end)
end

return QteView
