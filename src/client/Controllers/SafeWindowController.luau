--!strict
-- SafeWindowController: the glass flying when a safehouse window breaks (tag SafeWindow, attribute Broken, both
-- SafeDoorService's). Only drawn: the opening itself is the server's.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local NEAR = 260 -- studs from the camera
local PIECES = 22
local SECONDS = 5
local CRASH = "rbxassetid://9116546593" -- the car crash of VehicleFxController, played faster

local SafeWindowController = {}
local watched: { [Instance]: RBXScriptConnection } = {}

local function sound(pane: BasePart)
	local host = Instance.new("Part")
	host.Name = "GlassSound"
	host.Size = Vector3.one
	host.CFrame = pane.CFrame
	host.Transparency = 1
	host.Anchored, host.CanCollide, host.CanQuery, host.CanTouch = true, false, false, false
	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = host
	local player = Instance.new("AudioPlayer")
	player.Asset = CRASH
	player.Volume = 0.9
	player.PlaybackSpeed = 1.8
	player.Parent = host
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = player, emitter
	wire.Parent = host
	host.Parent = Workspace
	player:Play()
	Debris:AddItem(host, SECONDS)
end

local function burst(pane: BasePart)
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - pane.Position).Magnitude > NEAR then
		return
	end
	sound(pane)
	local size = pane.Size
	for _ = 1, PIECES do
		local piece = Instance.new("Part")
		piece.Name = "GlassPiece"
		piece.Size = Vector3.new(0.15 + math.random() * 0.5, 0.15 + math.random() * 0.6, 0.08)
		piece.Color = Color3.fromRGB(190, 226, 242)
		piece.Material = Enum.Material.Glass
		piece.Transparency = 0.35
		piece.CastShadow, piece.CanQuery, piece.CanTouch, piece.CanCollide = false, false, false, false
		local at = Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.5) * size.Y, 0)
		piece.CFrame = pane.CFrame * CFrame.new(at) * CFrame.Angles(0, 0, math.random() * 6)
		piece.Parent = Workspace
		-- Both ways, most of it into the room.
		local out = (math.random() - 0.25) * 14
		piece.AssemblyLinearVelocity = pane.CFrame:VectorToWorldSpace(Vector3.new(at.X, 3 + math.random() * 5, out))
		piece.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random()) * 18
		task.delay(0.12, function()
			piece.CanCollide = true -- off the frame first, then onto the floor
		end)
		Debris:AddItem(piece, SECONDS - math.random() * 2)
	end
end

local function add(window: Instance)
	if watched[window] then
		return
	end
	watched[window] = window:GetAttributeChangedSignal("Broken"):Connect(function()
		local pane = window:FindFirstChild("Pane")
		if window:GetAttribute("Broken") == true and pane and pane:IsA("BasePart") then
			burst(pane)
		end
	end)
end

function SafeWindowController:Start()
	for _, window in CollectionService:GetTagged("SafeWindow") do
		add(window)
	end
	CollectionService:GetInstanceAddedSignal("SafeWindow"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("SafeWindow"):Connect(function(window)
		local connection = watched[window]
		if connection then
			connection:Disconnect()
			watched[window] = nil
		end
	end)
end

return SafeWindowController
