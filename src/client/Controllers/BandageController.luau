--!strict
-- BandageController: with a bandage in the hand, a click brings up your body, and nothing else: a blocky figure in the
-- middle of the screen whose limbs show their health, the broken ones black. Click a broken arm or leg to bandage it. A
-- click beside the figure, B or Tab puts it away; so does the last broken limb.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Limbs = require(Shared.Logic.Limbs)
local PanelMath = require(Shared.Logic.PanelMath)
local Net = require(Shared.Net.Net)
local Modal = require(Shared.Util.Modal)
local Sfx = require(Shared.Util.Sfx)
local People = require(Shared.Config.Sounds.People)

local MODAL = "Bandage"
local HEIGHT = 0.62 -- of the screen
local FOV = 30
local EYE = Vector3.new(0, -0.45, 10.6)
local GUARD = 0.12 -- seconds: the click that opens it is not the first click on it

-- The body from behind, so its right is your right: centre and size.
local PARTS: { [string]: { Vector3 } } = {
	Head = { Vector3.new(0, 1.62, 0), Vector3.new(1.2, 1.2, 1.2) },
	Chest = { Vector3.new(0, 0, 0), Vector3.new(2, 2, 1) },
	LeftArm = { Vector3.new(-1.54, 0, 0), Vector3.new(1, 2, 1) },
	RightArm = { Vector3.new(1.54, 0, 0), Vector3.new(1, 2, 1) },
	LeftLeg = { Vector3.new(-0.52, -2.04, 0), Vector3.new(0.98, 2, 1) },
	RightLeg = { Vector3.new(0.52, -2.04, 0), Vector3.new(0.98, 2, 1) },
}

local BandageController = {}

local player = Players.LocalPlayer
local isOpen = false
local since = 0
local gui: ScreenGui
local catcher: TextButton
local view: ViewportFrame
local model: Model
local camera: Camera
local parts: { [string]: Part } = {}
local picked: string? = nil
local held: Tool? = nil
local useContext: InputContext
local pickContext: InputContext

local function broken(): { string }
	local list = {}
	local character = player.Character
	local text = tostring(if character then character:GetAttribute("Broken") or "" else "")
	for _, limb in Limbs.ORDER do
		if not Limbs.isVital(limb) and string.find(text, limb, 1, true) then
			table.insert(list, limb)
		end
	end
	return list
end

-- The limb under a viewport position: the nearest box the pointer's ray goes through.
local function limbAt(at: Vector2): string?
	local size = view.AbsoluteSize
	local p = at - (view.AbsolutePosition - catcher.AbsolutePosition)
	if p.X < 0 or p.Y < 0 or p.X > size.X or p.Y > size.Y then
		return nil
	end
	local origin, direction = camera.CFrame.Position, PanelMath.viewRay(camera.CFrame, FOV, size, p)
	local best: string?, bestAt = nil, math.huge
	for limb, part in parts do
		local o, d = part.CFrame:PointToObjectSpace(origin), part.CFrame:VectorToObjectSpace(direction)
		local near, far = -math.huge, math.huge
		for _, axis in { "X", "Y", "Z" } do
			local half, oa, da = (part.Size :: any)[axis] / 2, (o :: any)[axis], (d :: any)[axis]
			if math.abs(da) < 1e-6 then
				if math.abs(oa) > half then
					near = math.huge
				end
			else
				local a, b = (-half - oa) / da, (half - oa) / da
				near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
			end
		end
		if near <= far and near < bestAt then
			best, bestAt = limb, near
		end
	end
	return best
end

function BandageController:IsOpen(): boolean
	return isOpen
end

function BandageController:Close()
	if isOpen then
		isOpen = false
		gui.Enabled = false
		pickContext.Enabled = false
		Modal.set(MODAL, false)
	end
end

function BandageController:Open(): boolean
	if isOpen or held == nil or Modal.any(MODAL) or player:GetAttribute("Downed") == true then
		return false
	end
	isOpen = true
	since = os.clock()
	picked = broken()[1]
	gui.Enabled = true
	pickContext.Enabled = true
	Modal.set(MODAL, true, true)
	Sfx.flat(People.bandageOut)
	BandageController:Step()
	return true
end

-- Bandages a limb, if it is a broken one.
function BandageController:Choose(limb: string?)
	if isOpen and limb ~= nil and table.find(broken(), limb) ~= nil then
		Net.fireServer("InvBandage", limb)
		Sfx.flat(People.bandage)
		if #broken() == 1 then
			task.delay(0.35, function() -- long enough to see it turn from black
				BandageController:Close()
			end)
		end
	end
