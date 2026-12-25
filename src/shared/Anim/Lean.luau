--!strict
-- Travel lean (docs/plans/video-look.md): the body tips toward where it is going and pivots at the feet, so
-- the whole figure tilts like a plank instead of bending at the waist.
-- Angles are degrees in Rig6's root space: pitch + = lean forward, roll + = lean right.
-- Pure: no Instances, so Lune can test it.

local Lean = {}

Lean.FORWARD_SPEED = 25 -- studs/s forward that reach the full forward lean
Lean.FORWARD_DEG = 6 -- on top of the forward pitch the walk and run clips already carry
Lean.BACK_SPEED = 16
Lean.BACK_DEG = 4 -- backing up leans back a little: the walk stays under 5 degrees of lean in all
Lean.SIDE_SPEED = 16 -- studs/s sideways that give SIDE_DEG
Lean.SIDE_DEG = 16
Lean.SIDE_CAP = 1.5 -- the sideways lean stops at this multiple of SIDE_DEG
Lean.TAU = 0.16 -- seconds: the lean eases toward its target with this time constant
Lean.SOLE_DROP = 3 -- studs from the root joint (the middle of the torso) down to the soles
Lean.MAX_PLANT_DEG = 60 -- beyond this the body is not standing on its feet

-- The lean for a horizontal velocity in the body's own frame (studs/s). `scale` weakens it (0 = none).
-- Returns (pitch, roll).
function Lean.target(forward: number, right: number, scale: number): (number, number)
	local pitch: number
	if forward >= 0 then
		pitch = Lean.FORWARD_DEG * math.min(forward / Lean.FORWARD_SPEED, 1)
	else
		pitch = -Lean.BACK_DEG * math.min(-forward / Lean.BACK_SPEED, 1)
	end
	local roll = Lean.SIDE_DEG * math.clamp(right / Lean.SIDE_SPEED, -Lean.SIDE_CAP, Lean.SIDE_CAP)
	return pitch * scale, roll * scale
end

-- The root offset (right, up, back; studs) that keeps the soles where they were while the root joint is
-- pitched and rolled: it moves the torso over the feet, so the tilt turns about the ground.
-- Rig6 applies the roll inside the pitch, so the body's up axis ends at
-- (sin r, cos r * cos p, -cos r * sin p) in (right, up, back).
function Lean.plant(pitchDeg: number, rollDeg: number): Vector3
	local limit = Lean.MAX_PLANT_DEG
	local p = math.rad(math.clamp(pitchDeg, -limit, limit))
	local r = math.rad(math.clamp(rollDeg, -limit, limit))
	local drop = Lean.SOLE_DROP
	return Vector3.new(drop * math.sin(r), drop * (math.cos(r) * math.cos(p) - 1), -drop * math.cos(r) * math.sin(p))
end

return Lean
