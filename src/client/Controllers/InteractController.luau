--!strict
-- InteractController: how anything you can use says so. What the shown ProximityPrompt is about glows white, and the
-- bottom right corner reads "E - Drive". Holding fills a line under it. On touch the text is the button.
-- It also decides when prompts work at all: on foot, with no panel open.
-- With a gun out E aims (WeaponController), so then only a tap of E uses something; what takes a held E still does.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Cabin = require(ReplicatedStorage.Shared.Vehicles.Cabin)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local AimState = require(ReplicatedStorage.Shared.Util.AimState)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)

local ROWS = 2
local SMALL = 16 -- studs across: a model this size glows whole
local WHITE = Color3.new(1, 1, 1)
local TAP = 0.25 -- seconds: a shorter press of E is a tap
local NEVER = 60 -- seconds a prompt is told to be held for while only a tap may use it

type Row = {
	frame: TextButton,
	action: TextLabel,
	object: TextLabel,
	glyph: ImageLabel,
	bar: Frame,
	fill: Frame,
	prompt: ProximityPrompt?,
	heldSince: number?,
}

local InteractController = {}

local player = Players.LocalPlayer
local shown: { ProximityPrompt } = {}
local rows: { Row } = {}
local glow: Highlight
local gui: ScreenGui
local subject: Instance? = nil
local tapOnly: { [ProximityPrompt]: boolean } = {} -- used with a tap for now; their HoldDuration is ours
local eAt = -math.huge -- os.clock when E went down
local tappedAt = -math.huge
-- A car door is about one seat, not about the car: a seat-shaped ghost glows through the bodywork.
local ghost: Model
local ghostParts: { BasePart } = {}
local GHOST = {
	{ Vector3.new(1.5, 0.42, 1.6), CFrame.new(0, 0, -0.72) },
	{ Vector3.new(1.5, 1.85, 0.42), CFrame.new(0, 0.95, 0.22) * CFrame.Angles(math.rad(8), 0, 0) },
	{ Vector3.new(0.85, 0.5, 0.36), CFrame.new(0, 2.12, 0.42) * CFrame.Angles(math.rad(8), 0, 0) },
}

local function visible(part: BasePart): boolean
	return part.Transparency < 0.9
end

local function small(model: Instance?): Model?
	if model and model:IsA("Model") and model ~= Workspace and #model:GetChildren() <= 40 then
		local size = model:GetExtentsSize()
		if size.Magnitude <= SMALL then
			return model
		end
	end
	return nil
end

-- What a prompt is about: the car, the person, or the thing it sits on. An invisible marker stands for whatever it
-- was put on.
function InteractController.subjectOf(prompt: ProximityPrompt): Instance?
	local host = prompt.Parent
	if host and host:IsA("Attachment") then
		host = host.Parent
	end
	local named = host and host:FindFirstChild("Subject") -- the marker says itself what it is about
	if named and named:IsA("ObjectValue") and named.Value then
		return named.Value
	end
	local node = host
	while node and node ~= Workspace do
		if node:IsA("Model") and (node:GetAttribute("VehicleId") ~= nil or node:FindFirstChildOfClass("Humanoid")) then
			return node
		end
		node = node.Parent
	end
	if host == nil then
		return nil
	end
	if host:IsA("Model") then
		return host
	end
	if not host:IsA("BasePart") then
		return nil
	end
	if visible(host) then
		return small(host.Parent) or host
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any }
	local best: BasePart? = nil
	local bestScore = math.huge
	for _, part in Workspace:GetPartBoundsInBox(host.CFrame, host.Size + Vector3.new(2, 2, 2), params) do
		if part ~= host and part:IsA("BasePart") and visible(part) then
			local size = part.Size.Magnitude
			-- Not the floor or the wall behind it.
			if size < 30 then
				local score = (part.Position - host.Position).Magnitude + size * 0.15
				if score < bestScore then
					best, bestScore = part, score
				end
			end
		end
	end
	return if best then small(best.Parent) or best else nil
end

local function buildGhost()
	ghost = Instance.new("Model")
	ghost.Name = "SeatGhost"
	for i, def in GHOST do
		local part = Instance.new("Part")
		part.Size = def[1]
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = WHITE
		part.Parent = ghost
		ghostParts[i] = part
	end
end

-- The car and the place in it a prompt belongs to.
local function seatOf(prompt: ProximityPrompt?): (Model?, Cabin.Place?)
	local number = prompt and prompt:GetAttribute("Place")
	local car = if type(number) == "number" then (prompt :: ProximityPrompt):FindFirstAncestorOfClass("Model") else nil
	local id = car and car:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	if car == nil or spec == nil or spec.bike or spec.tracks then
		return nil, nil
	end
	return car, Cabin.places(spec)[number :: number]
end

