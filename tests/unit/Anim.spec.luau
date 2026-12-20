--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local Rig6 = loadShared("Anim/Rig6")
	local Clips = loadShared("Anim/Clips")
	local Lean = loadShared("Anim/Lean")
	local Sampler = loadShared("Anim/Sampler")
	local Stance = loadShared("Anim/Stance")

	local function near(a: number, b: number, eps: number?): boolean
		return math.abs(a - b) <= (eps or 1e-3)
	end

	-- Stock R6 joint frames, from docs/plans/r6-rig-calibration.md (rows of the rotation matrix).
	local RIGHT_C0 = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	local RIGHT_C1 = CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	local LEFT_C0 = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
	local LEFT_C1 = CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
	local NECK_C0 = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	local NECK_C1 = CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	local ROOT_C = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)

	-- Where the part ends up relative to Part0, the way the engine places it.
	local function placed(c0: CFrame, transform: CFrame, c1: CFrame): CFrame
		return c0 * transform * c1:Inverse()
	end

	local function linearClip(ease: string): any
		return {
			length = 1,
			loop = true,
			keys = {
				{ t = 0, ease = ease, pose = { rightArm = { pitch = 0 } } },
				{ t = 1, ease = ease, pose = { rightArm = { pitch = 100 } } },
			},
		}
	end

	local function armPitch(clip: any, t: number): number
		return Sampler.sample(clip, t).rightArm.pitch
	end

	-- Where the arm points (torso space) for the given limb angles, through Rig6 and the stock joint frames.
	local function armDown(side: string, angles: any): Vector3
		local c0 = if side == "right" then RIGHT_C0 else LEFT_C0
		local c1 = if side == "right" then RIGHT_C1 else LEFT_C1
		local joint = if side == "right" then "rightArm" else "leftArm"
		return placed(c0, Rig6.toTransform(joint, angles), c1).UpVector * -1
	end

	-- The unit direction `yawDeg` left of straight ahead and `pitchDeg` above the horizontal.
	local function aimDir(yawDeg: number, pitchDeg: number): Vector3
		local y, p = math.rad(yawDeg), math.rad(pitchDeg)
		return Vector3.new(-math.cos(p) * math.sin(y), math.sin(p), -math.cos(p) * math.cos(y))
	end

	local function degreesBetween(a: Vector3, b: Vector3): number
		return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
	end

	return {
		["Rig6 right arm pitch 90 points the arm straight forward"] = function()
			local transform = Rig6.toTransform("rightArm", { pitch = 90 })
			local down = placed(RIGHT_C0, transform, RIGHT_C1).UpVector * -1
			expect.truthy(near(down.X, 0) and near(down.Y, 0) and near(down.Z, -1), "down is (0, 0, -1)")
		end,
		["Rig6 left arm pitch 90 points the arm straight forward"] = function()
			local transform = Rig6.toTransform("leftArm", { pitch = 90 })
			local down = placed(LEFT_C0, transform, LEFT_C1).UpVector * -1
			expect.truthy(near(down.X, 0) and near(down.Y, 0) and near(down.Z, -1), "down is (0, 0, -1)")
		end,
		["Rig6 roll swings both arms out to their own side"] = function()
			local right = placed(RIGHT_C0, Rig6.toTransform("rightArm", { roll = 30 }), RIGHT_C1).UpVector * -1
			local left = placed(LEFT_C0, Rig6.toTransform("leftArm", { roll = 30 }), LEFT_C1).UpVector * -1
			expect.truthy(near(right.X, 0.5) and near(right.Y, -0.866), "right arm goes right")
			expect.truthy(near(left.X, -0.5) and near(left.Y, -0.866), "left arm goes left")
		end,
		["Rig6 neck pitch looks up and root pitch leans forward"] = function()
			local look = placed(NECK_C0, Rig6.toTransform("neck", { pitch = 30 }), NECK_C1).LookVector
			expect.truthy(near(look.Y, 0.5) and near(look.Z, -0.866), "looking up")
			local up = placed(ROOT_C, Rig6.toTransform("root", { pitch = 30 }), ROOT_C).UpVector
			expect.truthy(near(up.Y, 0.866) and near(up.Z, -0.5), "top leans forward")
		end,
		["Rig6 root position maps (right, up, back) to the joint frame"] = function()
			local forward = Rig6.toTransform("root", nil, Vector3.new(0, 0, -1)).Position
			expect.truthy(near(forward.X, 0) and near(forward.Y, -1) and near(forward.Z, 0), "forward is joint -Y")
			local up = Rig6.toTransform("root", nil, Vector3.new(0, 0.5, 0)).Position
			expect.truthy(near(up.Z, 0.5), "up is joint +Z")
			local right = Rig6.toTransform("root", nil, Vector3.new(1, 0, 0)).Position
			expect.truthy(near(right.X, -1), "right is joint -X")
		end,
		["Rig6 joint names"] = function()
			expect.eq(Rig6.JOINTS.root, "RootJoint")
			expect.eq(Rig6.JOINTS.rightArm, "Right Shoulder")
			expect.eq(Rig6.JOINTS.leftLeg, "Left Hip")
			expect.errors(function()
				Rig6.toTransform("tail", {})
			end, "unknown pose key")
		end,
		["ease endpoints and midpoints"] = function()
			for _, kind in { "linear", "sine", "out", "in" } do
				expect.eq(Sampler.ease(kind, 0), 0, kind)
				expect.truthy(near(Sampler.ease(kind, 1), 1, 1e-9), kind)
			end
			expect.truthy(near(Sampler.ease("linear", 0.3), 0.3, 1e-9), "linear")
			expect.truthy(near(Sampler.ease("sine", 0.5), 0.5, 1e-9), "sine middle")
			expect.truthy(near(Sampler.ease("out", 0.5), 0.875, 1e-9), "out")
			expect.truthy(near(Sampler.ease("in", 0.5), 0.125, 1e-9), "in")
		end,
		["sampling at keys and between keys for each easing"] = function()
			expect.eq(armPitch(linearClip("linear"), 0), 0, "first key")
			expect.truthy(near(armPitch(linearClip("linear"), 0.5), 50), "linear")
			expect.truthy(near(armPitch(linearClip("sine"), 0.25), 14.645, 0.01), "sine")
			expect.truthy(near(armPitch(linearClip("out"), 0.5), 87.5), "out")
			expect.truthy(near(armPitch(linearClip("in"), 0.5), 12.5), "in")
		end,
		["loops wrap and one-shots clamp"] = function()
			local clip = linearClip("linear")
			expect.truthy(near(armPitch(clip, 1.25), armPitch(clip, 0.25)), "wrapped")
			clip.loop = false
			expect.eq(armPitch(clip, 5), 100, "clamped to the last key")
			expect.eq(armPitch(clip, -1), 0, "clamped to the first key")
		end,
		["stride phase advances by distance"] = function()
			expect.truthy(near(Sampler.advancePhase(0, 7, 1, 14), 0.5, 1e-9), "half a stride")
			expect.truthy(near(Sampler.advancePhase(0.75, 14, 0.5, 14), 0.25, 1e-9), "wraps")
			expect.eq(Sampler.advancePhase(0.3, 0, 1, 14), 0.3, "standing still")
			expect.truthy(near(Sampler.phaseTime(Clips.Run, 0.25), 0.25 * Clips.Run.length, 1e-9), "phase time")
			expect.eq(Clips.Walk.stride, 10)
			expect.eq(Clips.Run.stride, 11)
			expect.eq(Clips.Crawl.stride, 3)
		end,
		["crossfade weights step linearly to the target"] = function()
			expect.truthy(near(Sampler.stepWeight(0, 1, 0.09, 0.18), 0.5, 1e-9), "half way")
			expect.eq(Sampler.stepWeight(0.95, 1, 0.5, 0.18), 1, "stops at the target")
			expect.truthy(near(Sampler.stepWeight(1, 0, 0.06, 0.12), 0.5, 1e-9), "down")
			expect.eq(Sampler.stepWeight(0.2, 0, 1, 0.12), 0, "stops at zero")
			expect.eq(Sampler.stepWeight(0.2, 1, 0.01, 0), 1, "zero duration jumps")
		end,
		["blend is per joint, per field"] = function()
			local a = { rightArm = { pitch = 10 }, neck = { pitch = 4 } }
			local b = { rightArm = { roll = 20 }, leftLeg = { pitch = 8 } }
			local mixed = Sampler.blend(a, b, 0.5)
			expect.truthy(near(mixed.rightArm.pitch, 5, 1e-9), "missing field counts as 0 when both drive the joint")
			expect.truthy(near(mixed.rightArm.roll, 10, 1e-9), "roll")
			expect.eq(mixed.neck.pitch, 4, "a joint only one pose drives passes through")
			expect.eq(mixed.leftLeg.pitch, 8, "likewise for the other")
			expect.eq(mixed.rightArm.yaw, nil, "a field neither has stays unset")
		end,
		["blend lerps the root position"] = function()
			local a = { root = { pos = Vector3.new(0, 0, 0) } }
			local b = { root = { pos = Vector3.new(0, -1, 0) } }
			expect.truthy(near(Sampler.blend(a, b, 0.25).root.pos.Y, -0.25, 1e-9), "pos")
		end,
		["overlay replaces arms and neck by weight and adds root yaw"] = function()
			local base = { rightArm = { pitch = 0 }, neck = { pitch = 10 }, root = { yaw = 10, pitch = 5 } }
			local upper = { rightArm = { pitch = 90 }, root = { yaw = 20 } }
			local out = Sampler.overlay(base, upper, 0.5)
			expect.truthy(near(out.rightArm.pitch, 45, 1e-9), "arm")
			expect.eq(out.neck.pitch, 10, "neck untouched when the upper layer has none")
			expect.truthy(near(out.root.yaw, 20, 1e-9), "yaw adds")
			expect.eq(out.root.pitch, 5, "root pitch kept")
			local full = Sampler.overlay(base, upper, 1)
			expect.eq(full.rightArm.pitch, 90, "full weight replaces")
		end,
		["add sums joints for the additive layer"] = function()
			local base = { rightArm = { pitch = 90 }, root = { pitch = 1 } }
			local out = Sampler.add(base, { rightArm = { pitch = 3.6 }, root = { pitch = -1.2 } })
			expect.truthy(near(out.rightArm.pitch, 93.6, 1e-9), "arm")
			expect.truthy(near(out.root.pitch, -0.2, 1e-9), "root")
		end,
		["every plan clip exists with its length, loop and stride"] = function()
			local expected = {
				Idle = { 3, true },
				Walk = { 1, true },
				Run = { 1, true },
				PistolSprint = { 1, true },
				RifleSprint = { 1, true },
				Air = { 0.6, true },
				Land = { 0.25, false },
				Slide = { 0.4, true },
				Dive = { 0.5, true },
				Prone = { 2.5, true },
				Crawl = { 1, true },
				Roll = { 0.5, false },
				Vault = { 0.35, false },
				Mantle = { 0.5, false },
				Crouch = { 2.4, true },
				CrouchWalk = { 1, true },
			}
			for name, spec in expected do
				local clip = Clips[name]
				expect.truthy(clip ~= nil, name)
				expect.eq(clip.length, spec[1], name .. " length")
				expect.eq(clip.loop, spec[2], name .. " loop")
			end
		end,
		["cycles have keys at eighth turns and close the loop"] = function()
			for _, name in { "Walk", "Run" } do
				local keys = Clips[name].keys
				expect.eq(#keys, 9, name)
				for i = 1, 9 do
					expect.eq(keys[i].t, (i - 1) / 8, name .. " key time")
					expect.eq(keys[i].ease, "sine", name .. " easing")
				end
				expect.eq(keys[9].pose.rightLeg.pitch, keys[1].pose.rightLeg.pitch, name .. " loop closes")
				expect.eq(keys[9].pose.leftLeg.pitch, keys[1].pose.leftLeg.pitch, name .. " left leg closes")
				expect.eq(keys[9].pose.root.yaw, keys[1].pose.root.yaw, name .. " yaw closes")
			end
			local run = Clips.Run.keys
			expect.eq(run[1].pose.rightLeg.pitch, 60)
			expect.eq(run[1].pose.leftLeg.pitch, -48)
			expect.eq(run[5].pose.rightLeg.pitch, -48)
			expect.eq(run[1].pose.root.pitch, 27)
		end,
		["walk and run kick the push-off leg out behind the body"] = function()
			-- Key 2 is one eighth after the right foot lands: the left leg has followed through past its contact angle.
			expect.eq(Clips.Run.keys[2].pose.leftLeg.pitch, -62)
			expect.eq(Clips.Walk.keys[2].pose.leftLeg.pitch, -40)
			expect.truthy(Clips.Run.keys[2].pose.leftLeg.pitch < Clips.Run.keys[1].pose.leftLeg.pitch, "run")
			expect.truthy(Clips.Walk.keys[2].pose.leftLeg.pitch < Clips.Walk.keys[1].pose.leftLeg.pitch, "walk")
			-- With the run's forward pitch the kicked leg is about level with the ground.
			local run = Clips.Run.keys[2].pose
			expect.truthy(near(run.root.pitch - run.leftLeg.pitch, 89, 1), "level back leg")
		end,
		["travel lean points where the body is going"] = function()
			local pitch, roll = Lean.target(25, 0, 1)
			expect.eq(pitch, 6, "full forward")
			expect.eq(roll, 0)
			expect.eq((Lean.target(60, 0, 1)), 6, "forward stops at the full lean")
			expect.eq((Lean.target(-16, 0, 1)), -12, "backing up leans back")
			expect.eq((Lean.target(-90, 0, 1)), -12, "back stops at the full lean")
			local _, right = Lean.target(0, 16, 1)
			expect.eq(right, 16, "moving right leans right")
			local _, left = Lean.target(0, -16, 1)
			expect.eq(left, -16, "moving left leans left")
			local _, capped = Lean.target(0, 100, 1)
			expect.eq(capped, 24, "sideways cap")
			local halfPitch, halfRoll = Lean.target(25, 16, 0.5)
			expect.eq(halfPitch, 3, "scaled")
			expect.eq(halfRoll, 8, "scaled")
			local stillPitch, stillRoll = Lean.target(0, 0, 1)
			expect.eq(stillPitch, 0)
			expect.eq(stillRoll, 0)
		end,
		["planting turns the root tilt about the soles"] = function()
			expect.eq(Lean.plant(0, 0).Magnitude, 0, "upright needs no offset")
			local forward = Lean.plant(30, 0)
			expect.truthy(near(forward.X, 0, 1e-6) and near(forward.Z, -1.5, 1e-6), "the torso moves forward")
			expect.truthy(near(forward.Y, 3 * math.cos(math.rad(30)) - 3, 1e-6), "and drops a little")
			expect.truthy(near(Lean.plant(0, 30).X, 1.5, 1e-6), "leaning right moves the torso right")
			expect.truthy((Lean.plant(90, 0) - Lean.plant(60, 0)).Magnitude < 1e-9, "clamped")
			-- Against Rig6 itself: the soles sit 3 studs under the root joint, which is (0, 0, -3) in the joint's own
			-- frame (up is +Z there). A planted transform leaves them where they were.
			local sole = Vector3.new(0, 0, -3)
			for _, pr in { { 33, 0 }, { 0, 20 }, { 27, -16 }, { -8, 24 }, { 14, 9 } } do
				local angles = { pitch = pr[1], roll = pr[2], yaw = 12 }
				local transform = Rig6.toTransform("root", angles, Lean.plant(pr[1], pr[2]))
				local moved = transform:PointToWorldSpace(sole)
				expect.truthy((moved - sole).Magnitude < 1e-4, `soles stay put at pitch {pr[1]} roll {pr[2]}`)
				local loose = Rig6.toTransform("root", angles, Vector3.new(0, 0, 0)):PointToWorldSpace(sole)
				expect.truthy((loose - sole).Magnitude > 0.5, "and would swing away without it")
			end
		end,
		["direction clips exist and loop cleanly"] = function()
			expect.eq(Clips.WalkBack.stride, 7)
			expect.eq(Clips.StrafeRight.stride, 8)
			expect.eq(Clips.StrafeLeft.stride, 8)
			for _, name in { "WalkBack", "StrafeRight", "StrafeLeft" } do
				local clip = Clips[name]
				expect.eq(clip.length, 1, name .. " length")
				expect.eq(clip.loop, true, name .. " loop")
				expect.eq(#clip.keys, 9, name .. " keys")
				local first, last = clip.keys[1].pose, clip.keys[9].pose
				for joint, angles in first do
					for field, value in angles do
						if field == "pos" then
							expect.truthy(near(last[joint].pos.Y, value.Y, 1e-9), name .. " " .. joint .. " pos")
						else
							expect.eq(last[joint][field], value, name .. " " .. joint .. " " .. field)
						end
					end
				end
			end
			expect.eq(Clips.StrafeLeft.keys[1].pose.root.roll, -Clips.StrafeRight.keys[1].pose.root.roll)
		end,
		["air clips"] = function()
			expect.truthy(Clips.Air == Clips.AirUp, "Air is AirUp")
			expect.eq(Clips.AirUp.length, 0.6)
			expect.eq(Clips.AirDown.length, 0.5)
			expect.eq(Clips.AirUp.loop, true)
			expect.eq(Clips.AirDown.loop, true)
		end,
		["damp and wrapDeg"] = function()
			expect.eq(Sampler.damp(0, 10, 1, 0), 10, "zero tau jumps")
			expect.truthy(near(Sampler.damp(0, 10, 0.1, 0.1), 10 * (1 - math.exp(-1)), 0.01), "one time constant")
			expect.eq(Sampler.wrapDeg(190), -170)
			expect.eq(Sampler.wrapDeg(-190), 170)
			expect.eq(Sampler.wrapDeg(45), 45)
		end,
		["roll spins the root a full turn forward"] = function()
			local roll = Clips.Roll
			expect.truthy(near(Sampler.sample(roll, 0).root.pitch, 0), "start")
			expect.truthy(near(Sampler.sample(roll, 0.25).root.pitch, 180, 0.5), "half way")
			expect.truthy(near(Sampler.sample(roll, 0.5).root.pitch, 360), "end")
			expect.truthy(near(Sampler.sample(roll, 0.25).root.pos.Y, -1.2), "lowest in the middle")
			expect.truthy(near(Sampler.sample(roll, 0.2).rightLeg.pitch, 95), "tucked")
			expect.truthy(near(Sampler.sample(roll, 0.5).rightLeg.pitch, 0), "untucked")
		end,
		["land dips the root and settles"] = function()
			expect.truthy(near(Sampler.sample(Clips.Land, 0.06).root.pos.Y, -0.5), "dip")
			expect.truthy(near(Sampler.sample(Clips.Land, 0.25).root.pos.Y, 0), "settled")
			expect.eq(Sampler.sample(Clips.Land, 0.06).rightLeg.pitch, 25)
		end,
		["every clip samples to full angles through Rig6"] = function()
			for name, clip in Clips do
				for _, t in { 0, clip.length * 0.37, clip.length } do
					local pose = Sampler.sample(clip, t)
					for key, angles in pose do
						local transform = Rig6.toTransform(key, angles, angles.pos)
						expect.truthy(transform.Position.Magnitude < 5, name .. " " .. key)
					end
				end
			end
		end,
		["Stance armToward points either arm where asked, within a degree"] = function()
			local cases = {
				{ 0, 0 },
				{ 0, 45 },
				{ 0, -38 },
				{ 25, 10 },
				{ -30, 20 },
				{ 60, -20 },
				{ -75, 5 },
				{ 10, 80 },
			}
			for _, side in { "right", "left" } do
				for _, yp in cases do
					local angles = Stance.armToward(side, yp[1], yp[2])
					local got = armDown(side, angles)
					local err = degreesBetween(got, aimDir(yp[1], yp[2]))
					expect.truthy(err < 1, `{side} yaw {yp[1]} pitch {yp[2]} is {err} degrees off`)
				end
			end
			local ahead = Stance.armToward("right", 0, 0)
			expect.truthy(near(ahead.pitch, 90, 1e-6) and near(ahead.roll, 0, 1e-6), "straight ahead is limb pitch 90")
		end,
		["Stance twist follows the plan numbers"] = function()
			expect.eq(Stance.twistFor("pistol", true, false), 12)
			expect.eq(Stance.twistFor("pistol", false, false), 24)
			expect.eq(Stance.twistFor("pistol", true, true), 30)
			expect.eq(Stance.twistFor("unarmed", true, false), 12)
			expect.eq(Stance.twistFor("unarmed", false, false), 24)
			expect.eq(Stance.twistFor("rifle", true, false), -10)
			expect.eq(Stance.twistFor("rifle", false, false), -18)
			expect.eq(Stance.twistFor("rifle", true, true), -18)
			expect.eq(Stance.NECK_COUNTER, -0.9)
			expect.eq(Stance.TWIST_TAU, 0.12)
		end,
		["Stance aim arms point at the camera once the torso twist is added back"] = function()
			for _, twist in { 30, 12, 24 } do
				local right = Stance.aimArms("pistol", 0, 20, 0, twist)
				local torso = armDown("right", right)
				-- Turning the torso left by `twist` carries the arm to camera-forward.
				local world = CFrame.Angles(0, math.rad(twist), 0):VectorToWorldSpace(torso)
				expect.truthy(degreesBetween(world, aimDir(0, 20)) < 1, `pistol twist {twist}`)
			end
			local rifle = Stance.aimArms("rifle", 5, -10, 0, -18)
			local world = CFrame.Angles(0, math.rad(-18), 0):VectorToWorldSpace(armDown("right", rifle))
			expect.truthy(degreesBetween(world, aimDir(5, -10)) < 1, "rifle right arm")
			local _, pistolLeft = Stance.aimArms("pistol", 0, 20, 0, 30)
			expect.eq(pistolLeft.pitch, 18, "the off hand hangs")
			expect.eq(pistolLeft.roll, 6)
		end,
		["Stance low ready and guard arms"] = function()
			local right, left = Stance.lowArms("pistol", 0, 0, 24)
			local world = CFrame.Angles(0, math.rad(24), 0):VectorToWorldSpace(armDown("right", right))
			expect.truthy(degreesBetween(world, aimDir(4, -8)) < 1, "ready points 4 left, 8 down")
			expect.eq(left.pitch, 14, "with no clip arm the off hand hangs")
			expect.eq(left.roll, 5)
			-- The off hand is free: it takes the base clip's arm as it is.
			local swing = { pitch = -18, roll = 4 }
			local _, loose = Stance.lowArms("pistol", 0, 0, 24, swing)
			expect.eq(loose, swing, "the left arm keeps the stride swing")
			expect.eq(Stance.offArm(swing, 30), swing, "and takes no tilt")
			expect.eq(Stance.offArm(nil, 10).pitch, 24, "the rest takes the tilt")
			local rifleRight, rifleLeft = Stance.lowArms("rifle", 0, 0, -18)
			expect.eq(rifleRight.pitch, 55)
			expect.eq(rifleRight.roll, -12)
			expect.eq(rifleLeft.pitch, 70)
			expect.eq(rifleLeft.roll, -40)
			-- Empty hands carry themselves as the pistol does: right hand up, left arm free.
			local emptyRight, emptyLeft = Stance.lowArms("unarmed", 0, 0, 24, swing)
			expect.eq(emptyRight.pitch, right.pitch, "same right arm as the pistol")
			expect.eq(emptyRight.roll, right.roll)
			expect.eq(emptyLeft, swing, "same free left arm")
			local _, rifleHeld = Stance.lowArms("rifle", 0, 0, -18, swing)
			expect.eq(rifleHeld.pitch, 70, "the rifle holds its left arm whatever the clip does")
			local _, aimLeft = Stance.aimArms("pistol", 0, 0, 0, 30, swing)
			expect.eq(aimLeft.pitch, 18, "aiming steadies the off hand")
			local _, emptyAim = Stance.aimArms("unarmed", 0, 0, 0, 24, swing)
			expect.eq(emptyAim, swing, "empty hands never aim")
		end,
		["new clip numbers: hunched idle, walk, run, back and strafe"] = function()
			expect.eq(Clips.Idle.keys[1].pose.root.pitch, 10)
			expect.eq(Clips.Idle.keys[1].pose.neck.pitch, 7)
			expect.truthy(Clips.Idle.keys[3].pose.root.pitch > 10, "the breath sits on top")
			expect.eq(Clips.Walk.keys[1].pose.root.pitch, 14)
			expect.eq(Clips.Walk.keys[1].pose.neck.pitch, 10)
			expect.eq(Clips.Walk.stride, 10)
			expect.eq(Clips.Run.keys[1].pose.root.pitch, 27)
			expect.eq(Clips.Run.keys[1].pose.neck.pitch, 20)
			expect.eq(Clips.Run.stride, 11)
			expect.eq(Clips.WalkBack.keys[1].pose.root.pitch, 6)
			expect.eq(Clips.StrafeLeft.keys[1].pose.root.pitch, 10)
			expect.eq(Clips.StrafeRight.keys[5].pose.root.pitch, 10)
		end,
		["pistol sprint holds the gun up and leaves the left arm to the run"] = function()
			local keys = Clips.PistolSprint.keys
			expect.eq(keys[1].pose.rightArm.pitch, 114, "118 less the pump")
			expect.eq(keys[2].pose.rightArm.pitch, 122, "118 plus the pump")
			expect.eq(keys[1].pose.rightArm.roll, -8)
			for _, k in keys do
				expect.eq(k.pose.leftArm, nil, "left arm not driven")
			end
			expect.truthy(Clips.RifleSprint.keys[1].pose.leftArm ~= nil, "the rifle hold keeps both arms")
		end,
		["crouch clips"] = function()
			local crouch = Clips.Crouch
			expect.eq(crouch.length, 2.4)
			expect.eq(crouch.loop, true)
			expect.eq(#crouch.keys, 3)
			for _, k in crouch.keys do
				expect.eq(k.ease, "sine")
				expect.eq(k.pose.root.pitch, 40)
				expect.eq(k.pose.neck.pitch, 30)
				expect.eq(k.pose.rightLeg.pitch, 52)
				expect.eq(k.pose.leftLeg.pitch, -48)
				expect.eq(k.pose.rightLeg.roll, 3)
				expect.truthy(near(k.pose.root.pos.Y, -0.72, 0.02 + 1e-6), "height within the breath")
			end
			local low, high = crouch.keys[1].pose.root.pos.Y, crouch.keys[2].pose.root.pos.Y
			expect.truthy(high > low, "rises at the top of the breath")
			local walk = Clips.CrouchWalk
			expect.eq(walk.length, 1)
			expect.eq(walk.loop, true)
			expect.eq(walk.stride, 6)
			expect.eq(#walk.keys, 5)
			for i, t in { 0, 0.25, 0.5, 0.75, 1 } do
				expect.eq(walk.keys[i].t, t, "key time")
				expect.eq(walk.keys[i].ease, "sine")
				expect.eq(walk.keys[i].pose.root.pitch, 40)
				expect.eq(walk.keys[i].pose.neck.pitch, 30)
			end
			expect.eq(walk.keys[1].pose.rightLeg.pitch, 52)
			expect.eq(walk.keys[1].pose.leftLeg.pitch, -48)
			expect.eq(walk.keys[3].pose.rightLeg.pitch, -48)
			expect.eq(walk.keys[3].pose.leftLeg.pitch, 52)
			expect.eq(walk.keys[2].pose.rightLeg.pitch, 10)
			expect.eq(walk.keys[2].pose.leftLeg.pitch, -10)
			expect.eq(walk.keys[4].pose.rightLeg.pitch, -10)
			expect.eq(walk.keys[4].pose.leftLeg.pitch, 10)
			expect.truthy(near(walk.keys[2].pose.root.pos.Y, -0.6, 1e-6), "passing height")
			expect.truthy(near(walk.keys[1].pose.root.pos.Y, -0.72, 1e-6), "contact height")
			expect.eq(walk.keys[1].pose.root.yaw, -walk.keys[3].pose.root.yaw, "yaw turns against the legs")
			expect.eq(walk.keys[5].pose.rightLeg.pitch, walk.keys[1].pose.rightLeg.pitch, "loop closes")
			expect.eq(walk.keys[5].pose.root.yaw, walk.keys[1].pose.root.yaw, "yaw closes")
		end,
		["mantle holds the ledge for 0.3 s and drops the root at the end"] = function()
			local mantle = Clips.Mantle
			for _, t in { 0, 0.15, 0.25, 0.3 } do
				expect.truthy(near(Sampler.sample(mantle, t).rightArm.pitch, 170, 1e-9), `right arm at {t}`)
			end
			expect.truthy(Sampler.sample(mantle, 0.4).rightArm.pitch < 170, "comes down after 0.3 s")
			expect.truthy(near(Sampler.sample(mantle, 0.5).rightArm.pitch, 40, 1e-9), "end of the clip")
			expect.truthy(near(Sampler.sample(mantle, 0).root.pitch, 0, 1e-9), "root starts upright")
			expect.truthy(near(Sampler.sample(mantle, 0.25).root.pitch, 20, 1e-9), "root mid")
			expect.truthy(near(Sampler.sample(mantle, 0.5).root.pitch, 50, 1e-9), "root drops forward")
			expect.eq(mantle.length, 0.5)
			expect.eq(mantle.loop, false)
		end,
	}
end

return makeTests()
