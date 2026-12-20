--!strict
-- Hit-effect config (docs/plans/combat-movement.md, group C). Client visuals only.
return {
	blood = true, -- false turns every blood effect off
	maxSplats = 40, -- ground splats alive at once (oldest removed first)
	maxCubes = 120, -- blood cubes alive at once (oldest removed first)
	fxRadius = 350, -- studs: ShotFx goes to players whose character is this close to the shot origin
	maxHits = 8, -- hits per ShotFx payload
	gravity = 60, -- studs/s^2 for blood cubes
	cubeFadeSeconds = 1.2,
	splatFadeSeconds = 6,
	tracerSeconds = 0.08,
	muzzleSeconds = 0.05,
	feedSeconds = 2.5, -- one DOWNED line
	feedLines = 3, -- DOWNED lines on screen at most
}
