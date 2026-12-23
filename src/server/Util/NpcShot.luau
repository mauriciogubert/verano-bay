--!strict
-- Tells nearby clients that an NPC fired, so they see the flash and the bullet (EffectsController). taser: a wire instead.

local Players = game:GetService("Players")
local Net = require(game:GetService("ReplicatedStorage").Shared.Net.Net)

local NpcShot = {}
local rng = Random.new()

-- hit: whether it finds `at`; a miss goes past it.
function NpcShot.show(from: Vector3, at: Vector3, hit: boolean, kind: string?)
	local to = at
	if not hit then
		local side = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 0.8), rng:NextNumber(-1, 1)) * 3.4
		to = at + side
		to += (to - from).Unit * 18
	end
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - from).Magnitude < 420 then
			Net.fireClient("NpcShotFx", player, from, to, kind or "gun")
		end
	end
end

return NpcShot
