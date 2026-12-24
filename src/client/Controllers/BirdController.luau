--!strict
-- BirdController: a bird chirps somewhere near the player now and then, by day and out of doors. Apart from the music
-- in lobbies (LobbyMusicController) it is the only sound of the surroundings: the owner wants no others
-- (docs/DECISIONS.md).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Birds = require(ReplicatedStorage.Shared.Config.Sounds.Birds)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local DAWN, DUSK = 6, 19 -- hours
local ROOF = 60 -- studs: anything this close overhead counts as being inside

local BirdController = {}
local rng = Random.new()

local function chirp()
	local camera = Workspace.CurrentCamera
	local clock = Lighting.ClockTime
	if camera == nil or clock < DAWN or clock > DUSK then
		return
	end
	local ear = camera.CFrame.Position
	if Workspace:Raycast(ear, Vector3.yAxis * ROOF) then
		return
	end
	local angle, far = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(20, 60)
	Sfx.play(Birds.chirp, ear + Vector3.new(math.cos(angle) * far, 15, math.sin(angle) * far))
end

function BirdController:Start()
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(Birds.wait.Min, Birds.wait.Max))
			chirp()
		end
	end)
end

return BirdController
