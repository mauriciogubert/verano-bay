--!strict
-- Spawns a player as an R6 body (the movement animations are R6 only), whatever the game's avatar settings say, and has
-- LookService make it: the player's own Roblox avatar.
-- Replaces Player:LoadCharacter(), so it also does what that did for us: copies StarterCharacterScripts,
-- picks a SpawnLocation (team-aware) and replaces the old character.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local R6Character = {}

-- Set by LookService: the player's avatar as a new body. Set by SafehouseService: where they wake up, if anywhere.
R6Character.body = nil :: ((player: Player) -> Model)?
R6Character.home = nil :: ((player: Player) -> CFrame?)?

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

-- Builds, places and assigns a new R6 character for `player`. Yields. Errors propagate.
function R6Character.spawn(player: Player): Model
	local model = if R6Character.body
		then R6Character.body(player)
		else Players:CreateHumanoidModelFromDescription(
			Instance.new("HumanoidDescription"),
			Enum.HumanoidRigType.R6
		)
	model.Name = player.Name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayName = player.DisplayName
	end
	for _, child in StarterPlayer.StarterCharacterScripts:GetChildren() do
		child:Clone().Parent = model
	end
	model:PivotTo((R6Character.home and R6Character.home(player)) or spawnCFrame(player))
	local old = player.Character
	player.Character = model
	model.Parent = Workspace
	if old ~= nil and old ~= model then
		old:Destroy()
	end
	return model
end

return R6Character