local function placeGhost(car: Model, place: Cabin.Place)
	local root = car.PrimaryPart
	if root == nil then
		return
	end
	-- The cushion is under the hips, the backrest behind them.
	local base = root.CFrame * CFrame.new(place.root + Vector3.new(0, -1.35, 0.55))
	for i, part in ghostParts do
		part.CFrame = base * GHOST[i][2]
	end
	if ghost.Parent ~= Workspace then
		ghost.Parent = Workspace
	end
end

-- What the row says. A car somebody else has locked says so.
local function wording(prompt: ProximityPrompt): (string, string)
	if prompt:GetAttribute("Place") ~= nil then
		local car = prompt:FindFirstAncestorOfClass("Model")
		local lock = car and car:GetAttribute("Lock")
		if car and lock == "owner" and car:GetAttribute("LockedBy") ~= player.UserId then
			local owner = Players:GetPlayerByUserId((car:GetAttribute("LockedBy") :: number?) or 0)
			local crew = owner and owner:GetAttribute("Crew")
			if type(crew) ~= "string" or crew == "" or crew ~= player:GetAttribute("Crew") then
				return "Locked", prompt.ObjectText
			end
		elseif car and lock == "key" then
			local id = tostring(car:GetAttribute("LockId"))
			for key in string.gmatch((player:GetAttribute("Keys") :: string?) or "", "%d+") do
				if key == id then
					return "Unlock", `{prompt.ObjectText}, key copied`
				end
			end
			return "Locked", `{prompt.ObjectText}, smart key`
		end
	end
	return prompt.ActionText, prompt.ObjectText
end

local function release(prompt: ProximityPrompt)
	if tapOnly[prompt] then
		tapOnly[prompt] = nil
		if prompt.HoldDuration == NEVER then
			prompt.HoldDuration = 0
		end
	end
end

local function use(prompt: ProximityPrompt)
	if tapOnly[prompt] then
		tappedAt = os.clock()
		release(prompt)
		prompt:InputHoldBegin()
		task.defer(function()
			prompt:InputHoldEnd()
		end)
	else
		prompt:InputHoldBegin()
	end
end

-- Which prompts want a tap right now.
local function sortTaps()
	local gun = AimState.on and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	if gun and os.clock() - tappedAt < 0.2 then
		return
	end
	for prompt in tapOnly do
		if not gun or prompt.HoldDuration ~= NEVER then -- (the server gave it a time of its own)
			release(prompt)
		end
	end
	if gun then
		for _, prompt in shown do
			if prompt.HoldDuration == 0 and prompt.KeyboardKeyCode == Enum.KeyCode.E then
				tapOnly[prompt] = true
				prompt.HoldDuration = NEVER
			end
		end
	end
end

local function buildRow(i: number): Row
	local frame = Instance.new("TextButton")
	frame.Name = `Prompt{i}`
	frame.Text = ""
	frame.AutoButtonColor = false
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Visible = false
	frame.Selectable = false

	local action = HudText.new("Action", frame, 30, HudText.FONT, 17)
	action.AnchorPoint = Vector2.new(1, 1)
	action.AutomaticSize = Enum.AutomaticSize.X
	action.TextXAlignment = Enum.TextXAlignment.Right
	local object = HudText.new("Object", frame, 18, HudText.FONT, 12)
	object.AnchorPoint = Vector2.new(1, 1)
	object.AutomaticSize = Enum.AutomaticSize.X
	object.TextXAlignment = Enum.TextXAlignment.Right
	object.TextColor3 = Color3.fromRGB(214, 218, 226)
	local glyph = Instance.new("ImageLabel")
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.AnchorPoint = Vector2.new(1, 1)
	glyph.Visible = false
	glyph.Parent = frame
	local bar = Instance.new("Frame")
	bar.Name = "Hold"
	bar.AnchorPoint = Vector2.new(1, 1)
	bar.Position = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = Color3.new(0, 0, 0)
	bar.BackgroundTransparency = 0.45
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar.Parent = frame
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = WHITE
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	frame.Parent = gui

	local row: Row = {
		frame = frame,
		action = action,
		object = object,
		glyph = glyph,
		bar = bar,
		fill = fill,
		prompt = nil,
		heldSince = nil,
	}
	-- Touch, or a click when the mouse is free.
	frame.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if row.prompt and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1) then
			use(row.prompt)
		end
	end)
	frame.InputEnded:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if row.prompt and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1) then
			row.prompt:InputHoldEnd()
		end
	end)
	return row
end

local function keyText(prompt: ProximityPrompt): (string, string?)
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return "Tap", nil
	elseif input == Enum.PreferredInput.Gamepad then
		local ok, image = pcall(function()
			return UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
		end)
		if ok and image ~= "" then
			return "", image
		end
		return (string.gsub(prompt.GamepadKeyCode.Name, "Button", "")), nil
	end
	return prompt.KeyboardKeyCode.Name, nil
end

