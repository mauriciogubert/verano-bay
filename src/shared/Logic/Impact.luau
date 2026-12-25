--!strict
-- What speed does to people, pure: falls, being hit by a car, and how far a kill throws a body.
-- Speeds in studs/s, damage out of 100 health.

local Impact = {}

Impact.FALL_SAFE = 84 -- about an 18-stud drop
Impact.FALL_FATAL = 168 -- about 72 studs
Impact.CAR_MIN = 16 -- slower than this a car only pushes
Impact.CAR_DEADLY = 34 -- a pedestrian does not get up from this
Impact.TUMBLE = 26 -- a player still standing after this is bowled over

function Impact.fall(speed: number): number
	if speed <= Impact.FALL_SAFE then
		return 0
	end
	local t = (speed - Impact.FALL_SAFE) / (Impact.FALL_FATAL - Impact.FALL_SAFE)
	return math.min(200, 6 + 94 * t)
end

function Impact.car(speed: number): number
	if speed < Impact.CAR_MIN then
		return 0
	end
	return math.min(200, (speed - Impact.CAR_MIN) * 1.7 + 8)
end

export type Launch = { along: number, up: number, spin: number }

local BY_CLASS: { [string]: Launch } = {
	pistol = { along = 62, up = 48, spin = 16 },
	revolver = { along = 84, up = 60, spin = 24 },
	smg = { along = 56, up = 44, spin = 18 },
	rifle = { along = 80, up = 54, spin = 20 },
	shotgun = { along = 128, up = 82, spin = 34 },
	sniper = { along = 150, up = 74, spin = 38 },
	grenade = { along = 105, up = 160, spin = 42 },
}

-- How a kill with this kind of weapon throws the body. strength 0..1 (a blast far away throws less).
function Impact.launch(class: string, strength: number?): Launch
	local base = BY_CLASS[class] or BY_CLASS.pistol
	local s = 0.45 + 0.55 * math.clamp(strength or 1, 0, 1)
	return { along = base.along * s, up = base.up * s, spin = base.spin * s }
end

-- A car's victim goes over the hood: faster than the car, and up.
function Impact.carLaunch(speed: number): Launch
	return {
		along = math.min(speed * 1.2, 190),
		up = math.min(18 + speed * 0.55, 95),
		spin = math.min(8 + speed * 0.3, 40),
	}
end

return Impact
