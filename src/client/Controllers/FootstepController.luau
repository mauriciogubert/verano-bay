--!strict
-- FootstepController: no footsteps (the owner's wish). Roblox puts its own sounds on every player's character, on each
-- client; the ones of footsteps (running and climbing) are kept silent. So are your own jumps, landings, splashes and falls:
-- AnimController and PlaceSoundController play the game's own.

local Players = game:GetService("Players")

local SILENT = { "Running", "Climbing" }
local SILENT_ME = { "Jumping", "Landing", "Splash", "Swimming", "FreeFalling" }

local FootstepController = {}

local function hush(root: Instance, mine: boolean)
	local function check(child: Instance)
		if not child:IsA("Sound") then
			return
		end
		if table.find(SILENT, child.Name) or (mine and table.find(SILENT_ME, child.Name)) then
			child.Volume = 0
			-- Roblox's script sets the volume of some of them again as they play.
			child:GetPropertyChangedSignal("Volume"):Connect(function()
				if child.Volume ~= 0 then
					child.Volume = 0
				end
			end)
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
		hush(root, character == Players.LocalPlayer.Character)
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
