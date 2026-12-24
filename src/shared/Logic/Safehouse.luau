--!strict
-- Safehouses: who may open and lock the front door, when it unlocks again, when glass is put back, and the way in and
-- out for somebody on foot. Positions are in the house's own space: middle of the floor, front (door, windows) at -Z.
local Safehouse = {}

Safehouse.EMPTY_SECONDS = 8 -- a locked house with nobody home unlocks after this
Safehouse.LATCH_SECONDS = 4 -- a locked door that was opened shuts behind whoever did
Safehouse.MEND_SECONDS = 120 -- a broken window is glass again after this ...
Safehouse.MEND_NEAR = 45 -- ... once nobody is this close
Safehouse.WARN_SECONDS = 4 -- between the officers gathering outside and the first shot at the glass
Safehouse.KNOWN_NEAR = 40 -- last seen this close to the walls, the police know which house it is

Safehouse.FRONT = -20.45 -- the middle of the front wall
Safehouse.ROOM = -18 -- past this somebody is in the room, not in the doorway or on the sill
Safehouse.OUT = -25 -- standing in front of an opening
Safehouse.IN = -16.2 -- standing behind it

local WALL_X, WALL_Z = 24.4, 20.2
local BLOCK_X, BLOCK_Z = 26.5, 22.5 -- nobody walks closer to the walls than this ...
local CORNER_X, CORNER_Z = 29, 25 -- ... and the corners are walked round here
-- The bed behind the right-hand windows: people pass it on its left, between these two depths.
local BED_SIDE, BED_NEAR, BED_FAR = 12.2, -13.5, -6
local LINE = 1.6 -- this close to an opening's middle line they can go straight through

export type Who = { inside: boolean, home: boolean, crew: boolean, police: boolean }

function Safehouse.mayOpen(locked: boolean, who: Who): boolean
	return not locked or who.inside or (not who.police and (who.home or who.crew))
end

function Safehouse.mayLock(who: Who): boolean
	return not who.police and (who.inside or who.home or who.crew)
end

-- emptyFor: seconds since the last person who is not police left, nil while somebody is home.
function Safehouse.unlocks(emptyFor: number?): boolean
	return emptyFor ~= nil and emptyFor >= Safehouse.EMPTY_SECONDS
end

function Safehouse.mends(brokenFor: number, nearest: number): boolean
	return brokenFor >= Safehouse.MEND_SECONDS and nearest > Safehouse.MEND_NEAR
end

function Safehouse.inside(p: Vector3): boolean
	return math.abs(p.X) < WALL_X and math.abs(p.Z) < WALL_Z and p.Y > -2 and p.Y < 15
end

-- Studs from the walls, 0 inside them.
function Safehouse.distance(p: Vector3): number
	local dx, dz = math.max(0, math.abs(p.X) - WALL_X), math.max(0, math.abs(p.Z) - WALL_Z)
	return math.sqrt(dx * dx + dz * dz)
end

-- Whether the police know somebody is in there: they see them, or last did right by the house.
function Safehouse.known(seen: boolean, last: Vector3?): boolean
	return seen or (last ~= nil and Safehouse.distance(last) <= Safehouse.KNOWN_NEAR)
end

-- Whether the straight line from a to b runs through the house (seen from above).
local function crosses(a: Vector3, b: Vector3): boolean
	local from, to = 0, 1
	for _, axis in { { a.X, b.X, BLOCK_X }, { a.Z, b.Z, BLOCK_Z } } do
		local start, delta, half = axis[1], axis[2] - axis[1], axis[3]
		if math.abs(delta) < 1e-6 then
			if math.abs(start) >= half then
				return false
			end
			continue
		end
		local t1, t2 = (-half - start) / delta, (half - start) / delta
		from, to = math.max(from, math.min(t1, t2)), math.min(to, math.max(t1, t2))
	end
	return from < to
end

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

-- The next point to walk to from p, outside, on the way to goal, also outside, without walking into the walls.
function Safehouse.around(p: Vector3, goal: Vector3): Vector3
	local dx, dz = BLOCK_X - math.abs(p.X), BLOCK_Z - math.abs(p.Z)
	if dx > 0 and dz > 0 then -- up against a wall: step away from it first
		if dx < dz then
			return Vector3.new(if p.X < 0 then -CORNER_X else CORNER_X, p.Y, p.Z)
		end
		return Vector3.new(p.X, p.Y, if p.Z < 0 then -CORNER_Z else CORNER_Z)
	end
	if not crosses(p, goal) then
		return goal
	end
	local best, least = goal, math.huge
	for _, x in { -CORNER_X, CORNER_X } do
		for _, z in { -CORNER_Z, CORNER_Z } do
			local corner = Vector3.new(x, p.Y, z)
			local first = flat(p, corner)
			if first > 1.5 and not crosses(p, corner) then
				local cost = first + flat(corner, goal) + (if crosses(corner, goal) then 60 else 0)
				if cost < least then
					best, least = corner, cost
				end
			end
		end
	end
	return best
end

-- From outside in through the opening whose middle is at x. The second result: they are in front of it, go through.
function Safehouse.wayIn(p: Vector3, x: number): (Vector3, boolean)
	if math.abs(p.X - x) < LINE and p.Z < 0 and p.Z > Safehouse.OUT - 2 then
		return Vector3.new(x, p.Y, Safehouse.IN), true
	end
	return Safehouse.around(p, Vector3.new(x, p.Y, Safehouse.OUT)), false
end

-- The same from inside out.
function Safehouse.wayOut(p: Vector3, x: number): (Vector3, boolean)
	if math.abs(p.X - x) < LINE and p.Z < Safehouse.IN + 2 then
		return Vector3.new(x, p.Y, Safehouse.OUT), true
	end
	return Vector3.new(x, p.Y, Safehouse.IN), false
end

-- Both in the room, one of them behind the bed or on the far side of it: the next point on the way round, else nil.
function Safehouse.roundBed(p: Vector3, goal: Vector3): Vector3?
	if goal.Z < BED_NEAR or p.Z > BED_FAR or (p.X < BED_SIDE and goal.X < BED_SIDE) then
		return nil
	elseif p.Z < BED_NEAR and p.X >= BED_SIDE then
		return Vector3.new(BED_SIDE - 0.8, p.Y, Safehouse.IN)
	elseif goal.Z > BED_FAR then
		return Vector3.new(BED_SIDE - 0.8, p.Y, BED_FAR + 0.6)
	end
	return nil
end

-- Where the n-th officer waits outside a window: rows of four, facing it.
function Safehouse.post(n: number, x: number): Vector3
	local i = n - 1
	return Vector3.new(x + (i % 4 - 1.5) * 4.5, 3, -29 - math.floor(i / 4) * 4)
end

return Safehouse
