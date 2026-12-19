--!strict
-- Studio test tool (GAME_PROMPT 10, Phase 1): drives server cars around the oval with
-- simple look-ahead steering, and prints the server heartbeat every 30 s.
-- It sits in ServerStorage, where it never runs. To use it in a playtest, from the
-- server command bar (or a server execute):
--   local s = game.ServerStorage.Tools.OvalDriver:Clone(); s:SetAttribute("Cars", 20); s.Parent = game.ServerScriptService
-- The real traffic AI comes in Phase 2.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local VehicleMath = require(ReplicatedStorage.Shared.Logic.VehicleMath)
local Track = require(ServerStorage.Tools.BuildTestTrack)

local CAR_IDS = { "KaitoMino", "HaldenBrawler", "HaldenSentinel" }
local STRAIGHT_SPEED = 70 -- studs/s (about 44 mph)
local TURN_SPEED = 55
local LOOKAHEAD_BASE = 25
local LOOKAHEAD_PER_SPEED = 0.35

local count = (script:GetAttribute("Cars") :: number?) or 20
local o = Track.OVAL
local R, H, CZ = o.radius, o.halfStraight, o.centerZ
local straight = 2 * H
local arc = math.pi * R
local loopLength = 2 * straight + 2 * arc

-- Point and direction at distance s along the loop's center line. Travel: near straight
-- toward -X, west turn, far straight toward +X, east turn.
local OFFSET = Track.OFFSET

local function pointOnLoop(s: number): (Vector3, Vector3, boolean)
	s %= loopLength
	if s < straight then
		return Vector3.new(H - s, 0, CZ + R), Vector3.new(-1, 0, 0), false
	end
	s -= straight
	if s < arc then
		local a = s / R
		return Vector3.new(-H - math.sin(a) * R, 0, CZ + math.cos(a) * R), Vector3.new(-math.cos(a), 0, -math.sin(a)), true
	end
	s -= arc
	if s < straight then
		return Vector3.new(-H + s, 0, CZ - R), Vector3.new(1, 0, 0), false
	end
	s -= straight
	local b = s / R
	return Vector3.new(H + math.sin(b) * R, 0, CZ - math.cos(b) * R), Vector3.new(math.cos(b), 0, math.sin(b)), true
end

-- The same, moved to where the track actually is.
local function pointAt(s: number): (Vector3, Vector3, boolean)
	local p, dir, turn = pointOnLoop(s)
	return p + OFFSET, dir, turn
end

-- Wait for the game's VehicleService (same server VM, so the same module instance).
local VehicleService = require(ServerScriptService.Server.Services.VehicleService) :: any
while Workspace:FindFirstChild("Vehicles") == nil do
	task.wait(0.2)
end

local progress: { [Model]: number } = {}

local function drive(car: Model, chassis: any)
	local root = chassis.root :: BasePart
	local pos = root.Position
	local flat = Vector3.new(pos.X, 0, pos.Z)
	-- Find the closest point near where the car was last frame.
	local last = progress[car] or 0
	local best, bestDist = last, math.huge
	for ds = -20, 40, 2 do
		local p = pointAt(last + ds)
		local d = (p - flat).Magnitude
		if d < bestDist then
			best, bestDist = last + ds, d
		end
	end
	progress[car] = best % loopLength

	local speed = chassis.forwardSpeed :: number
	local target, _, _ = pointAt(best + LOOKAHEAD_BASE + LOOKAHEAD_PER_SPEED * math.max(speed, 0))
	local localTarget = root.CFrame:PointToObjectSpace(Vector3.new(target.X, pos.Y, target.Z))
	local wantDeg = math.deg(math.atan2(localTarget.X, -localTarget.Z))
	local fullLock = VehicleMath.steerAngle(1, speed, chassis.spec.maxSteer, chassis.spec.topSpeed)
	local steer = math.clamp(wantDeg / fullLock, -1, 1)

	local _, _, aheadTurn = pointAt(best + 60)
	local _, _, inTurn = pointAt(best)
	local want = if aheadTurn or inTurn then TURN_SPEED else STRAIGHT_SPEED
	local throttle = math.clamp((want - speed) * 0.15, -1, 1)
	return { throttle = throttle, steer = steer, handbrake = false }
end

for i = 1, count do
	local s = (i - 1) / count * loopLength
	local p, dir = pointAt(s)
	local car = VehicleService:Spawn(CAR_IDS[(i - 1) % #CAR_IDS + 1], CFrame.lookAt(p, p + dir), drive)
	car.Name = `Oval{i}_{car.Name}`
	progress[car] = s
end
print(`[OvalDriver] {count} cars on the oval`)

-- Server heartbeat report: median and 5th percentile over each 30 s window.
local frames: { number } = {}
local windowStart = os.clock()
RunService.Heartbeat:Connect(function(dt: number)
	table.insert(frames, 1 / dt)
	if os.clock() - windowStart >= 30 then
		table.sort(frames)
		local median = frames[math.max(1, math.floor(#frames / 2))]
		local p5 = frames[math.max(1, math.floor(#frames * 0.05))]
		local alive = 0
		for car in progress do
			if car.Parent then
				alive += 1
			end
		end
		print(string.format("[OvalDriver] server heartbeat median=%.1f Hz p5=%.1f Hz (%d frames, %d cars)", median, p5, #frames, alive))
		frames = {}
		windowStart = os.clock()
	end
end)
