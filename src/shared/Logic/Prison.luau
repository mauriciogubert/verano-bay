--!strict
-- Verano Bay Prison: where its walls are, how far an officer notices what, and where the searchlights point.
-- Positions are in the yard's own space (middle of the yard, main gate at -Z).
local Prison = {}

Prison.WALL = 133.5 -- past this on x or z somebody is out
Prison.GROUND = -1 -- below this they are still in the storm drain
Prison.LOST = 420 -- farther away than this no wall was crossed: they turned up somewhere else
Prison.ITEMS = { "Cutters", "SheetRope", "Keycard" } -- player attributes; officers take them away
Prison.SIGHT_ESCAPE = 55
Prison.SIGHT_ITEM = 16
Prison.SPOT_RADIUS = 8.5

function Prison.outside(p: Vector3): boolean
	return p.Y > Prison.GROUND
		and (math.abs(p.X) > Prison.WALL or math.abs(p.Z) > Prison.WALL)
		and math.abs(p.X) < Prison.LOST
		and math.abs(p.Z) < Prison.LOST
end

-- Under a roof of the prison: the block, the cafeteria, the workshop or the offices.
function Prison.indoors(p: Vector3): boolean
	return (math.abs(p.X) < 126 and p.Z > 62) or (p.X > 60 and p.Z < -88)
end

-- How far an officer looks out for this inmate.
function Prison.reach(escaping: boolean, item: boolean, lockdown: boolean, indoors: boolean): number
	if escaping or (lockdown and not indoors) then
		return Prison.SIGHT_ESCAPE
	end
	return if item then Prison.SIGHT_ITEM else 0
end

-- From behind: the thief is on the far side of where the officer is looking.
function Prison.behind(look: Vector3, toThief: Vector3): boolean
	local flat = toThief * Vector3.new(1, 0, 1)
	return flat.Magnitude > 0.1 and flat.Unit:Dot(look) < -0.25
end

-- The clock everybody shares (NightController draws the sky from the same numbers).
function Prison.clock(t: number): number
	local p = (t % 1200) / 1200
	if p < 0.7 then
		return 6.5 + p / 0.7 * 12
	end
	return (18.5 + (p - 0.7) / 0.3 * 12) % 24
end

function Prison.night(clock: number): boolean
	return clock >= 18.4 or clock < 6.2
end

-- The middle of searchlight `index` on the yard's ground.
function Prison.spot(index: number, t: number): Vector3
	local a = t * 2 * math.pi / 24
	if index == 1 then
		return Vector3.new(-62 + 50 * math.cos(a), 0, -26 + 66 * math.sin(a * 0.7))
	end
	return Vector3.new(54 + 60 * math.cos(a * 0.8 + 2), 0, -24 + 70 * math.sin(a * 1.1 + 1))
end

return Prison
