--!strict
-- MovementService (combat-movement plan, group A): mirrors each client's movement state
-- and aim pitch onto its character as attributes, so other clients can pose it.
--   MoveState(state)   -> character attribute MoveState (any of Logic.Movement.names: Walk Sprint Slide
--                         Dive Prone Roll Vault Crouch WallRun Sidestep; "Mantle" is Vault + VaultKind)
--   AimPitch(pitch, lookYaw) -> character attributes AimPitch (rounded to 0.01) and LookYaw, radians
-- Wall side and step side are not sent: other clients infer them (side rays, velocity).
-- The poses are cosmetic: nothing here moves a character or gates a weapon.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Logic = require(Shared.Logic.Movement)
local Net = require(Shared.Net.Net)

type PlayerState = {
	move: string?,
	kind: string?, -- "mantle" while the Vault is a ledge climb
	pitch: number?,
}

local MovementService = {}

local states: { [Player]: PlayerState } = {}

local function liveCharacter(player: Player): Model?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character
end

local function reset(player: Player)
	states[player] = {}
	local character = player.Character
	if character then
		character:SetAttribute("MoveState", nil)
		character:SetAttribute("VaultKind", nil)
		character:SetAttribute("AimPitch", nil)
	end
end

local function onMoveState(player: Player, state: string)
	-- "Mantle" is a Vault whose clip is the ledge climb. The state stays Vault; the kind rides beside it.
	local kind = if state == "Mantle" then "mantle" else nil
	if kind ~= nil then
		state = "Vault"
	end
	if not Logic.isValidName(state) then
		return
	end
	local character = liveCharacter(player)
	if character == nil then
		return
	end
	-- A downed or jailed player can't be mid-move; the ragdoll or cell owns the body.
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		state = "Walk"
		kind = nil
	end
	local s = states[player]
	if s == nil then
		s = {}
		states[player] = s
	end
	if s.move == state and s.kind == kind then
		return
	end
	s.move = state
	s.kind = kind
	-- Kind first, so a client reading the new state already sees it.
	character:SetAttribute("VaultKind", kind)
	character:SetAttribute("MoveState", state)
end

local function onAimPitch(player: Player, pitch: number, lookYaw: number)
	local character = liveCharacter(player)
	if character == nil then
		return
	end
	local rounded = math.round(pitch * 100) / 100
	local s = states[player]
	if s == nil then
		s = {}
		states[player] = s
	end
	if s.pitch ~= rounded then
		s.pitch = rounded
		character:SetAttribute("AimPitch", rounded)
	end
	local yaw = math.round(lookYaw * 25) / 25
	if character:GetAttribute("LookYaw") ~= yaw then
		character:SetAttribute("LookYaw", yaw)
	end
end

function MovementService:Init()
	Net.onServerEvent("MoveState", onMoveState)
	Net.onServerEvent("AimPitch", onAimPitch)

	local function setup(player: Player)
		states[player] = {}
		player.CharacterAdded:Connect(function()
			reset(player)
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
	end)
end

return MovementService