local function draw()
	local k = HudText.scale()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local line = math.max(20, 36 * k)
	-- On touch the corner belongs to the jump button.
	local right, bottom = -27 * k, if touch then -0.3 else 0
	local lift = -24 * k
	for i, row in rows do
		local prompt = shown[i]
		row.prompt = prompt
		row.frame.Visible = prompt ~= nil
		if prompt == nil then
			row.heldSince = nil
			continue
		end
		local key, image = keyText(prompt)
		local hold = prompt.HoldDuration > 0 and not tapOnly[prompt]
		local says, about = wording(prompt)
		row.action.Text = if image then ` - {says}` else `{if hold and not touch then "Hold " else ""}{key} - {says}`
		row.object.Text = about
		local barH = if hold then math.max(3, 5 * k) else 0
		row.action.Size = UDim2.fromOffset(0, line)
		row.action.Position = UDim2.new(1, 0, 1, -barH - (if hold then 4 else 0))
		row.object.Size = UDim2.fromOffset(0, line * 0.62)
		row.object.Position = UDim2.new(1, 0, 1, -barH - line)
		row.object.Visible = about ~= ""
		row.glyph.Visible = image ~= nil
		if image then
			row.glyph.Image = image
			row.glyph.Size = UDim2.fromOffset(line, line)
			row.glyph.Position = UDim2.new(1, -row.action.AbsoluteSize.X, 1, -barH)
		end
		row.bar.Visible = hold
		row.bar.Size = UDim2.fromOffset(170 * k, barH)
		local width =
			math.max(170 * k, row.action.AbsoluteSize.X + (if image then line else 0), row.object.AbsoluteSize.X)
		row.frame.Size = UDim2.fromOffset(width, line * 1.62 + barH + 4)
		row.frame.Position = UDim2.new(1, right, 1 + bottom, lift - (i - 1) * (line * 1.75 + 8))
		local since = row.heldSince
		row.fill.Size = UDim2.fromScale(
			if since and hold then math.clamp((os.clock() - since) / prompt.HoldDuration, 0, 1) else 0,
			1
		)
	end
	local first = shown[1]
	local car, place = seatOf(first)
	if car and place then
		placeGhost(car, place)
		glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		glow.Adornee = ghost
		glow.Enabled = true
		glow.FillTransparency = 0.3 + 0.12 * math.sin(os.clock() * 4)
		return
	elseif ghost.Parent then
		ghost.Parent = nil
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	if first and subject and subject:IsDescendantOf(Workspace) then
		glow.Adornee = subject
		glow.Enabled = true
		glow.FillTransparency = 0.62 + 0.1 * math.sin(os.clock() * 4)
	else
		glow.Enabled = false
		glow.Adornee = nil
	end
end

local function rowOf(prompt: ProximityPrompt): Row?
	for _, row in rows do
		if row.prompt == prompt then
			return row
		end
	end
	return nil
end

-- Prompts are for people on foot with nothing else open.
local function allowed(): boolean
	if Modal.any() or player:GetAttribute("Downed") == true or player:GetAttribute("PhoneUp") == true then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.SeatPart == nil and humanoid.Health > 0
end

function InteractController:Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Interact"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	for i = 1, ROWS do
		rows[i] = buildRow(i)
	end
	buildGhost()
	glow = Instance.new("Highlight")
	glow.Name = "InteractGlow"
	glow.FillColor = WHITE
	glow.OutlineColor = WHITE
	glow.OutlineTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Enabled = false
	glow.Parent = gui

	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			prompt.Style = Enum.ProximityPromptStyle.Custom -- one the server forgot
		end
		if table.find(shown, prompt) == nil then
			table.insert(shown, 1, prompt)
			subject = InteractController.subjectOf(prompt)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		local i = table.find(shown, prompt)
		if i then
			table.remove(shown, i)
			release(prompt)
			local first = shown[1]
			subject = if first then InteractController.subjectOf(first) else nil
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt)
		local row = rowOf(prompt)
		if row then
			row.heldSince = os.clock()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt)
		local row = rowOf(prompt)
		if row then
			row.heldSince = nil
		end
	end)
	RunService.RenderStepped:Connect(function()
		local on = allowed()
		if ProximityPromptService.Enabled ~= on then
			ProximityPromptService.Enabled = on
		end
		sortTaps()
		draw()
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject) -- (the prompt itself takes the key)
		if input.KeyCode == Enum.KeyCode.E then
			eAt = if UserInputService:GetFocusedTextBox() ~= nil then -math.huge else os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.E and os.clock() - eAt <= TAP then
			eAt = -math.huge
			for _, prompt in shown do
				if tapOnly[prompt] and ProximityPromptService.Enabled then
					task.defer(use, prompt) -- once the engine has let go of its own hold
					break
				end
			end
		end
	end)
	player:GetAttributeChangedSignal("Scoped"):Connect(function()
		gui.Enabled = player:GetAttribute("Scoped") ~= true
	end)
	task.spawn(function()
		gui.Parent = player:WaitForChild("PlayerGui")
	end)
end

return InteractController
