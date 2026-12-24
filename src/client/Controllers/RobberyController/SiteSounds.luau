--!strict
-- What the robbery sites sound like to whoever is near, from their MapBlips entries: the burglar alarm, the bank's
-- drill and its jams, the vault door, the jewelers' lasers. And, for the robbers, the clock running out.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Heists = require(ReplicatedStorage.Shared.Config.Sounds.Heists)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local STEP = 0.5
local ALARM_RANGE = 600
local DRILL_RANGE = 280
local LASER_RANGE = 90
local TRIP_RANGE = 14 -- studs from the lasers' pivot at which being hurt is their doing
local LAST_SECONDS = 10

type Looping = { handle: Sfx.Handle, spot: Attachment }

local SiteSounds = {}

local player = Players.LocalPlayer
local alarms: { [Instance]: Looping } = {}
local drills: { [Instance]: Looping } = {}
local lasers: { [Instance]: Looping } = {}
local drilling: { [Instance]: boolean } = {} -- the drill was on at the last look
local jammed: { [Instance]: boolean } = {}
local ticked = 0

-- A part inside the site's model; nil while it is streamed out.
local function part(blip: Instance, name: string): BasePart?
	local id = blip:GetAttribute("RobberyId")
	for _, model in CollectionService:GetTagged("Robbery") do
		if model.Name == id then
			local found = model:FindFirstChild(name, true)
			return if found and found:IsA("BasePart") then found else nil
		end
	end
	return nil
end

local function keep(list: { [Instance]: Looping }, blip: Instance, loop: Sounds.Loop, at: Vector3?)
	local running = list[blip]
	if at == nil then
		if running then
			list[blip] = nil
			running.handle:stop(0.3)
			task.delay(0.4, running.spot.Destroy, running.spot)
		end
	elseif running then
		running.spot.WorldPosition = at -- the train moves
	else
		local spot = Instance.new("Attachment")
		spot.Name = "SiteSound"
		spot.Parent = Workspace.Terrain
		spot.WorldPosition = at
		list[blip] = { handle = Sfx.loop(loop, spot), spot = spot }
	end
end

local function look(blip: Instance, eye: Vector3)
	local at = blip:GetAttribute("Position")
	if typeof(at) ~= "Vector3" then
		return
	end
	local distance = (at - eye).Magnitude
	local state = blip:GetAttribute("State")
	local busy = state == "IN_PROGRESS"

	local ringing = busy and blip:GetAttribute("Alarm") == true and distance < ALARM_RANGE
	keep(alarms, blip, Heists.burglarAlarm, if ringing then at else nil)

	local on = busy and type(blip:GetAttribute("DrillLeft")) == "number"
	local stuck = on and blip:GetAttribute("Objective") == "jammed"
	local mount = if distance < DRILL_RANGE and (on or drilling[blip]) then part(blip, "DrillMount") else nil
	if mount then
		if stuck and not jammed[blip] then
			Sfx.play(Heists.drillJam, mount.Position)
		elseif not on and busy then
			Sfx.play(Heists.vaultOpen, mount.Position)
		end
	end
	keep(drills, blip, Heists.bankDrill, if mount and on and not stuck then mount.Position else nil)
	drilling[blip], jammed[blip] = on, stuck

	local live = (state == "OPEN" or busy) and blip:GetAttribute("RobberyKind") == "Jewelry"
	local pivot = if live and distance < LASER_RANGE then part(blip, "LaserPivot") else nil
	keep(lasers, blip, Heists.laserHum, if pivot then pivot.Position else nil)
end

local function clock(blip: Instance)
	if blip:GetAttribute("RobberyId") ~= player:GetAttribute("HeistSite") then
		return
	end
	local ends = blip:GetAttribute("EndsAt")
	if type(ends) == "number" and ends > 0 then
		local left = math.ceil(ends - Workspace:GetServerTimeNow())
		if left >= 1 and left <= LAST_SECONDS and left ~= ticked then
			ticked = left
			Sfx.flat(Heists.tick)
		end
	end
end

local function update()
	local camera = Workspace.CurrentCamera
	local folder = ReplicatedStorage:FindFirstChild("MapBlips")
	if camera == nil or folder == nil then
		return
	end
	for _, blip in folder:GetChildren() do
		if blip:GetAttribute("RobberyId") ~= nil then
			look(blip, camera.CFrame.Position)
			clock(blip)
		end
	end
end

local function hurt()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	for _, running in lasers do
		if (running.spot.WorldPosition - root.Position).Magnitude < TRIP_RANGE then
			Sfx.play(Heists.laserTrip, root.Position)
			return
		end
	end
end

function SiteSounds.start()
	player:GetAttributeChangedSignal("HurtAt"):Connect(hurt)
	task.spawn(function()
		while true do
			update()
			task.wait(STEP)
		end
	end)
end

return SiteSounds
