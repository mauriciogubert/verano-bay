--!strict
-- Hit-effect config (docs/plans/combat-movement.md, group C). Client visuals only.
return {
	bloodEnabled = true, -- false turns every blood effect off
	maxCubes = 120, -- blood cubes alive at once (oldest removed first)
	fxRadius = 350, -- studs: ShotFx goes to players whose character is this close to the shot origin
	maxHits = 8, -- hits per ShotFx payload
	muzzleSeconds = 0.05,
	feedSeconds = 2.5, -- one DOWNED line
	feedLines = 3, -- DOWNED lines on screen at most

	-- Blood: cubes thrown from a hit, flat puddles under it, squares on a wall behind it.
	blood = {
		cubes = 12,
		cubeMin = 0.25,
		cubeMax = 0.5,
		life = 0.55,
		puddles = 3,
		puddleMin = 1.0,
		puddleMax = 1.9,
		puddleLife = 22,
		maxPuddles = 60,
		wallReach = 7,
		wallSquares = 4,
	},
	-- Smoke puffs per shot; the reference shows none after rifle, sniper and pistol shots.
	muzzle = {
		smoke = 2,
		smokeTime = 0.28,
		noSmoke = { rifle = true, sniper = true, pistol = true } :: { [string]: boolean },
	},
	tracer = { width = 0.07, time = 0.06 },
	numbers = { pool = 24, rise = 2.2, time = 0.55 },
	flash = { hit = 0.28, hitAlpha = 0.3, kill = 0.5, killAlpha = 0.5, hurt = 0.45, hurtAlpha = 0.4 },
}
