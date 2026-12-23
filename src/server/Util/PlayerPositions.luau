--!strict
-- Where the players are, for traffic and pedestrian spawning, promotion and despawn
-- rules. Includes virtual players registered by tools/LoadTest, so a load test
-- exercises the same code paths as 30 real players.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

export type Viewer = { position: Vector3, velocity: Vector3, player: Player? }

local PlayerPositions = {}

local virtualViewers: { [string]: () -> (Vector3, Vector3) } = {}
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include
local sightParamsReady = false
-- Houses people can go into and shut (SafeDoorService): their walls, doors and unbroken windows.
local homes: { Instance } = {}
local homeParams = RaycastParams.new()
homeParams.FilterType = Enum.RaycastFilterType.Include

-- Character or, when seated, the car's root.
function PlayerPositions.of(player: Player): (Vector3?, Vector3?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil then
		return nil, nil
	end
	local seat = humanoid.SeatPart
	local body = if seat then seat.AssemblyRootPart or root else root
	return (body :: BasePart).Position, (body :: BasePart).AssemblyLinearVelocity
end

function PlayerPositions.all(): { Viewer }
	local list: { Viewer } = {}
	for _, player in Players:GetPlayers() do
		local pos, vel = PlayerPositions.of(player)
		if pos and vel then
			table.insert(list, { position = pos, velocity = vel, player = player })
		end
	end
	for _, getter in virtualViewers do
		local pos, vel = getter()
		table.insert(list, { position = pos, velocity = vel, player = nil })
	end
	return list
end

function PlayerPositions.setVirtual(id: string, getter: (() -> (Vector3, Vector3))?)
	virtualViewers[id] = getter
end

function PlayerPositions.virtualCount(): number
	local n = 0
	for _ in virtualViewers do
		n += 1
	end
	return n
end

-- Distance from point to the nearest viewer (math.huge if none).
function PlayerPositions.nearestDistance(point: Vector3, viewers: { Viewer }?): number
	local best = math.huge
	for _, v in viewers or PlayerPositions.all() do
		best = math.min(best, (v.position - point).Magnitude)
	end
	return best
end

-- Line of sight is blocked only by buildings (each district's Blocks folder) and the
-- Lockup walls, so cars and people never hide anything.
local function blockers(): boolean
	if sightParamsReady then
		return true
	end
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		return false
	end
	local list: { Instance } = {}
	for _, district in map:GetChildren() do
		local blocks = district:FindFirstChild("Blocks")
		if blocks then
			table.insert(list, blocks)
		end
	end
	local lockup = map:FindFirstChild("Lockup")
	if lockup then
		table.insert(list, lockup)
	end
	if #list == 0 then
		return false
	end
	sightParams.FilterDescendantsInstances = list
	sightParamsReady = true
	return true
end

function PlayerPositions.addHome(home: Instance)
	table.insert(homes, home)
	homeParams.FilterDescendantsInstances = homes
end

-- Whether the wall, shut door or whole window of one of those houses stands between two points.
function PlayerPositions.walled(from: Vector3, to: Vector3): boolean
	return #homes > 0 and Workspace:Raycast(from, to - from, homeParams) ~= nil
end

-- throughHomes: look through the houses too (they have windows), for what must not pop up in front of somebody.
function PlayerPositions.hasSight(from: Vector3, to: Vector3, throughHomes: boolean?): boolean
	local a = from + Vector3.new(0, 5, 0)
	local b = to + Vector3.new(0, 3, 0)
	if not throughHomes and PlayerPositions.walled(a, b) then
		return false
	end
	return not blockers() or Workspace:Raycast(a, b - a, sightParams) == nil
end

-- Can any viewer within `range` see the point?
function PlayerPositions.canAnyoneSee(point: Vector3, range: number, viewers: { Viewer }?): boolean
	for _, v in viewers or PlayerPositions.all() do
		if (v.position - point).Magnitude <= range and PlayerPositions.hasSight(v.position, point, true) then
			return true
		end
	end
	return false
end

return PlayerPositions
