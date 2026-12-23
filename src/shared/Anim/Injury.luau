--!strict
-- What broken limbs do to a pose, for players and NPCs alike. Pure (Rig6 angles in, Rig6 angles out).
--   A broken leg is dragged stiff and the body dips and tips over the good one. With both gone the body lies on its front
--   (Util/Body turns the root joint) and pulls itself along by the arms. A broken arm dangles.

local Rig6 = require("./Rig6")

export type Injury = { rightArm: boolean, leftArm: boolean, rightLeg: boolean, leftLeg: boolean, crawl: boolean }
type Pose = Rig6.Pose
type Angles = Rig6.Angles

local Injury = {}

Injury.CRAWL_TILT = 82 -- degrees the lying body is pitched forward: aimed arms come up by this
local cache: { [string]: Injury } = {}

-- From the "Broken" attribute; nil for a body with nothing broken.
function Injury.read(value: any): Injury?
	if type(value) ~= "string" or value == "" then
		return nil
	end
	local known = cache[value]
	if known then
		return known
	end
	local function has(name: string): boolean
		return string.find(value, name, 1, true) ~= nil
	end
	local made: Injury = {
		rightArm = has("RightArm"),
		leftArm = has("LeftArm"),
		rightLeg = has("RightLeg"),
		leftLeg = has("LeftLeg"),
		crawl = has("RightLeg") and has("LeftLeg"),
	}
	cache[value] = made
	return made
end

-- A dead arm: hangs, and swings a little after the body.
function Injury.dangle(swing: Angles?, _tilt: number): Angles
	return { pitch = (if swing then (swing.pitch or 0) * 0.25 else 0) + 3, roll = 2, yaw = 12 }
end

-- The legs and the body. `phase` 0..1 is the stride cycle, `speed` in studs/s, `_now` seconds.
function Injury.walk(pose: Pose, hurt: Injury, phase: number, speed: number, _now: number): Pose
	local out = table.clone(pose)
	local cycle = math.sin(2 * math.pi * phase)
	local going = math.clamp(speed / 3, 0, 1)
	if hurt.crawl then
		local reach = 34 * cycle * going
		local neck = pose.neck or {}
		out.root = { pitch = 0, roll = 0, yaw = 7 * cycle * going, pos = Vector3.new(0, 0, 0) }
		out.neck = { pitch = (neck.pitch or 0) + 48, roll = 0, yaw = neck.yaw }
		out.rightArm = if hurt.rightArm
			then { pitch = 14, roll = 10 }
			else { pitch = 138 + reach, roll = 14 - 8 * cycle * going }
		out.leftArm = if hurt.leftArm
			then { pitch = 14, roll = 10 }
			else { pitch = 138 - reach, roll = 14 + 8 * cycle * going }
		out.rightLeg = { pitch = -4 + 3 * cycle * going, roll = 7 }
		out.leftLeg = { pitch = -4 - 3 * cycle * going, roll = 7 }
		return out
	end
	if hurt.rightArm then
		out.rightArm = Injury.dangle(pose.rightArm, 0)
	end
	if hurt.leftArm then
		out.leftArm = Injury.dangle(pose.leftArm, 0)
	end
	if hurt.rightLeg or hurt.leftLeg then
		local side = if hurt.rightLeg then 1 else -1 -- which leg is bad
		local key = if hurt.rightLeg then "rightLeg" else "leftLeg"
		local bad = (pose :: any)[key] or {}
		-- Weight on the bad leg for one half of the stride: a quick dip and a lurch over the good one.
		local on = math.max(0, side * cycle) * going
		local r = pose.root or {}
		out.root = {
			pitch = (r.pitch or 0) + 5 + 5 * on,
			roll = (r.roll or 0) - side * (4 + 9 * on),
			yaw = (r.yaw or 0) + side * 8,
			pos = ((r :: any).pos or Vector3.zero) + Vector3.new(-side * 0.12 * on, -0.06 - 0.2 * on, 0),
		}
		(out :: any)[key] = {
			pitch = (bad.pitch or 0) * 0.3 + (if going < 0.2 then 12 else -6),
			roll = 7,
			yaw = side * -14, -- the foot turned out
		}
		local neck = pose.neck or {}
		out.neck = { pitch = (neck.pitch or 0) - 3, roll = (neck.roll or 0) + side * 5, yaw = neck.yaw }
	end
	return out
end

-- Where the gun sits when the left hand has it: RightGrip's C0 (Part0 is the right arm) that puts the handle where the
-- same grip, mirrored, would hold it on the left arm. `right` and `left` are the arms in torso space.
function Injury.otherHand(grip: CFrame, right: CFrame, left: CFrame): CFrame
	local p = grip.Position
	return right:Inverse() * left * (CFrame.new(-p.X, p.Y, p.Z) * grip.Rotation)
end

return Injury
