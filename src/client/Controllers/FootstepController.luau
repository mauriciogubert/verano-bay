--!strict
-- FootstepController: no footsteps (the owner's wish). Roblox puts its own sounds on every player's character, on each
-- client; the two made of footsteps, running and climbing, are kept silent. Jumping, landing and swimming stay.

local Players = game:GetService("Players")

local SILENT = { "Running", "Climbing" }

local FootstepController = {}

local function hush(root: Instance)
	local function check(child: Instance)
		if child:IsA("Sound") and table.find(SILENT, child.Name) then
			child.Volume = 0
		end
	end
	root.ChildAdded:Connect(check)
	for _, child in root:GetChildren() do
		check(child)
	end
end

local function onCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root then
		hush(root)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function FootstepController:Start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return FootstepController
