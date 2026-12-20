--!strict
-- Spawns a player as an R6 character built from their own avatar, whatever the game's avatar settings
-- say (decided 2026-12-20: Studio kept spawning R15, and the movement animations are R6 only).
-- Replaces Player:LoadCharacter(), so it also does what that did for us: copies StarterCharacterScripts,
-- picks a SpawnLocation (team-aware) and replaces the old character.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local R6Character = {}

local descriptions: { [number]: HumanoidDescription } = {}

-- The player's avatar description, fetched once per user. Test players (UserId <= 0) and failed
-- fetches get the default look.
local function descriptionFor(player: Player): HumanoidDescription
	local cached = descriptions[player.UserId]
	if cached ~= nil then
		return cached
	end
	local desc: HumanoidDescription? = nil
	if player.UserId > 0 then
		local ok, result = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(player.UserId)
		end)
		if ok then
			desc = result
		else
			warn(`[R6Character] avatar fetch failed for {player.Name}: {result}`)
		end
	end
	local final = desc or Instance.new("HumanoidDescription")
	descriptions[player.UserId] = final
	return final
end

-- A random enabled SpawnLocation this player may use, as LoadCharacter would choose.
local function spawnCFrame(player: Player): CFrame
	local choices: { SpawnLocation } = {}
	for _, inst in Workspace:GetDescendants() do
		if inst:IsA("SpawnLocation") and inst.Enabled then
			if inst.Neutral or (player.Team ~= nil and inst.TeamColor == player.TeamColor) then
				table.insert(choices, inst)
			end
		end
	end
	if #choices == 0 then
		return CFrame.new(0, 10, 0)
	end
	local spot = choices[math.random(1, #choices)]
	local _, yaw, _ = spot.CFrame:ToOrientation()
	return CFrame.new(spot.Position + Vector3.new(0, spot.Size.Y / 2 + 3, 0)) * CFrame.Angles(0, yaw, 0)
end

-- Builds, places and assigns a new R6 character for `player`. Yields (avatar fetch). Errors propagate.
function R6Character.spawn(player: Player): Model
	local model = Players:CreateHumanoidModelFromDescription(descriptionFor(player), Enum.HumanoidRigType.R6)
	model.Name = player.Name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayName = player.DisplayName
	end
	for _, child in StarterPlayer.StarterCharacterScripts:GetChildren() do
		child:Clone().Parent = model
	end
	model:PivotTo(spawnCFrame(player))
	local old = player.Character
	player.Character = model
	model.Parent = Workspace
	if old ~= nil and old ~= model then
		old:Destroy()
	end
	return model
end

function R6Character.forget(player: Player)
	descriptions[player.UserId] = nil
end

return R6Character