end

function BandageController:Step()
	if not isOpen then
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		character == nil
		or humanoid == nil
		or humanoid.Health <= 0
		or held == nil
		or player:GetAttribute("Downed") == true
	then
		BandageController:Close()
		return
	end
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		picked = limbAt(UserInputService:GetMouseLocation())
	end
	-- It sways a little, so it reads as a body and not as a drawing.
	model:PivotTo(CFrame.Angles(0, math.sin((os.clock() - since) * 0.9) * 0.32, 0))
	local limbs = broken()
	for limb, part in parts do
		local percent = character:GetAttribute(`L_{limb}`)
		local isBroken = table.find(limbs, limb) ~= nil
		local color = Limbs.color(if type(percent) == "number" then percent / 100 else 1, isBroken)
		part.Color = if limb == picked then color:Lerp(Color3.new(1, 1, 1), if isBroken then 0.3 else 0.4) else color
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Bandage"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 21
	gui.Enabled = false
	catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.BackgroundTransparency = 1
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.Selectable = false
	catcher.Parent = gui
	catcher.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if
			kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch
			or os.clock() - since < GUARD
		then
			return
		end
		local limb = limbAt(Vector2.new(input.Position.X, input.Position.Y) - catcher.AbsolutePosition)
		if limb == nil then
			BandageController:Close()
		else
			BandageController:Choose(limb)
		end
	end)

	view = Instance.new("ViewportFrame")
	view.Name = "Body"
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.5, 0.5)
	view.Size = UDim2.fromScale(HEIGHT, HEIGHT)
	view.SizeConstraint = Enum.SizeConstraint.RelativeYY
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(150, 150, 156)
	view.LightColor = Color3.fromRGB(235, 232, 225)
	view.LightDirection = Vector3.new(-0.5, -0.9, -1)
	camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.lookAt(EYE, Vector3.new(0, EYE.Y, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	model = Instance.new("Model")
	for limb, at in PARTS do
		local part = Instance.new("Part")
		part.Name = limb
		part.Anchored = true
		part.Size = at[2]
		part.CFrame = CFrame.new(at[1])
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Parent = model
		parts[limb] = part
	end
	model.WorldPivot = CFrame.new()
	model.Parent = view
	view.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function newContext(name: string, priority: number, sink: boolean): InputContext
	local context = Instance.new("InputContext")
	context.Name = name
	context.Priority = priority
	context.Sink = sink
	context.Enabled = false
	context.Parent = player
	return context
end

local function on(context: InputContext, name: string, keys: { Enum.KeyCode }, run: () -> ())
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(run)
end

local function setHeld(tool: Tool?)
	held = tool
	useContext.Enabled = tool ~= nil
	if tool == nil then
		BandageController:Close()
	end
end

local function watchCharacter(character: Model)
	local function look(child: Instance)
		if child:IsA("Tool") and child:GetAttribute("ItemId") == "bandage" then
			setHeld(child)
		end
	end
	setHeld(nil)
	for _, child in character:GetChildren() do
		look(child)
	end
	character.ChildAdded:Connect(look)
	character.ChildRemoved:Connect(function(child)
		if child == held then
			setHeld(nil)
		end
	end)
end

function BandageController:Start()
	build()
	useContext = newContext("BandageHeld", 1000, false)
	on(useContext, "Use", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }, function()
		BandageController:Open()
	end)
	UserInputService.TouchTapInWorld:Connect(function(_at: Vector2, processed: boolean)
		if not processed then
			BandageController:Open()
		end
	end)

	pickContext = newContext("Bandage", 2200, true)
	local function step(by: number)
		local limbs = broken()
		local i = (picked and table.find(limbs, picked)) or 1
		picked = limbs[(i - 1 + by) % math.max(1, #limbs) + 1]
	end
	on(pickContext, "Close", { Enum.KeyCode.Tab, Enum.KeyCode.ButtonB }, function()
		BandageController:Close()
	end)
	on(pickContext, "Next", { Enum.KeyCode.DPadRight, Enum.KeyCode.DPadDown }, function()
		step(1)
	end)
	on(pickContext, "Previous", { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadUp }, function()
		step(-1)
	end)
	on(pickContext, "Pick", { Enum.KeyCode.ButtonA }, function()
		BandageController:Choose(picked)
	end)

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	RunService.PreRender:Connect(function()
		BandageController:Step()
	end)
end

return BandageController
