--!strict
-- MusicController: music inside buildings (Config/Sounds/Music). Only the nearest place plays, on this player's screen
-- alone, and it fades with the distance from the room or the door.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Music = require(ReplicatedStorage.Shared.Config.Sounds.Music)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local TICK = 0.5
local FADE_IN, FADE_OUT = 1.2, 0.8
local DOOR_FULL, DOOR_GONE = 16, 36 -- studs from a door
local WALL = 12 -- studs outside a room over which it falls silent
local STOREY = 30 -- studs above or below: another floor
local BIG = 40 -- studs: a room with a longer half side than this carries further
local STAY = 0.15 -- how much louder another place must be to take over

type Spot = { place: Music.Place, at: CFrame }

local MusicController = {}

local player = Players.LocalPlayer
local spots: { Spot } = {}
local playing: Spot? = nil
local handle: Sfx.Handle? = nil
local holder: Attachment? = nil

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
local function share(spot: Spot, at: Vector3): number
	local offset = spot.at:PointToObjectSpace(at)
	local hx, hz = spot.place.hx, spot.place.hz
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
	local h, at = handle, holder
	playing, handle, holder = nil, nil, nil
	if h then
		h:stop(FADE_OUT)
	end
	if at then
		task.delay(FADE_OUT + 0.1, function()
			at:Destroy()
		end)
	end
end

local function start(spot: Spot)
	local at = Instance.new("Attachment")
	at.Name = "Music"
	at.Parent = Workspace.Terrain
	at.WorldPosition = spot.at.Position + Vector3.new(0, 3, 0)
	local loop = table.clone(Music.tracks[spot.place.track])
	local hx, hz = spot.place.hx, spot.place.hz
	if hx == nil or hz == nil then
		loop.reach = "near"
	elseif math.max(hx, hz) > BIG then
		loop.reach = "street"
	end
	playing, holder, handle = spot, at, Sfx.loop(loop, at, 0)
end

local function look(at: Vector3)
	local loudest: Spot? = nil
	local best, heard = 0.02, 0
	for _, spot in spots do
		local here = share(spot, at)
		local rank = if spot == playing and here > 0.02 then here + STAY else here
		if rank > best then
			best, heard, loudest = rank, here, spot
		end
	end
	if loudest ~= playing then
		stop()
		if loudest then
			start(loudest)
		end
	end
	if handle and loudest then
		handle:volume(heard * loudest.place.level, FADE_IN)
	end
end

function MusicController:Start()
	for _, place in Music.list() do
		local at = CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, math.rad(place.yaw), 0)
		table.insert(spots, { place = place, at = at })
	end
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

return MusicController
