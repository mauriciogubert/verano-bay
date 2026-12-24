--!strict
-- PhoneLifeController: the phone outside the phone. The dark screen of a ride, the blue glow on a car that came for you, the
-- call that goes on while the phone is in the pocket, and chat lines that come down the line instead of across the street.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local PhoneFolder = script.Parent.Parent:WaitForChild("Phone")
local Kit = require(PhoneFolder:WaitForChild("Kit"))
local Line = require(PhoneFolder:WaitForChild("Line"))

local BLUE = Color3.fromRGB(64, 156, 255)
local player = Players.LocalPlayer
local PhoneLifeController = {}

local function fade(gui: ScreenGui)
	local black = Instance.new("Frame")
	black.Name = "Dark"
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.Size = UDim2.fromScale(1, 1)
	black.Parent = gui
	player:GetAttributeChangedSignal("RideFade"):Connect(function()
		local on = player:GetAttribute("RideFade") == true
		TweenService
			:Create(black, TweenInfo.new(if on then 0.6 else 1), { BackgroundTransparency = if on then 0 else 1 })
			:Play()
	end)
end

-- A pill at the top while somebody is on the line.
local function pill(gui: ScreenGui, phone: any)
	local b = Instance.new("TextButton")
	b.Name = "OnCall"
	b.AnchorPoint = Vector2.new(0.5, 0)
	b.Position = UDim2.new(0.5, 0, 0, 14)
	b.Size = UDim2.fromOffset(250, 40)
	b.BackgroundColor3 = Color3.fromRGB(26, 122, 72)
	b.BorderSizePixel = 0
	b.Text = ""
	b.Visible = false
	Kit.round(b, 20)
	Kit.icon(b, Art.apps.call, UDim2.fromOffset(7, 6), 28)
	local label =
		Kit.text(b, "", 16, { font = Kit.BOLD, at = UDim2.fromOffset(42, 9), size = UDim2.new(1, -56, 0, 22) })
	b.Parent = gui
	b.Activated:Connect(function()
		phone.openApp("call")
	end)
	Kit.tapped(b)
	RunService.Heartbeat:Connect(function()
		local on = Line.state == "talking" and not phone.isOpen("call")
		b.Visible = on
		if on then
			label.Text = `{Line.name}, {Kit.clock(os.clock() - Line.since)}`
		end
	end)
end

local function glow()
	local h = Instance.new("Highlight")
	h.Name = "RideGlow"
	h.FillColor, h.OutlineColor = BLUE, BLUE
	h.FillTransparency = 0.7
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Enabled = false
	h.Parent = player:WaitForChild("PlayerGui")
	while true do
		task.wait(0.3)
		local mine: Model? = nil
		local folder = Workspace:FindFirstChild("Vehicles")
		for _, car in if folder then folder:GetChildren() else {} do
			if car:GetAttribute("RideFor") == player.UserId and car:IsA("Model") then
				mine = car
				break
			end
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = if humanoid then humanoid.SeatPart else nil
		h.Adornee = if mine then mine:FindFirstChild("Skin") or mine else nil
		h.Enabled = mine ~= nil and not (seat ~= nil and seat:IsDescendantOf(mine :: Model))
		for _, thing in Workspace:GetChildren() do
			if
				thing.Name == "HustlePackage"
				and thing:IsA("BasePart")
				and thing:GetAttribute("For") ~= player.UserId
			then
				thing:Destroy() -- somebody else's errand, on this screen only
			end
		end
	end
end

local function chat()
	local channels = TextChatService:WaitForChild("TextChannels", 30)
	local general = channels and channels:WaitForChild("RBXGeneral", 30)
	if general and general:IsA("TextChannel") then
		general.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
			local from = message.TextSource
			local other = player:GetAttribute("OnCall")
			if from == nil or other == nil or (from.UserId ~= other and from.UserId ~= player.UserId) then
				return nil
			end
			local props = Instance.new("TextChatMessageProperties")
			props.PrefixText = `<font color="#54d98c">[Phone]</font> {message.PrefixText}`
			return props
		end
	end
	local bubbles = TextChatService:FindFirstChildOfClass("BubbleChatConfiguration")
	if bubbles then
		bubbles.MaxDistance = 80
		bubbles.MinimizeDistance = 55
	end
end

function PhoneLifeController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhoneLife"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 9
	gui.Parent = player:WaitForChild("PlayerGui")
	local phone = (require :: any)(script.Parent.PhoneController).phone
	fade(gui)
	pill(gui, phone)
	task.spawn(glow)
	task.spawn(chat)
end

return PhoneLifeController
