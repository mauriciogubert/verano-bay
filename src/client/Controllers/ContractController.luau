--!strict
-- The contract board (B, DPadLeft or the folder button on touch): one dossier per robbery kind in a manila folder.
-- Text comes from Config/Contracts, numbers from Config/Robberies, the live status from the MapBlips entries.
-- START marks the job's nearest ready site on the map (player attribute MarkedJob, drawn by HudController).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Robberies = require(ReplicatedStorage.Shared.Config.Robberies)
local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local Counters = require(script.Parent.Parent.Store.Counters)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Heists = require(ReplicatedStorage.Shared.Config.Sounds.Heists)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local DESIGN = Vector2.new(1000, 640) -- the folder's own units; a UIScale fits it to the screen
local MANILA = Color3.fromRGB(222, 190, 130)
local MANILA_DARK = Color3.fromRGB(196, 162, 104)
local PAPER = Color3.fromRGB(247, 242, 228)
local INK = Color3.fromRGB(44, 42, 46)
local FADED = Color3.fromRGB(112, 104, 96)
local STAMP = Color3.fromRGB(190, 44, 40)
local MONEY = Color3.fromRGB(36, 126, 62)
local GOLD = Color3.fromRGB(255, 205, 84)
local TYPED = Enum.Font.SpecialElite
local SITE_FIELDS = { "State", "ReopensAt", "OpensAt", "ClosesAt" }

local ContractController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local folder: Frame
local folderScale: UIScale
local sheet: ScrollingFrame
local picture: ImageLabel
local props: { ImageLabel } = {}
local pageLabel: TextLabel
local startButton: TextButton
local statusLabel: TextLabel? = nil
local openContext: InputContext
local touchButton: TextButton
local page = 1
local isOpen = false
local fit = 1
local promptsWere = true

local function new(class: string, properties: { [string]: any }, parent: Instance?): any
	local object = Instance.new(class) :: any
	for key, value in properties do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function round(parent: Instance, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

-- Text size in the folder's units that stays at 14 pixels or more on the screen.
local function size(n: number): number
	return math.max(n, math.ceil(14 / fit))
end

-- The entries of a kind's sites.
local function sitesOf(kind: string): { Instance }
	local list = {}
	local blips = ReplicatedStorage:FindFirstChild("MapBlips")
	if blips then
		for _, blip in blips:GetChildren() do
			if blip:GetAttribute("RobberyKind") == kind then
				table.insert(list, blip)
			end
		end
	end
	return list
end

local function statusOf(kind: string): { text: string, ready: boolean }
	local states = {}
	for i, blip in sitesOf(kind) do
		local state = {}
		for _, name in SITE_FIELDS do
			state[name] = blip:GetAttribute(name)
		end
		states[i] = state
	end
	return Heist.status(states, Workspace:GetServerTimeNow())
end

-- Where START sends the player: the nearest site that is ready, or else the nearest one.
local function bestSite(kind: string): string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root then root.Position else Vector3.zero
	local best: string?, bestScore = nil, math.huge
	for _, blip in sitesOf(kind) do
		local at = blip:GetAttribute("Position")
		if typeof(at) == "Vector3" then
			local score = (at - from).Magnitude + (if blip:GetAttribute("State") == "OPEN" then 0 else 1e6)
			if score < bestScore then
				best, bestScore = blip:GetAttribute("RobberyId") :: string, score
			end
		end
	end
	return best
end

-- The sheet ---------------------------------------------------------------------------------------

local function line(order: number, text: string, textSize: number, color: Color3, font: Enum.Font?): TextLabel
	return new("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = font or TYPED,
		Text = text,
		TextSize = size(textSize),
		TextColor3 = color,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, sheet)
end

local function rule(order: number)
	new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = FADED,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
	}, sheet)
end

