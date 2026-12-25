--!strict
-- Pure grenade maths (no Instances, so Lune can test it): the ballistic flight, a stepped flight against a
-- caller's ray cast (the server's damage path and the client's aim arc both use it), the arc's sample points,
-- the blast point and the damage falloff. Gravity is a positive number (Workspace.Gravity) pulling along -Y.

local Grenade = {}

Grenade.STEP = 1 / 60 -- seconds per simulation step (the server's flight)
Grenade.RAISE_DEG = 8 -- the throw leaves this far above the camera's look direction
Grenade.LIFT = 0.3 -- studs: a ground blast sits this far off the surface, so its sight lines start in the open
Grenade.MAX_PITCH_DEG = 89
Grenade.THROW_SECONDS = 1.15 -- the whole throw animation, from LocalThrowAt (the click)
Grenade.RELEASE = 0.65 -- seconds into the throw animation that the grenade leaves the hand (the server's ThrowAt)

-- A ray cast from a point along a delta: the hit position and surface normal, or nil for a miss.
export type Cast = (from: Vector3, delta: Vector3) -> (Vector3?, Vector3?)

export type Flight = {
	pos: Vector3, -- where the flight stops: the first hit, or where it is at maxFlight
	normal: Vector3?, -- the surface normal at the hit; nil for an air burst
	time: number, -- seconds from the release to pos
	hit: boolean,
}

-- Position t seconds after the release.
function Grenade.position(origin: Vector3, velocity: Vector3, gravity: number, t: number): Vector3
	return origin + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
end

-- Velocity t seconds after the release.
function Grenade.velocityAt(velocity: Vector3, gravity: number, t: number): Vector3
	return velocity - Vector3.new(0, gravity * t, 0)
end

-- The release velocity: `speed` along `look` with its pitch raised by raiseDeg (at most MAX_PITCH_DEG up).
-- A look straight up or down has no horizontal heading, so it is used as it is.
function Grenade.launchVelocity(look: Vector3, speed: number, raiseDeg: number): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-4 then
		return look.Unit * speed
	end
	local pitch = math.asin(math.clamp(look.Unit.Y, -1, 1)) + math.rad(raiseDeg)
	pitch = math.min(pitch, math.rad(Grenade.MAX_PITCH_DEG))
	return (flat.Unit * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)) * speed
end

-- Seconds until the flight comes down through the flat plane at height planeY, or nil if it never does.
function Grenade.timeToPlane(origin: Vector3, velocity: Vector3, gravity: number, planeY: number): number?
	local drop = origin.Y - planeY -- height above the plane
	if gravity <= 0 then
		if velocity.Y < 0 and drop >= 0 then
			return drop / -velocity.Y
		end
		return if drop == 0 then 0 else nil
	end
	local disc = velocity.Y * velocity.Y + 2 * gravity * drop
	if disc < 0 then
		return nil
	end
	local t = (velocity.Y + math.sqrt(disc)) / gravity
	return if t >= 0 then t else nil
end

-- Where the flight lands on the flat plane at height planeY, or nil if it never comes down to it.
function Grenade.landingOnPlane(origin: Vector3, velocity: Vector3, gravity: number, planeY: number): Vector3?
	local t = Grenade.timeToPlane(origin, velocity, gravity, planeY)
	if t == nil then
		return nil
	end
	return Grenade.position(origin, velocity, gravity, t)
end

-- Flies the grenade in `step` second segments, each one a `cast`, until the first hit or maxFlight.
function Grenade.simulate(
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	step: number,
	maxFlight: number,
	cast: Cast
): Flight
	assert(step > 0, "Grenade.simulate: step must be positive")
	local t = 0
	local from = origin
	while t < maxFlight do
		local nextT = math.min(t + step, maxFlight)
		local to = Grenade.position(origin, velocity, gravity, nextT)
		local delta = to - from
		local hitPos, normal = cast(from, delta)
		if hitPos then
			local length = delta.Magnitude
			local along = if length > 0 then math.clamp((hitPos - from).Magnitude / length, 0, 1) else 0
			return { pos = hitPos, normal = normal, time = t + (nextT - t) * along, hit = true }
		end
		from = to
		t = nextT
	end
	return { pos = from, normal = nil, time = math.max(0, maxFlight), hit = false }
end

-- `count` points evenly spaced in time from the release (t = 0) to `duration`: the aim arc's dots.
function Grenade.sample(
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	count: number,
	duration: number
): { Vector3 }
	local points = {}
	for i = 1, count do
		local t = if count > 1 then duration * (i - 1) / (count - 1) else 0
		points[i] = Grenade.position(origin, velocity, gravity, t)
	end
	return points
end

-- The blast position and the seconds from the release to the blast: `fuse` after a hit (lifted off the
-- surface), or in the air at the end of the flight.
function Grenade.blast(flight: Flight, fuse: number): (Vector3, number)
	if flight.hit then
		return flight.pos + (flight.normal or Vector3.new(0, 1, 0)) * Grenade.LIFT, flight.time + fuse
	end
	return flight.pos, flight.time
end

-- The flight time of a grenade known only by its release and blast (GrenadeFx): blastDelay less the fuse,
-- or all of blastDelay for an air burst (the flight itself is at blastPos at blastDelay).
function Grenade.flightTime(
	origin: Vector3,
	velocity: Vector3,
	gravity: number,
	blastPos: Vector3,
	blastDelay: number,
	fuse: number
): number
	if (Grenade.position(origin, velocity, gravity, blastDelay) - blastPos).Magnitude < 1 then
		return blastDelay
	end
	return math.max(0, blastDelay - fuse)
end

-- Damage scale at `distance` from the blast: 1 inside half the radius, falling linearly to 0.25 at the
-- radius, 0 beyond it.
function Grenade.falloff(distance: number, radius: number): number
	if radius <= 0 or distance > radius then
		return 0
	end
	local half = radius / 2
	if distance <= half then
		return 1
	end
	return 1 - 0.75 * (distance - half) / half
end

-- Whole damage points at `distance` from the blast.
function Grenade.damageAt(damage: number, distance: number, radius: number): number
	return math.round(damage * Grenade.falloff(distance, radius))
end

-- How a blast throws a car whose nearest part is `distance` away: speed upwards, speed outwards, spin. Heavy cars go less far.
function Grenade.carThrow(distance: number, radius: number, mass: number): (number, number, number)
	local near = if radius > 0 then math.clamp(1 - distance / radius, 0, 1) else 0
	local light = math.clamp(math.sqrt(420 / math.max(200, mass)), 0.45, 1.15)
	return 96 * near ^ 1.15 * light, 34 * near * light, 5 * near * light
end

return Grenade
