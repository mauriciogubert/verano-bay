--!strict
-- The frame around a quick-time event: the darkened game, the scene of the current stage (Scenes), what to do in one
-- line, how many stages and mistakes are left, and the words, flashes and shakes of every hit and miss. It only draws a
-- Logic/Qte run; QteController owns the run.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local Qte = require(ReplicatedStorage.Shared.Logic.Qte)
local QteArt = require(ReplicatedStorage.Shared.Config.QteArt)
local Kit = require(script.Parent.SceneKit)
local QteSounds = require(script.Parent.QteSounds)
local Scenes = require(script.Parent.Scenes)

local new = Kit.new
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
-- What a step says instead.
local STEP_HINTS: { [string]: { [string]: string } } = {
	glass = { bar = "Swing on the gold" },
	kick = { bar = "Kick on the gold" },
	keypad = { bar = "Lock on to the clean signal" },
	keycard = { bar = "Swipe on the gold" },
	hatchA = { heat = "Hold the flame, but stay out of the red" },
	hatchB = { heat = "Hold the flame, but stay out of the red" },
	safe = { bar = "Throw the handle on the gold" },
	watch = { pins = "Pick the cabinet lock", wires = "Watch, then cut the alarm in the same order" },
	cut = { steady = "Hold the cutter on its circle" },
	grate = { steady = "Hold the blade on the bars" },
}

export type Handlers = Kit.Handlers

local FOOT = 104 -- kept free under the scene
local HOME = UDim2.new(0.5, 0, 0.5, -FOOT / 2 + 6)

local QteView = {}

local gui: ScreenGui
local shade: Frame
local vignette: ImageLabel
local flash: Frame
local footer: Frame
local hintLabel: TextLabel
local titleLabel: TextLabel
local leaveLabel: TextLabel
local leaveButton: TextButton
local dots: Frame
local handlers: Handlers
local current: { scene: Kit.Scene, view: any }? = nil
local theme: QteArt.Theme = {}
local step = ""
local pick = 0
local scale = 1
local session = 0

