--!strict
-- Tells a crash from hard driving. Tires push only as hard as they grip, so brakes and bends change a car's speed bit by
-- bit; a collision does it within a few frames. What the tires can't explain is a jolt. A jolt alone is not a crash yet:
-- VehicleService also looks for the thing that was hit.

local Crash = {}

Crash.WINDOW = 0.15 -- seconds looked back; one frame is too short, the server sees a player's car in steps
Crash.SETTLE = 0.2 -- seconds a jolt may keep growing
Crash.JOLT = 12 -- studs/s beyond the tires

-- own: the same velocity as seen from the car, in its own space.
export type Sample = { t: number, v: Vector3, own: Vector3 }

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- How much the speed changed, horizontally. A bend only turns the velocity over the ground, a spin only the velocity as
-- seen from the car; a collision changes both, so the smaller one counts.
function Crash.change(before: Sample, after: Sample): number
	return math.min(flat(after.v, before.v), flat(after.own, before.own))
end

-- The part of that change the tires can't have done. tires: the most they can do, in studs/s per second.
function Crash.jolt(before: Sample, after: Sample, tires: number): number
	return Crash.change(before, after) - tires * math.max(0, after.t - before.t)
end

-- The moment before a jolt that shows up at `now`; nil when this is only driving.
function Crash.before(history: { Sample }, now: Sample, tires: number): Sample?
	local most, found = Crash.JOLT, nil
	for _, sample in history do
		if now.t - sample.t <= Crash.WINDOW then
			local jolt = Crash.jolt(sample, now, tires)
			if jolt > most then
				most, found = jolt, sample
			end
		end
	end
	return found
end

return Crash
