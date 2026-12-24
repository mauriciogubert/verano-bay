--!strict
-- LobbyMusicController: quiet music in lobbies (Config/Sounds/Lobbies). The nearest one plays, on this player's screen
-- only, and fades with the distance from the room or the door.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Lobbies = require(ReplicatedStorage.Shared.Config.Sounds.Lobbies)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local TICK = 0.5
local FADE_IN, FADE_OUT = 1.2, 0.8
local DOOR_FULL, DOOR_GONE = 16, 36 -- studs from a door
local WALL = 12 -- studs outside a room over which it falls silent
local STOREY = 30 -- studs above or below: another floor
local BIG = 40 -- studs: a room with a longer half side than this carries further

local LobbyMusicController = {}

local player = Players.LocalPlayer
local playing: Lobbies.Place? = nil
local handle: Sfx.Handle? = nil
local spot: Attachment? = nil

-- Where the player is: the body, or the camera without one.
local function focus(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

-- How much of its loudness a place has here, 0 to 1.
local function share(place: Lobbies.Place, at: Vector3): number
	local offset = at - place.at
	local hx, hz = place.hx, place.hz
	if hx and hz then
		if math.abs(offset.Y) >= STOREY then
			return 0
		end
		local dx, dz = math.max(math.abs(offset.X) - hx, 0), math.max(math.abs(offset.Z) - hz, 0)
		return math.clamp(1 - math.sqrt(dx * dx + dz * dz) / WALL, 0, 1)
	end
	return math.clamp((DOOR_GONE - offset.Magnitude) / (DOOR_GONE - DOOR_FULL), 0, 1)
end

local function stop()
	local h, at = handle, spot
	playing, handle, spot = nil, nil, nil
	if h then
		h:stop(FADE_OUT)
	end
	if at then
		task.delay(FADE_OUT + 0.1, function()
			at:Destroy()
		end)
	end
end

local function start(place: Lobbies.Place)
	local at = Instance.new("Attachment")
	at.Name = "LobbyMusic"
	at.Parent = Workspace.Terrain
	at.WorldPosition = place.at + Vector3.new(0, 3, 0)
	local loop = table.clone(Lobbies.tracks[place.track])
	local hx, hz = place.hx, place.hz
	if hx == nil or hz == nil then
		loop.reach = "near"
	elseif math.max(hx, hz) > BIG then
		loop.reach = "street"
	end
	playing, spot, handle = place, at, Sfx.loop(loop, at, 0)
end

local function look(at: Vector3)
	local best, loudest: Lobbies.Place? = 0.02, nil
	for _, place in Lobbies.places do
		local here = share(place, at)
		if here > best then
			best, loudest = here, place
		end
	end
	if loudest ~= playing then
		stop()
		if loudest then
			start(loudest)
		end
	end
	if handle then
		handle:volume(best, FADE_IN)
	end
end

function LobbyMusicController:Start()
	task.spawn(function()
		while true do
			local at = focus()
			if at then
				look(at)
			end
			task.wait(TICK)
		end
	end)
end

return LobbyMusicController