local function pips(order: number, level: number)
	local row = new("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 }, sheet)
	for i = 1, 5 do
		local pip = new("Frame", {
			Position = UDim2.fromOffset((i - 1) * 24, 2),
			Size = UDim2.fromOffset(16, 16),
			BackgroundColor3 = if i <= level then STAMP else PAPER,
			BorderSizePixel = 0,
			Rotation = 45,
		}, row)
		new("UIStroke", { Color = INK, Thickness = 1.5 }, pip)
	end
end

local function barcode(order: number, seed: number)
	local row = new("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 }, sheet)
	local rng = Random.new(seed)
	local x = 0
	while x < 190 do
		local w = rng:NextInteger(1, 4)
		new("Frame", {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.new(0, w, 1, 0),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
		}, row)
		x += w + rng:NextInteger(2, 4)
	end
end

local function showPage()
	local contract = Contracts[page]
	local def = Robberies.defs[contract.kind]
	for _, child in sheet:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	sheet.CanvasPosition = Vector2.zero

	local names = {}
	for _, blip in sitesOf(contract.kind) do
		table.insert(names, tostring(blip:GetAttribute("Label")))
	end
	table.sort(names)
	local goal = 0
	for _, blip in sitesOf(contract.kind) do
		goal = math.max(goal, (blip:GetAttribute("LootGoal") :: number?) or 0)
	end
	local low, high = Heist.reward(def, goal)

	line(1, contract.title, 34, INK)
	line(2, contract.tagline, 17, FADED)
	rule(3)
	line(4, "THE TARGET", 14, FADED)
	line(5, contract.target, 18, INK)
	line(6, "WHAT YOU NEED", 14, FADED)
	line(7, "- " .. table.concat(contract.need, "\n- "), 18, INK)
	line(8, "REWARD", 14, FADED)
	line(9, `${Heist.commas(low)} to ${Heist.commas(high)}`, 26, MONEY)
	line(10, "LOCATION", 14, FADED)
	line(11, table.concat(names, ", "), 18, INK)
	line(12, "DIFFICULTY", 14, FADED)
	pips(13, def.difficulty)
	line(14, `TIME LIMIT   {Heist.clock(def.timeLimit)}`, 18, INK)
	statusLabel = line(15, "", 18, INK)
	rule(16)
	line(17, "ORDERS", 14, FADED)
	line(18, contract.orders, 18, INK)
	barcode(19, page * 7919)
	line(20, `FILE {string.format("%02d", page)} OF {string.format("%02d", #Contracts)}`, 14, FADED)

	Art.set(picture, Art.icons[contract.icon])
	for i, prop in props do
		Art.set(prop, Art.icons[contract.props[i]])
	end
	pageLabel.Text = `{page} / {#Contracts}`
end

local function showStatus()
	local kind = Contracts[page].kind
	local status = statusOf(kind)
	if statusLabel then
		statusLabel.Text = `STATUS   {status.text}`
		statusLabel.TextColor3 = if status.ready then MONEY else STAMP
	end
	local marked = player:GetAttribute("MarkedJob")
	startButton.Text = if marked ~= nil and marked == bestSite(kind) then "MARKED" else "START"
end

local function turn(by: number)
	page = (page - 1 + by) % #Contracts + 1
	Sfx.flat(Heists.pageTurn)
	showPage()
	showStatus()
end

-- Building ---------------------------------------------------------------------------------------

local function stamp(parent: Instance, text: string, at: UDim2, extent: UDim2, turned: number, textSize: number)
	local mark = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = extent,
		Rotation = turned,
		BackgroundTransparency = 1,
		Font = TYPED,
		Text = text,
		TextSize = textSize,
		TextColor3 = STAMP,
		TextTransparency = 0.12,
		ZIndex = 6,
	}, parent)
	new("UIStroke", {
		Color = STAMP,
		Thickness = 3,
		Transparency = 0.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, mark)
	round(mark, 6)
end

local function button(text: string, at: UDim2, extent: Vector2, back: Color3, front: Color3, act: () -> ()): TextButton
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(extent.X, extent.Y),
		BackgroundColor3 = back,
		Font = Enum.Font.GothamBlack,
		Text = text,
		TextSize = 22,
		TextColor3 = front,
		ZIndex = 8,
	}, folder)
	round(b, 8)
	b.Activated:Connect(act)
	return b
end

