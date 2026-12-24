--!strict
-- TrainSoundController: the freight train (tag HeistTrain) and its level crossings, from where its cars are on this
-- client (Config/Sounds/Places). Engine and wheels by speed, the horn before a crossing and on leaving a station, the
-- bell while a crossing is closed, brakes coming into a station. A train that is streamed out makes no sound.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Places = require(ReplicatedStorage.Shared.Config.Sounds.Places)
local Railway = require(ReplicatedStorage.Shared.Config.Railway)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local TICK = 0.25
local HEARD = 1200 -- studs from the camera: further off, the loops stop
local BELL_HEARD = 500
local HORN_AT = 260 -- studs before a crossing
local BRAKE_AT = 190 -- studs before a station

local CROSSINGS: { Vector3 } = {}
for _, c in City.CROSSINGS do
	table.insert(CROSSINGS, Vector3.new(c[1], 4, c[2]))
end
for _, c in Railway.CROSSINGS do
	table.insert(CROSSINGS, Vector3.new(c.at[1], 4, c.at[2]))
end

type Bell = { handle: Sfx.Handle, spot: Attachment }

local TrainSoundController = {}

local engine: Sfx.Handle? = nil
local wheels: { Sfx.Handle } = {}
local roots: { BasePart } = {} -- the locomotive, the vault car, the caboose
local lastAt: Vector3? = nil
local speed = 0
local stood = false -- it has been standing since it last ran
local braked = false
local toCrossing: { [number]: number } = {}
local horned: { [number]: boolean } = {}
local bells: { [number]: Bell } = {}

local function quiet()
	if engine then
		engine:stop(0.5)
		engine = nil
	end
	for _, handle in wheels do
		handle:stop(0.5)
	end
	table.clear(wheels)
end

local function ring(i: number, on: boolean)
	local bell = bells[i]
	if on and bell == nil then
		local spot = Instance.new("Attachment")
		spot.Name = "CrossingBell"
		spot.Parent = Workspace.Terrain
		spot.WorldPosition = CROSSINGS[i] + Vector3.new(0, 8, 0)
		bells[i] = { handle = Sfx.loop(Places.train.bell, spot), spot = spot }
	elseif not on and bell then
		bells[i] = nil
		bell.handle:stop()
		bell.spot:Destroy()
	end
end

local function lost()
	quiet()
	for i in CROSSINGS do
		ring(i, false)
	end
	table.clear(roots)
	table.clear(toCrossing)
	table.clear(horned)
	lastAt = nil
	speed, stood, braked = 0, false, false
end

local function find(): boolean
	local loco = roots[1]
	if loco and loco:IsDescendantOf(Workspace) then
		return true
	end
	local model = CollectionService:GetTagged("HeistTrain")[1]
	if model == nil or not model:IsDescendantOf(Workspace) then
		return false
	end
	local found: { BasePart } = {}
	for _, name in { "RootLoco", "RootVault", "RootCaboose" } do
		local part = model:FindFirstChild(name, true)
		if part == nil or not part:IsA("BasePart") then
			return false
		end
		table.insert(found, part)
	end
	lost()
	roots = found
	return true
end

local function running(loco: BasePart, caboose: BasePart)
	local share = math.clamp(speed / Railway.SPEED, 0, 1)
	local motor = engine or Sfx.loop(Places.train.engine, loco, 0)
	engine = motor
	motor:volume(0.55 + 0.45 * share, 0.3)
	motor:pitch(0.6 + 0.25 * share)
	if speed < 1 then
		for _, handle in wheels do
			handle:stop(0.5)
		end
		table.clear(wheels)
		return
	end
	if #wheels == 0 then
		wheels = { Sfx.loop(Places.train.wheels, loco, 0), Sfx.loop(Places.train.wheels, caboose, 0) }
	end
	for _, handle in wheels do
		handle:volume(math.clamp(share * 1.4, 0, 1), 0.3)
		handle:pitch(0.55 + 0.6 * share)
	end
end

local function crossings(loco: Vector3, vault: Vector3, camera: Vector3)
	for i, at in CROSSINGS do
		local d = Vector3.new(at.X - loco.X, 0, at.Z - loco.Z).Magnitude
		local before = toCrossing[i]
		toCrossing[i] = d
		if before and d < before and d < HORN_AT and speed > 4 and not horned[i] then
			horned[i] = true
			Sfx.play(Places.train.horn, loco)
		elseif d > HORN_AT + 150 then
			horned[i] = false
		end
		-- The same rule as the traffic's: a moving train close by closes a crossing.
		local closed = speed > 1
			and math.abs(vault.X - at.X) < Railway.CROSSING_CLEAR
			and math.abs(vault.Z - at.Z) < 120
		ring(i, closed and (camera - at).Magnitude < BELL_HEARD)
	end
end

local function stations(loco: Vector3, vault: Vector3, before: number)
	local left = math.huge
	for _, s in Railway.STATIONS do
		left = math.min(left, Vector3.new(s[1] - vault.X, 0, s[2] - vault.Z).Magnitude)
	end
	if not braked and speed < before - 0.5 and speed > 6 and left < BRAKE_AT then
		braked = true
		Sfx.play(Places.train.brakes, loco)
	end
	if speed < 0.5 and before >= 0.5 then
		stood = true
		Sfx.play(Places.train.air, loco)
	elseif speed > 1.5 and stood then
		stood, braked = false, false
		Sfx.play(Places.train.couplings, vault)
		Sfx.play(Places.train.horn, loco)
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil or not find() then
		lost()
		return
	end
	local loco, vault, caboose = roots[1], roots[2], roots[3]
	local at = vault.Position
	local last = lastAt
	lastAt = at
	if last == nil then
		return
	end
	-- From how far the car has come: it holds for a body this client does not simulate. A jump is not speed.
	local before = speed
	local moved = (at - last).Magnitude / dt
	if moved < Railway.SPEED * 2 then
		speed += (moved - speed) * 0.5
	end
	local eye = camera.CFrame.Position
	if (eye - loco.Position).Magnitude < HEARD then
		running(loco, caboose)
		stations(loco.Position, at, before)
	else
		quiet()
	end
	crossings(loco.Position, at, eye)
end

function TrainSoundController:Start()
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(TICK)
			local now = os.clock()
			step(now - last)
			last = now
		end
	end)
end

return TrainSoundController
