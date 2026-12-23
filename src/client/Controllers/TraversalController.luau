--!strict
-- Client side of TraversalService: when a climber clips on to a rope, the camera turns to face the building. Prompts
-- only show for parts on screen, so without this the window prompts never appear for a player looking the other way.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local TraversalController = {}

local player = Players.LocalPlayer

local function faceWall()
	if player:GetAttribute("Rappelling") ~= true then
		return
	end
	task.wait(0.1) -- the server's pivot arrives after the attribute
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if root and camera then
		local eye = root.CFrame * CFrame.new(3, 3, 12)
		camera.CFrame = CFrame.lookAt(eye.Position, (root.CFrame * CFrame.new(0, 0, -6)).Position)
	end
end

function TraversalController:Start()
	player:GetAttributeChangedSignal("Rappelling"):Connect(faceWall)
end

return TraversalController