local function buildFolder()
	folder = new("Frame", {
		Name = "Folder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundTransparency = 1,
	}, gui)
	folderScale = new("UIScale", {}, folder)
	local behind = new("Frame", {
		Position = UDim2.fromOffset(6, 8),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = MANILA_DARK,
		Rotation = 1.2,
		BorderSizePixel = 0,
	}, folder)
	round(behind, 14)
	local tab = new("TextLabel", {
		Position = UDim2.fromOffset(36, -40),
		Size = UDim2.fromOffset(220, 70),
		BackgroundColor3 = MANILA,
		Font = TYPED,
		Text = "CONTRACT",
		TextSize = 26,
		TextColor3 = INK,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 2,
	}, folder)
	round(tab, 12)
	new("UIPadding", { PaddingTop = UDim.new(0, 8) }, tab)
	local front = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = MANILA,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, folder)
	round(front, 14)
	new("UIGradient", {
		Rotation = 80,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 216, 200)),
	}, front)

	-- The photograph, clipped on at an angle.
	local photo = new("Frame", {
		Position = UDim2.fromOffset(62, 56),
		Size = UDim2.fromOffset(290, 340),
		Rotation = -4,
		BackgroundColor3 = Color3.fromRGB(250, 250, 246),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, folder)
	new("UIStroke", { Color = Color3.fromRGB(150, 130, 96), Thickness = 1, Transparency = 0.4 }, photo)
	local scene = new("Frame", {
		Position = UDim2.fromOffset(18, 18),
		Size = UDim2.fromOffset(254, 246),
		BackgroundColor3 = Color3.fromRGB(116, 132, 148),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, photo)
	new(
		"UIGradient",
		{ Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 124, 134)) },
		scene
	)
	new("Frame", {
		Position = UDim2.fromScale(0, 0.74),
		Size = UDim2.fromScale(1, 0.26),
		BackgroundColor3 = Color3.fromRGB(70, 78, 90),
		BorderSizePixel = 0,
	}, scene)
	picture = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(168, 168),
		BackgroundTransparency = 1,
	}, scene)
	for i, x in { 0.17, 0.84 } do
		props[i] = new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.82),
			Size = UDim2.fromOffset(60, 60),
			BackgroundTransparency = 1,
		}, scene)
	end
	new("TextLabel", {
		Position = UDim2.fromOffset(0, 270),
		Size = UDim2.new(1, 0, 0, 60),
		BackgroundTransparency = 1,
		Font = Enum.Font.PermanentMarker,
		Text = "TARGET",
		TextSize = 34,
		TextColor3 = INK,
	}, photo)
	for _, loop in { { 26, 74, 0 }, { 16, 52, 8 } } do
		local wire = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, -40, 0, -30 + loop[3]),
			Size = UDim2.fromOffset(loop[1], loop[2]),
			BackgroundTransparency = 1,
			ZIndex = 7,
		}, photo)
		round(wire, 13)
		new("UIStroke", { Color = Color3.fromRGB(150, 156, 166), Thickness = 3 }, wire)
	end
	stamp(folder, "CONFIDENTIAL", UDim2.fromOffset(190, 456), UDim2.fromOffset(280, 56), -9, 34)
	stamp(folder, "TARGET", UDim2.fromOffset(334, 104), UDim2.fromOffset(130, 42), 14, 26)

	-- The typed sheet.
	local paper = new("Frame", {
		Position = UDim2.fromOffset(416, 30),
		Size = UDim2.fromOffset(554, 512),
		BackgroundColor3 = PAPER,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, folder)
	new("UIStroke", { Color = Color3.fromRGB(150, 130, 96), Thickness = 1, Transparency = 0.4 }, paper)
	sheet = new("ScrollingFrame", {
		Position = UDim2.fromOffset(28, 20),
		Size = UDim2.new(1, -44, 1, -36),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = FADED,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, paper)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sheet)
	new("UIPadding", { PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 2) }, sheet)

	button("BACK", UDim2.fromOffset(120, 590), Vector2.new(170, 58), INK, PAPER, function()
		ContractController:Close()
	end)
	startButton = button("START", UDim2.fromOffset(870, 590), Vector2.new(200, 58), GOLD, INK, function()
		ContractController:Mark()
	end)
	button("<", UDim2.fromOffset(470, 590), Vector2.new(64, 58), INK, PAPER, function()
		turn(-1)
	end)
	button(">", UDim2.fromOffset(670, 590), Vector2.new(64, 58), INK, PAPER, function()
		turn(1)
	end)
	pageLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(570, 590),
		Size = UDim2.fromOffset(120, 40),
		BackgroundTransparency = 1,
		Font = TYPED,
		TextColor3 = INK,
		ZIndex = 8,
	}, folder)
end

