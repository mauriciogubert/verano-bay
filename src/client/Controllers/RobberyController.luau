--!strict
-- RobberyController (GAME_PROMPT 7.7), the client side of robberies:
--   * Banner (top centre) while you're inside a robbery that's in progress:
--     "<LABEL> · steps left n", plus the drill timer at the bank.
--   * The bank keypad hack: the server owns the timing (Config/Robberies Hack); this
--     panel only draws the marker from the server clock and sends BankHack on a press
--     (the HACK button, Space, or ButtonA).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Robberies)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local Hack = Config.Hack
local ACCENT = Color3.fromRGB(255, 140, 0)
local PANEL = Color3.fromRGB(20, 22, 26)

local RobberyController = {}

local player = Players.LocalPlayer
local banner: TextLabel
local hackPanel: Frame
local marker: Frame
local hitsLabel: TextLabel
local hackContext: InputContext
local hackActive = false
local hackStart = 0
local hackHits = 0
local lockedUntil = 0

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function insideVolume(volume: BasePart, pos: Vector3): boolean
	local p = volume.CFrame:PointToObjectSpace(pos)
	local h = volume.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function press()
	if hackActive and Workspace:GetServerTimeNow() >= lockedUntil then
		Net.fireServer("BankHack")
	end
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Robbery"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2

	banner = Instance.new("TextLabel")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 56)
	banner.Size = UDim2.fromOffset(360, 34)
	banner.BackgroundColor3 = PANEL
	banner.BackgroundTransparency = 0.15
	banner.TextColor3 = ACCENT
	banner.Font = Enum.Font.GothamBold
	banner.TextSize = 16
	banner.Visible = false
	corner(banner, 8)
	banner.Parent = gui

	hackPanel = Instance.new("Frame")
	hackPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	hackPanel.Position = UDim2.fromScale(0.5, 0.62)
	hackPanel.Size = UDim2.fromOffset(340, 130)
	hackPanel.BackgroundColor3 = PANEL
	hackPanel.BackgroundTransparency = 0.05
	hackPanel.Visible = false
	corner(hackPanel, 10)
	hackPanel.Parent = gui

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(16, 8)
	title.Size = UDim2.new(1, -32, 0, 22)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "KEYPAD HACK: press when the marker is in the orange zone"
	title.TextScaled = true
	title.Parent = hackPanel

	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(16, 40)
	track.Size = UDim2.new(1, -32, 0, 18)
	track.BackgroundColor3 = Color3.fromRGB(50, 54, 60)
	corner(track, 4)
	track.Parent = hackPanel

	local zone = Instance.new("Frame")
	zone.Position = UDim2.fromScale(Hack.zone[1], 0)
	zone.Size = UDim2.fromScale(Hack.zone[2] - Hack.zone[1], 1)
	zone.BackgroundColor3 = ACCENT
	zone.BorderSizePixel = 0
	zone.Parent = track

	marker = Instance.new("Frame")
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0, 0.5)
	marker.Size = UDim2.new(0, 4, 1, 10)
	marker.BackgroundColor3 = Color3.new(1, 1, 1)
	marker.BorderSizePixel = 0
	marker.Parent = track

	hitsLabel = Instance.new("TextLabel")
	hitsLabel.BackgroundTransparency = 1
	hitsLabel.Position = UDim2.fromOffset(16, 72)
	hitsLabel.Size = UDim2.fromOffset(160, 44)
	hitsLabel.Font = Enum.Font.GothamBold
	hitsLabel.TextSize = 16
	hitsLabel.TextColor3 = Color3.new(1, 1, 1)
	hitsLabel.TextXAlignment = Enum.TextXAlignment.Left
	hitsLabel.Parent = hackPanel

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -16, 0, 72)
	button.Size = UDim2.fromOffset(130, 44)
	button.BackgroundColor3 = ACCENT
	button.TextColor3 = PANEL
	button.Font = Enum.Font.GothamBold
	button.TextSize = 18
	button.Text = "HACK"
	corner(button, 8)
	button.Activated:Connect(press)
	button.Parent = hackPanel

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function update()
	local t = Workspace:GetServerTimeNow()
	if hackActive then
		marker.Position = UDim2.fromScale(Hack.marker(t - hackStart), 0.5)
		local locked = t < lockedUntil
		marker.BackgroundColor3 = if locked then Color3.fromRGB(255, 80, 70) else Color3.new(1, 1, 1)
		hitsLabel.Text = if locked
			then string.format("LOCKED %d s", math.ceil(lockedUntil - t))
			else string.format("HITS %d / %d", hackHits, Hack.hitsNeeded)
	end

	-- Banner: the robbery you're standing in, if it's in progress.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local text: string? = nil
	local folder = Workspace:FindFirstChild("Map") and (Workspace :: any).Map:FindFirstChild("Robberies")
	if root and folder then
		for _, model in folder:GetChildren() do
			local volume = model:FindFirstChild("Volume")
			if
				model:GetAttribute("State") == "IN_PROGRESS"
				and volume
				and volume:IsA("BasePart")
				and insideVolume(volume, root.Position)
			then
				local label = (model:GetAttribute("Label") :: string?) or model.Name
				text = `{label}  ·  steps left {(model:GetAttribute("StepsLeft") :: number?) or 0}`
				local drill = model:GetAttribute("DrillLeft")
				if type(drill) == "number" then
					text ..= string.format("  ·  drill %d:%02d", drill // 60, drill % 60)
				end
			end
		end
	end
	banner.Visible = text ~= nil
	banner.Text = text or ""
end

function RobberyController:Start()
	build()
	hackContext = Instance.new("InputContext")
	hackContext.Name = "BankHack"
	hackContext.Priority = 950
	hackContext.Enabled = false
	hackContext.Parent = player
	local action = Instance.new("InputAction")
	action.Name = "Hit"
	action.Type = Enum.InputActionType.Bool
	for _, key in { Enum.KeyCode.Space, Enum.KeyCode.ButtonA } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = hackContext
	action.Pressed:Connect(press)

	Net.onClientEvent("HackState", function(active: boolean, start: number, hits: number, locked: number?)
		hackActive = active
		hackStart = start
		hackHits = hits
		lockedUntil = locked or 0
		hackPanel.Visible = active
		hackContext.Enabled = active
	end)
	RunService.RenderStepped:Connect(update)
end

return RobberyController