function QteView.build()
	gui = new("ScreenGui", {
		Name = "Qte",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 30,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	})
	shade = new("Frame", {
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 10, 16),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, gui)
	vignette = new("ImageLabel", {
		Name = "Vignette",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Image = Art.vignette,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ZIndex = 2,
	}, gui)
	flash = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, gui)
	footer = new("Frame", {
		Name = "Footer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -32, 0, 84),
		BackgroundTransparency = 1,
		ZIndex = 6,
	}, gui)
	local function line(y: number, h: number, font: Enum.Font, color: Color3): TextLabel
		return new("TextLabel", {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, h),
			BackgroundTransparency = 1,
			Font = font,
			TextColor3 = color,
			TextStrokeTransparency = 0.6,
		}, footer)
	end
	hintLabel = line(0, 28, Enum.Font.GothamBlack, Kit.WHITE)
	dots = new(
		"Frame",
		{ Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1 },
		footer
	)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
	}, dots)
	titleLabel = line(48, 18, Enum.Font.GothamMedium, Color3.fromRGB(206, 210, 216))
	leaveLabel = line(66, 18, Enum.Font.GothamMedium, Kit.GREY)
	leaveButton = new("TextButton", {
		Name = "Leave",
		Position = UDim2.fromOffset(20, 56),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Kit.INK,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBlack,
		Text = "X",
		TextSize = 22,
		TextColor3 = Kit.WHITE,
		ZIndex = 20,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, leaveButton)
	leaveButton.Activated:Connect(function()
		handlers.cancel()
	end)
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	task.delay(20, Kit.preload)
end

local function fadeOut(old: { scene: Kit.Scene, view: any })
	Kit.tween(old.scene.group, 0.22, { GroupTransparency = 1 })
	task.delay(0.24, old.scene.group.Destroy, old.scene.group)
end

function QteView.open(title: string, subtitle: string, given: Handlers, stepName: string?, id: number?)
	session += 1
	handlers = given
	step = stepName or ""
	theme = QteArt.themes[step] or {}
	pick = id or 0
	QteSounds.open(step, theme, pick)
	if current then
		current.scene.group:Destroy()
		current = nil
	end
	scale = math.min(gui.AbsoluteSize.X / 1010, (gui.AbsoluteSize.Y - FOOT - 20) / 620, 1.5)
	local touch = Kit.touching()
	leaveButton.Visible = touch
	leaveLabel.Visible = not touch
	leaveLabel.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		then "Left stick to let go"
		else "Backspace to let go"
	titleLabel.Text = if subtitle ~= "" then `{title}  \u{B7}  {subtitle}` else title
	titleLabel.TextSize = 15
	hintLabel.TextSize = Heist.textSize(24, scale)
	leaveLabel.TextSize = 13
	footer.Visible = true
	vignette.ImageColor3 = Color3.new(0, 0, 0)
	gui.Enabled = true
	Kit.tween(vignette, 0.2, { ImageTransparency = 0 })
	Kit.tween(shade, 0.2, { BackgroundTransparency = 0.42 })
end

-- A long dot per stage, then a small red one per mistake that can still be made.
local function showDots(run: Qte.Run)
	for _, d in dots:GetChildren() do
		if d:IsA("Frame") then
			d:Destroy()
		end
	end
	local function dot(w: number, color: Color3, clear: number, order: number)
		local f = new("Frame", {
			Size = UDim2.fromOffset(w, 8),
			BackgroundColor3 = color,
			BackgroundTransparency = clear,
			BorderSizePixel = 0,
			LayoutOrder = order,
		}, dots)
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
	end
	for i = 1, #run.plan.stages do
		dot(
			30,
			if i < run.stage or run.ok then Kit.GREEN elseif i == run.stage then Kit.GOLD else Kit.GREY,
			if i > run.stage then 0.5 else 0,
			i
		)
	end
	dot(8, Kit.GREY, 1, 50)
	for i = 1, run.plan.lives + 1 do
		dot(8, Kit.RED, if i <= run.misses then 0.75 else 0, 50 + i)
	end
end

-- Shows the run's current stage.
function QteView.stage(run: Qte.Run)
	if current then
		fadeOut(current)
	end
	local stage = run.plan.stages[run.stage]
	local scene = Kit.scene(gui, stage.kind, scale, handlers, theme, pick + run.stage)
	local view = Scenes[stage.kind](scene, stage)
	current = { scene = scene, view = view }
	local own = STEP_HINTS[step]
	hintLabel.Text = own and own[stage.kind] or HINTS[stage.kind]
	hintLabel.TextColor3 = Kit.WHITE
	showDots(run)
	view.draw(run, run.s, run.t)
	QteSounds.stage(run)
	Kit.tween(scene.group, 0.15, { GroupTransparency = 0 })
	-- It drops into place.
	scene.root.Position = HOME + UDim2.fromOffset(0, 26)
	Kit.tween(scene.root, 0.24, { Position = HOME }, Enum.EasingStyle.Back)
end

function QteView.draw(run: Qte.Run, t: number)
	if current then
		current.view.draw(run, run.s, t)
		QteSounds.update(run, t)
	end
end

-- Every frame, also while the last scene plays out.
function QteView.update()
	if current then
		Kit.update(current.scene)
	end
end

local function pop(s: Kit.Scene, text: string, color: Color3, x: number, y: number)
	local l = Kit.words(s, x, y, 400, 60, text, 44, color, { z = 40 })
	l.Rotation = -5
	new("UIStroke", { Color = Kit.INK, Thickness = 4 }, l)
	local zoom = new("UIScale", { Scale = 1.7 }, l)
	Kit.tween(zoom, 0.14, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.3, function()
		Kit.tween(l, 0.25, { TextTransparency = 1, Position = Kit.at(x, y - 34) })
		local stroke = l:FindFirstChildOfClass("UIStroke")
		if stroke then
			Kit.tween(stroke, 0.25, { Transparency = 1 })
		end
	end)
	task.delay(0.58, l.Destroy, l)
end

local function wash(color: Color3, strength: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength
	Kit.tween(flash, 0.28, { BackgroundTransparency = 1 })
end

local function shake(s: Kit.Scene, power: number, seconds: number)
	local mine = session
	task.spawn(function()
		local from = os.clock()
		while os.clock() - from < seconds and mine == session and s.root.Parent do
			local k = power * (1 - (os.clock() - from) / seconds)
			s.root.Position = HOME + UDim2.fromOffset((math.random() - 0.5) * 2 * k, (math.random() - 0.5) * 2 * k)
			s.root.Rotation = (math.random() - 0.5) * k * 0.1
			task.wait()
		end
		s.root.Position = HOME
		s.root.Rotation = 0
	end)
end

-- A hit, a perfect hit or a miss.
function QteView.event(entry: Qte.Event, run: Qte.Run)
	local c = current
	if c == nil then
		return
	end
	c.view.mark(entry)
	QteSounds.event(entry)
	local x, y = c.view.spot(entry)
	if entry.what == "perfect" then
		pop(c.scene, "PERFECT", Kit.GOLD, x, y)
		wash(Kit.GOLD, 0.12)
		shake(c.scene, 6, 0.14)
	elseif entry.what == "hit" then
		pop(c.scene, "GOOD", Kit.GREEN, x, y)
		wash(Kit.GREEN, 0.07)
		shake(c.scene, 4, 0.1)
	else
		pop(c.scene, "MISS", Kit.RED, x, y)
		wash(Kit.RED, 0.22)
		shake(c.scene, 16, 0.3)
		vignette.ImageColor3 = Color3.fromRGB(120, 18, 14)
		Kit.tween(vignette, 0.4, { ImageColor3 = Color3.new(0, 0, 0) })
	end
	showDots(run)
end

function QteView.result(run: Qte.Run)
	QteSounds.result(run)
	hintLabel.Text = if not run.ok then "It slipped. Try again" elseif run.misses == 0 then "Clean" else "Done"
	hintLabel.TextColor3 = if run.ok then Kit.GREEN else Kit.RED
	leaveLabel.Visible = false
	showDots(run)
end

-- Takes the whole thing off the screen after `delay` seconds.
function QteView.close(delay: number)
	QteSounds.stop()
	local mine = session
	Kit.tween(shade, 0.2 + delay, { BackgroundTransparency = 1 })
	task.delay(delay, function()
		if mine ~= session then
			return -- the next one is already up
		end
		if current then
			fadeOut(current)
			current = nil
		end
		footer.Visible = false
		leaveButton.Visible = false
		Kit.tween(vignette, 0.2, { ImageTransparency = 1 })
		task.wait(0.24)
		if mine == session then
			gui.Enabled = false
		end
	end)
end

return QteView