local function build()
	gui = new("ScreenGui", {
		Name = "Contracts",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 15,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	})
	new("TextButton", { -- also keeps clicks and touches off the game
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		AutoButtonColor = false,
		Text = "",
	}, gui)
	buildFolder()

	local touchGui = new("ScreenGui", { Name = "ContractsTouch", ResetOnSpawn = false, DisplayOrder = 3 })
	touchButton = new("TextButton", {
		Name = "OpenContracts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -166, 0, 8), -- left of the map
		Size = UDim2.fromOffset(46, 38),
		BackgroundColor3 = MANILA,
		Font = TYPED,
		Text = "JOBS",
		TextSize = 14,
		TextColor3 = INK,
	}, touchGui)
	round(touchButton, 6)
	touchButton.Activated:Connect(function()
		ContractController:Open()
	end)
	local function showTouch()
		touchButton.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not Modal.any()
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showTouch)
	Modal.changed:Connect(showTouch)
	showTouch()

	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	touchGui.Parent = playerGui
end

local function rescale()
	local viewport = gui.AbsoluteSize
	fit = math.clamp(math.min(viewport.X * 0.95 / DESIGN.X, viewport.Y * 0.9 / (DESIGN.Y + 40)), 0.35, 1.5)
	folderScale.Scale = fit
	pageLabel.TextSize = size(22)
end

-- Opening and closing ----------------------------------------------------------------------------

local function allowed(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and humanoid.SeatPart == nil
		and not Modal.any("Contracts")
		and player:GetAttribute("Downed") ~= true
		and player:GetAttribute("Jailed") ~= true
end

function ContractController:Open()
	if isOpen or not allowed() then
		return
	end
	isOpen = true
	Sfx.flat(Heists.folderOpen)
	Modal.set("Contracts", true, true)
	promptsWere = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	openContext.Enabled = true
	gui.Enabled = true
	rescale()
	showPage()
	showStatus()
	folder.Position = UDim2.fromScale(0.5, 0.62)
	TweenService:Create(folder, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.53) })
		:Play()
end

function ContractController:Close()
	if not isOpen then
		return
	end
	isOpen = false
	Sfx.flat(Heists.folderClose)
	openContext.Enabled = false
	gui.Enabled = false
	ProximityPromptService.Enabled = promptsWere
	Modal.set("Contracts", false)
end

-- Marks the contract on the map and gets the board out of the way.
function ContractController:Mark()
	local site = bestSite(Contracts[page].kind)
	if site then
		player:SetAttribute("MarkedJob", site)
		Sfx.flat(Heists.stamp)
		ContractController:Close()
	end
end

local function context(name: string, priority: number, sink: boolean): InputContext
	return new("InputContext", { Name = name, Priority = priority, Sink = sink, Enabled = not sink })
end

local function bind(parent: InputContext, name: string, keys: { Enum.KeyCode }, act: () -> ())
	local action: InputAction = new("InputAction", { Name = name, Type = Enum.InputActionType.Bool })
	for _, key in keys do
		new("InputBinding", { KeyCode = key }, action)
	end
	action.Parent = parent
	action.Pressed:Connect(act)
end

function ContractController:Start()
	build()
	Counters.on("Contracts", function() -- the planning board on a safehouse wall
		ContractController:Open()
	end)
	local always = context("Contracts", 900, false)
	bind(always, "Open", { Enum.KeyCode.B, Enum.KeyCode.DPadLeft }, function()
		ContractController:Open()
	end)
	always.Parent = player
	openContext = context("ContractsOpen", 2500, true)
	bind(openContext, "Close", { Enum.KeyCode.B, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB }, function()
		ContractController:Close()
	end)
	bind(
		openContext,
		"Previous",
		{ Enum.KeyCode.Q, Enum.KeyCode.Left, Enum.KeyCode.DPadLeft, Enum.KeyCode.ButtonL1 },
		function()
			turn(-1)
		end
	)
	bind(
		openContext,
		"Next",
		{ Enum.KeyCode.E, Enum.KeyCode.Right, Enum.KeyCode.DPadRight, Enum.KeyCode.ButtonR1 },
		function()
			turn(1)
		end
	)
	bind(openContext, "Mark", { Enum.KeyCode.Return, Enum.KeyCode.ButtonA }, function()
		ContractController:Mark()
	end)
	openContext.Parent = player

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if isOpen then
			rescale()
			showPage()
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if isOpen and acc >= 0.25 then
			acc = 0
			if allowed() then
				showStatus()
			else
				ContractController:Close()
			end
		end
	end)
end

return ContractController
