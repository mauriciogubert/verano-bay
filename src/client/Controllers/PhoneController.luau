--!strict
-- PhoneController: the phone. M (DPadUp, or the button on touch screens) takes it out and puts it away.
-- It has a home screen with a reminders card and one icon per module in Client.Phone.Apps. An app module returns
--   { id, title, icon, order, full?, open(page, phone) -> close?, badge?() -> number, start?(phone), widget?() -> { line } }
-- `phone` offers openApp(id, argument), home(), close(), isOpen(), scale(), notify(appId, title, text), refresh().
-- While it is out the player attribute PhoneUp is true and Modal has the panel "Phone" (the mouse is free, walking works).

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local PhoneFolder = script.Parent.Parent:WaitForChild("Phone")
local Kit = require(PhoneFolder:WaitForChild("Kit"))
local Jobs = require(PhoneFolder:WaitForChild("Jobs"))

local W, H = 340, 700
local BEZEL = 10
local SLIDE = TweenInfo.new(0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

type App = {
	id: string,
	title: string,
	icon: Art.Icon,
	order: number,
	full: boolean?, -- draws up to the edges, under no title
	hidden: boolean?, -- has no icon on the home screen
	open: (Frame, any, any) -> (() -> ())?,
	badge: (() -> number)?,
	start: ((any) -> ())?,
	widget: (() -> { string })?,
}

local PhoneController = {}
local phone: any = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local body: Frame
local scaler: UIScale
local screen: Frame
local content: Frame
local clockLabel: TextLabel
local touchButton: ImageButton
local banner: Frame
local bannerText: TextLabel
local bannerTitle: TextLabel
local bannerIcon: ImageLabel
local apps: { App } = {}
local byId: { [string]: App } = {}
local isOpen = false
local current: string? = nil
local closeApp: (() -> ())? = nil
local closeContext: InputContext? = nil
local bannerApp = ""
local bannerUntil = 0

local function wipe()
	if closeApp then
		closeApp()
		closeApp = nil
	end
	content:ClearAllChildren()
end

local function gameClock(): string
	local minutes = math.floor(Lighting.ClockTime * 60)
	local h, m = minutes // 60 % 24, minutes % 60
	return string.format("%d:%02d", if h % 12 == 0 then 12 else h % 12, m)
end

-- What the card on the home screen says.
local function reminders(): { string }
	local lines = {}
	for _, app in apps do
		if app.widget then
			for _, text in app.widget() do
				table.insert(lines, text)
			end
		end
	end
	local open, nearest = 0, nil :: Jobs.Job?
	local nextUp: Jobs.Job? = nil
	for _, job in Jobs.all() do
		if job.open then
			open += 1
			nearest = nearest or job
		elseif job.state == "CLOSED" then
			nextUp = nextUp or job
		end
	end
	table.insert(lines, if open == 1 then "1 robbery is open" else `{open} robberies are open`)
	if nearest then
		table.insert(lines, `Closest: {nearest.name}`)
	end
	if nextUp then
		table.insert(lines, `{nextUp.name}: {string.lower(nextUp.status)}`)
	end
	return lines
end

local drawHome: () -> ()

local function openApp(id: string, argument: any?)
	local app = byId[id]
	if app == nil then
		return
	end
	wipe()
	current = id
	screen.BackgroundColor3 = Kit.BACK
	local top = if app.full then 40 else 92
	if not app.full then
		Kit.text(
			content,
			app.title,
			28,
			{ font = Kit.HEAVY, at = UDim2.fromOffset(18, 48), size = UDim2.new(1, -36, 0, 34) }
		)
	end
	local page = Kit.frame(content, UDim2.fromOffset(0, top), UDim2.new(1, 0, 1, -top - 28))
	page.Name = "Page"
	closeApp = app.open(page, phone, argument)
end

drawHome = function()
	wipe()
	current = nil
	local paper = Instance.new("ImageLabel")
	paper.Name = "Wallpaper"
	paper.Image = Art.wallpaper
	paper.ScaleType = Enum.ScaleType.Crop
	paper.Size = UDim2.fromScale(1, 1)
	paper.BackgroundTransparency = 1
	Kit.round(paper, 34)
	paper.Parent = content

	local card = Kit.frame(content, UDim2.fromOffset(16, 50), UDim2.new(1, -32, 0, 112), Kit.BACK, 22)
	card.BackgroundTransparency = 0.22
	Kit.icon(card, Art.apps.reminders, UDim2.fromOffset(12, 10), 26)
	Kit.text(card, "Reminders", 15, { font = Kit.BOLD, at = UDim2.fromOffset(44, 12), size = UDim2.new(1, -56, 0, 20) })
	local lines = {}
	for i = 1, 3 do
		lines[i] = Kit.text(
			card,
			"",
			14,
			{
				color = Color3.fromRGB(222, 226, 238),
				at = UDim2.fromOffset(16, 18 + i * 21),
				size = UDim2.new(1, -30, 0, 20),
			}
		)
	end

	local shown = {}
	for _, app in apps do
		if not app.hidden then
			table.insert(shown, app)
		end
	end
	local cell = (W - BEZEL * 2 - 24) / 4
	local badges: { [App]: TextLabel } = {}
	for i, app in shown do
		local x, y = 12 + ((i - 1) % 4) * cell, 182 + ((i - 1) // 4) * 96
		local b = Instance.new("ImageButton")
		b.Name = app.id
		b.BackgroundTransparency = 1
		b.Position = UDim2.fromOffset(x + (cell - 64) / 2, y)
		b.Size = UDim2.fromOffset(64, 64)
		Art.set(b, app.icon)
		b.Activated:Connect(function()
			openApp(app.id)
		end)
		b.Parent = content
		Kit.text(
			content,
			app.title,
			13,
			{
				font = Kit.BOLD,
				at = UDim2.fromOffset(x - 4, y + 64),
				size = UDim2.fromOffset(cell + 8, 18),
				align = Enum.TextXAlignment.Center,
			}
		)
		if app.badge then
			local dot = Kit.frame(b, UDim2.new(1, -18, 0, -3), UDim2.fromOffset(22, 22), Kit.RED, 11)
			local n = Kit.text(
				dot,
				"",
				13,
				{ font = Kit.BOLD, size = UDim2.fromScale(1, 1), align = Enum.TextXAlignment.Center }
			)
			badges[app] = n
		end
	end
	local function refresh()
		local text = reminders()
		for i, l in lines do
			l.Text = text[i] or ""
		end
		for app, label in badges do
			local n = (app.badge :: () -> number)()
			label.Text = tostring(n);
			(label.Parent :: Frame).Visible = n > 0
		end
	end
	refresh()
	local alive = true
	task.spawn(function()
		while alive do
			task.wait(1)
			if alive then
				refresh()
			end
		end
	end)
	closeApp = function()
		alive = false
	end
end

local function place()
	local viewport = gui.AbsoluteSize
	scaler.Scale = math.clamp(viewport.Y * 0.8 / H, 0.45, 1.25)
end

local function show(on: boolean)
	if on == isOpen then
		return
	end
	if on and (Modal.any() or player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true) then
		return
	end
	isOpen = on
	Modal.set("Phone", on, true)
	player:SetAttribute("PhoneUp", on)
	if closeContext then
		closeContext.Enabled = on
	end
	if on then
		body.Visible = true
		drawHome()
		TweenService:Create(body, SLIDE, { Position = UDim2.new(1, -26, 1, -22) }):Play()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			task.spawn(function()
				RunService.PreRender:Wait()
				if isOpen then
					GuiService.SelectedObject = content:FindFirstChildWhichIsA("ImageButton", true)
				end
			end)
		end
	else
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(body) then
			GuiService.SelectedObject = nil
		end
		local tween = TweenService:Create(body, SLIDE, { Position = UDim2.new(1, -26, 1, H * 1.3) })
		tween.Completed:Connect(function()
			if not isOpen then
				wipe()
				body.Visible = false
			end
		end)
		tween:Play()
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Phone"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	body = Kit.frame(gui, UDim2.new(1, -26, 1, H * 1.3), UDim2.fromOffset(W, H), Color3.fromRGB(8, 9, 12), 46)
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(1, 1)
	body.Active = true
	body.Visible = false
	scaler = Instance.new("UIScale")
	scaler.Parent = body
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(126, 132, 148)
	rim.Thickness = 2.5
	rim.Parent = body

	screen = Kit.frame(body, UDim2.fromOffset(BEZEL, BEZEL), UDim2.new(1, -BEZEL * 2, 1, -BEZEL * 2), Kit.BACK, 36)
	screen.Name = "Screen"
	screen.ClipsDescendants = true
	content = Kit.frame(screen, UDim2.new(), UDim2.fromScale(1, 1))
	content.Name = "Content"

	-- Always on top: the time, the camera hole, signal and battery, the bar that goes home.
	local top = Kit.frame(screen, UDim2.new(), UDim2.fromScale(1, 1))
	top.Name = "Top"
	top.ZIndex = 50
	clockLabel =
		Kit.text(top, "", 16, { font = Kit.BOLD, at = UDim2.fromOffset(26, 10), size = UDim2.fromOffset(80, 22) })
	Kit.frame(top, UDim2.new(0.5, -38, 0, 10), UDim2.fromOffset(76, 22), Color3.new(0, 0, 0), 11)
	for i = 1, 4 do
		Kit.frame(top, UDim2.new(1, -82 + i * 6, 0, 27 - i * 3), UDim2.fromOffset(4, i * 3), Kit.WHITE, 1)
	end
	local battery = Kit.frame(top, UDim2.new(1, -48, 0, 15), UDim2.fromOffset(24, 12), Kit.WHITE, 4)
	battery.BackgroundTransparency = 0.6
	Kit.frame(battery, UDim2.fromOffset(2, 2), UDim2.new(0.78, -4, 1, -4), Kit.WHITE, 2)
	local home = Instance.new("TextButton")
	home.Name = "Home"
	home.BackgroundTransparency = 1
	home.Text = ""
	home.AnchorPoint = Vector2.new(0.5, 1)
	home.Position = UDim2.fromScale(0.5, 1)
	home.Size = UDim2.fromOffset(200, 28)
	home.Parent = top
	Kit.frame(home, UDim2.new(0.5, -62, 1, -13), UDim2.fromOffset(124, 5), Kit.WHITE, 3)
	home.Activated:Connect(function()
		if current then
			drawHome()
		else
			show(false)
		end
	end)

	-- A message while the phone is in the pocket (or in another app).
	banner = Kit.frame(gui, UDim2.new(1, 340, 0, 120), UDim2.fromOffset(300, 64), Kit.BACK, 18)
	banner.Name = "Banner"
	banner.Visible = false
	banner.ZIndex = 80
	bannerIcon = Kit.icon(banner, nil, UDim2.fromOffset(12, 13), 38)
	bannerTitle =
		Kit.text(banner, "", 15, { font = Kit.BOLD, at = UDim2.fromOffset(60, 11), size = UDim2.new(1, -72, 0, 20) })
	bannerText =
		Kit.text(banner, "", 14, { color = Kit.SOFT, at = UDim2.fromOffset(60, 32), size = UDim2.new(1, -72, 0, 20) })
	local press = Instance.new("TextButton")
	press.BackgroundTransparency = 1
	press.Text = ""
	press.Size = UDim2.fromScale(1, 1)
	press.Activated:Connect(function()
		show(true)
		openApp(bannerApp)
		bannerUntil = 0
	end)
	press.Parent = banner

	touchButton = Instance.new("ImageButton")
	touchButton.Name = "Touch"
	touchButton.AnchorPoint = Vector2.new(1, 0)
	touchButton.Position = UDim2.new(1, -16, 0.3, 90)
	touchButton.Size = UDim2.fromOffset(48, 48)
	touchButton.BackgroundTransparency = 1
	Art.set(touchButton, Art.apps.contacts)
	touchButton.Activated:Connect(function()
		show(not isOpen)
	end)
	touchButton.Parent = gui

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	gui.Parent = player:WaitForChild("PlayerGui")
	place()
end

function phone.openApp(id: string, argument: any?)
	show(true)
	if isOpen then
		openApp(id, argument)
	end
end
function phone.home()
	if isOpen then
		drawHome()
	end
end
function phone.close()
	show(false)
end
function phone.isOpen(id: string?): boolean
	return isOpen and (id == nil or current == id)
end
function phone.scale(): number
	return scaler.Scale
end
function phone.notify(id: string, title: string, text: string)
	if phone.isOpen(id) then
		return
	end
	local app = byId[id]
	bannerApp = id
	Art.set(bannerIcon, if app then app.icon else Art.apps.messages)
	bannerTitle.Text, bannerText.Text = title, text
	bannerUntil = os.clock() + 5
	banner.Visible = true
	TweenService:Create(banner, SLIDE, { Position = UDim2.new(1, -326, 0, 120) }):Play()
	task.delay(5.05, function()
		if os.clock() >= bannerUntil then
			TweenService:Create(banner, SLIDE, { Position = UDim2.new(1, 340, 0, 120) }):Play()
		end
	end)
end

PhoneController.phone = phone

-- For the test harness and other controllers.
function PhoneController:Open(id: string?, argument: any?)
	show(true)
	if id then
		openApp(id, argument)
	end
end

function PhoneController:Close()
	show(false)
end

function PhoneController:Start()
	build()
	for _, module in PhoneFolder:WaitForChild("Apps"):GetChildren() do
		if module:IsA("ModuleScript") then
			local app = (require :: any)(module) :: App
			table.insert(apps, app)
			byId[app.id] = app
		end
	end
	table.sort(apps, function(a, b)
		return a.order < b.order
	end)
	for _, app in apps do
		if app.start then
			app.start(phone)
		end
	end

	local context = Instance.new("InputContext")
	context.Name = "Phone"
	context.Priority = 800
	context.Parent = player
	local action = Instance.new("InputAction")
	action.Name = "Toggle"
	action.Type = Enum.InputActionType.Bool
	for _, key in { Enum.KeyCode.M, Enum.KeyCode.DPadUp } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			show(not isOpen)
		end
	end)

	local closer = Instance.new("InputContext")
	closer.Name = "PhoneOpen"
	closer.Priority = 900
	closer.Sink = false
	closer.Enabled = false
	closer.Parent = player
	local close = Instance.new("InputAction")
	close.Name = "Close"
	close.Type = Enum.InputActionType.Bool
	local closeBinding = Instance.new("InputBinding")
	closeBinding.KeyCode = Enum.KeyCode.ButtonB
	closeBinding.Parent = close
	close.Parent = closer
	close.Pressed:Connect(function()
		if current then
			drawHome()
		else
			show(false)
		end
	end)
	closeContext = closer

	local function sync()
		touchButton.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			and (isOpen or not Modal.any())
	end
	sync()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(sync)
	Modal.changed:Connect(sync)
	for _, name in { "Downed", "Jailed" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if player:GetAttribute(name) == true then
				show(false)
			end
		end)
	end
	task.spawn(function()
		while true do
			clockLabel.Text = gameClock()
			task.wait(1)
		end
	end)
end

return PhoneController
