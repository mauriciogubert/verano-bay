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
	local Weapons = loadShared("Config/Weapons")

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

	-- The highest and lowest value of one arm field over a clip's keys.
	local function armRange(clip: any, joint: string, field: string): (number, number)
		local low, high = math.huge, -math.huge
		for _, k in clip.keys do
			local value = k.pose[joint][field]
			low = math.min(low, value)
			high = math.max(high, value)
		end
		return low, high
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
			expect.eq(Clips.Walk.stride, 17)
			expect.eq(Clips.Run.stride, 13)
			expect.eq(Clips.Crawl.stride, 3)
		end,
		["gait cycles match the reference timing"] = function()
			-- Seconds per cycle = stride / speed: walk 1.05 s at 16, sprint 0.52 s at 25, back-pedal 1.0 s at 16,
			-- crouch-walk 0.9 s at 8.
			expect.truthy(near(Clips.Walk.stride / 16, 1.05, 0.02), "walk")
			expect.truthy(near(Clips.Run.stride / 25, 0.52, 0.01), "run")
			expect.truthy(near(Clips.WalkBack.stride / 16, 1.0, 0.01), "walk back")
			expect.truthy(near(Clips.CrouchWalk.stride / 8, 0.9, 0.01), "crouch walk")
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
			local expected: { [string]: { any } } = {
				Idle = { 2, true },
				Walk = { 1, true },
				Run = { 1, true },
				PistolSprint = { 1, true },
				RevolverSprint = { 1, true },
				RifleSprint = { 1, true },
				Air = { 0.45, false },
				AirUp = { 0.45, false },
				AirDown = { 0.6, true },
				Fall = { 0.6, true },
				Land = { 0.25, false },
				Slide = { 0.4, true },
				DiveStart = { 0.2, false },
				Dive = { 1.2, true },
				Prone = { 2.5, true },
				Crawl = { 1, true },
				Roll = { 0.5, false },
				Vault = { 0.35, false },
				Mantle = { 0.9, false },
				Crouch = { 2.4, true },
				CrouchWalk = { 1, true },
				WallRunRight = { 0.5, true },
				WallRunLeft = { 0.5, true },
				SidestepRight = { 0.3, false },
				SidestepLeft = { 0.3, false },
				PistolDraw = { 0.3, false },
				RevolverDraw = { 0.4, false },
				RevolverIdle = { 2.4, true },
				GrenadeThrow = { 1.15, false },
			}
			for name, spec in expected do
				local clip = Clips[name]
				expect.truthy(clip ~= nil, name)
				expect.eq(clip.length, spec[1], name .. " length")
				expect.eq(clip.loop, spec[2], name .. " loop")
			end
		end,
		["every clip AnimController plays exists (an unknown name freezes the actor)"] = function()
			local played = {
				"Idle",
				"Walk",
				"Run",
				"WalkBack",
				"StrafeRight",
				"StrafeLeft",
				"AirUp",
				"AirDown",
				"Fall",
				"Slide",
				"DiveStart",
				"Dive",
				"Prone",
				"Crawl",
				"Roll",
				"Vault",
				"Mantle",
				"Crouch",
				"CrouchWalk",
				"WallRunRight",
				"WallRunLeft",
				"SidestepRight",
				"SidestepLeft",
				"RevolverIdle",
				"GrenadeThrow",
			}
			for _, name in played do
				expect.truthy(Clips[name] ~= nil, name)
			end
			for class, name in Stance.SPRINT_CLIP do
				expect.truthy(Clips[name] ~= nil, `{class} sprint clip {name}`)
			end
			for class, name in Stance.DRAW_CLIP do
				expect.truthy(Clips[name] ~= nil, `{class} draw clip {name}`)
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
			expect.eq(run[1].pose.rightLeg.pitch, 45)
			expect.eq(run[1].pose.leftLeg.pitch, -60)
			expect.eq(run[5].pose.rightLeg.pitch, -60)
			expect.eq(run[1].pose.root.pitch, 12)
		end,
		["walk and run kick the push-off leg out behind the body"] = function()
			-- Key 2 is one eighth after the right foot lands: the left leg has followed through past its contact angle.
			expect.eq(Clips.Run.keys[2].pose.leftLeg.pitch, -65)
			expect.eq(Clips.Walk.keys[2].pose.leftLeg.pitch, -28)
			expect.truthy(Clips.Run.keys[2].pose.leftLeg.pitch < Clips.Run.keys[1].pose.leftLeg.pitch, "run")
			expect.truthy(Clips.Walk.keys[2].pose.leftLeg.pitch <= Clips.Walk.keys[1].pose.leftLeg.pitch, "walk")
			-- With the run's forward pitch and the full travel lean the kicked leg is near level with the ground.
			local run = Clips.Run.keys[2].pose
			expect.truthy(near(run.root.pitch + Lean.FORWARD_DEG - run.leftLeg.pitch, 83, 1), "near-level back leg")
		end,
		["travel lean points where the body is going"] = function()
			local pitch, roll = Lean.target(25, 0, 1)
			expect.eq(pitch, 6, "full forward")
			expect.eq(roll, 0)
			expect.eq((Lean.target(60, 0, 1)), 6, "forward stops at the full lean")
			expect.eq((Lean.target(-16, 0, 1)), -4, "backing up leans back a little")
			expect.eq((Lean.target(-90, 0, 1)), -4, "back stops at the full lean")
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
		["walk leans under 5 degrees and the sprint about 18 in all"] = function()
			local walkLean = Clips.Walk.keys[1].pose.root.pitch + (Lean.target(16, 0, 1))
			expect.truthy(walkLean < 5, `walk lean {walkLean}`)
			local runLean = Clips.Run.keys[1].pose.root.pitch + (Lean.target(25, 0, 1))
			expect.truthy(near(runLean, 18, 1), `sprint lean {runLean}`)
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
			expect.eq(Clips.WalkBack.stride, 16)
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
		["air clips: the jump arms run from takeoff, a fall throws the arms out"] = function()
			expect.truthy(Clips.Air == Clips.AirUp, "Air is AirUp")
			local takeoff = Sampler.sample(Clips.AirUp, 0.1)
			expect.eq(takeoff.rightArm.pitch, 140, "right arm forward-up")
			expect.eq(takeoff.rightArm.roll, 30)
			expect.eq(takeoff.leftArm.pitch, -30, "left arm back")
			expect.eq(takeoff.leftLeg.pitch, -15, "one leg back at takeoff")
			for _, t in { 0.3, 0.45 } do
				local apex = Sampler.sample(Clips.AirUp, t)
				for _, arm in { apex.rightArm, apex.leftArm } do
					expect.eq(arm.pitch, 15, `T arms at {t}`)
					expect.eq(arm.roll, 85, `T arms at {t}`)
				end
				expect.eq(apex.rightLeg.pitch, apex.leftLeg.pitch, "legs together")
			end
			local down = Sampler.sample(Clips.AirDown, 0)
			expect.eq(down.rightArm.roll, 25, "descent: arms down to roll 25")
			local fall = Sampler.sample(Clips.Fall, 0)
			expect.eq(fall.rightArm.pitch, 10, "stepping off a ledge: T arms")
			expect.eq(fall.rightArm.roll, 80)
			for _, name in { "AirUp", "AirDown", "Fall" } do
				for _, k in Clips[name].keys do
					expect.truthy(k.pose.root.pitch >= 0 and k.pose.root.pitch <= 5, name .. " torso upright")
				end
			end
		end,
		["damp and wrapDeg"] = function()
			expect.eq(Sampler.damp(0, 10, 1, 0), 10, "zero tau jumps")
			expect.truthy(near(Sampler.damp(0, 10, 0.1, 0.1), 10 * (1 - math.exp(-1)), 0.01), "one time constant")
			expect.eq(Sampler.wrapDeg(190), -170)
			expect.eq(Sampler.wrapDeg(-190), 170)
			expect.eq(Sampler.wrapDeg(45), 45)
		end,
		["roll somersaults forward and ends in a crouch"] = function()
			local roll = Clips.Roll
			expect.truthy(near(Sampler.sample(roll, 0).root.pitch, 0), "start")
			local inverted = Sampler.sample(roll, 0.2).root.pitch
			expect.truthy(inverted > 160 and inverted < 200, `upside down at 0.2 s ({inverted})`)
			expect.truthy(near(Sampler.sample(roll, 0.5).root.pitch, 390), "a full turn into a 30 degree crouch")
			local previous = -1
			for i = 0, 10 do
				local pitch = Sampler.sample(roll, i * 0.05).root.pitch
				expect.truthy(pitch > previous, "always turning forward")
				previous = pitch
			end
			expect.truthy(near(Sampler.sample(roll, 0.25).root.pos.Y, -1.5), "sinks 1.5 at mid-roll")
			expect.truthy(near(Sampler.sample(roll, 0.5).root.pos.Y, -0.8), "low crouch at the end")
			expect.truthy(near(Sampler.sample(roll, 0.1).rightArm.roll, 80), "arms out to the sides at entry")
			expect.truthy(near(Sampler.sample(roll, 0.25).rightArm.pitch, 170), "arms beside the head inverted")
			expect.truthy(near(Sampler.sample(roll, 0.25).rightLeg.pitch, 0), "legs straight inverted")
			expect.truthy(near(Sampler.sample(roll, 0.5).rightArm.pitch, 30), "arms forward at the exit")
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
			expect.eq(Stance.twistFor("revolver", false, false), 24)
			expect.eq(Stance.twistFor("rifle", true, false), -10)
			expect.eq(Stance.twistFor("rifle", false, false), -18)
			expect.eq(Stance.twistFor("rifle", true, true), -18)
			expect.eq(Stance.twistFor("sniper", false, false), -18)
			expect.eq(Stance.twistFor("shotgun", true, false), -10)
			expect.eq(Stance.twistFor("grenade", false, false), 0)
			expect.eq(Stance.twistFor("unarmed", true, false), 0, "empty hands do not twist")
			expect.eq(Stance.twistFor("unarmed", false, false), 0)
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
			for _, class in { "rifle", "sniper", "shotgun", "revolver" } do
				local right = Stance.aimArms(class, 5, -10, 0, -18)
				local world = CFrame.Angles(0, math.rad(-18), 0):VectorToWorldSpace(armDown("right", right))
				expect.truthy(degreesBetween(world, aimDir(5, -10)) < 1, class .. " right arm")
			end
			local _, pistolLeft = Stance.aimArms("pistol", 0, 20, 0, 30)
			expect.eq(pistolLeft.pitch, 0, "the pistol's off hand is free: it hangs with no clip arm")
			expect.eq(pistolLeft.roll, 3)
			local _, rifleLeft = Stance.aimArms("rifle", 0, 0, 0, -18)
			expect.truthy(rifleLeft.roll < -15, "the rifle's left arm reaches across to the fore-end")
			local _, shotgunLeft = Stance.aimArms("shotgun", 0, 0, 0, -18)
			expect.truthy(near(shotgunLeft.roll, -30, 3), "the shotgun's left arm, roll -30")
		end,
		["Stance holds per class"] = function()
			local swing = { pitch = -18, roll = 4 }
			-- pistol: right arm straight forward (pitch 90 plus the aim), 10 inward of the camera; left arm free.
			local right, left = Stance.lowArms("pistol", 0, 0, 24, swing)
			local world = CFrame.Angles(0, math.rad(24), 0):VectorToWorldSpace(armDown("right", right))
			expect.truthy(degreesBetween(world, aimDir(10, 0)) < 1, "ready points level, 10 inward")
			expect.eq(left, swing, "the left arm keeps the stride swing")
			local upRight = Stance.lowArms("pistol", 20, 0, 24, swing)
			local upWorld = CFrame.Angles(0, math.rad(24), 0):VectorToWorldSpace(armDown("right", upRight))
			expect.truthy(degreesBetween(upWorld, aimDir(10, 20)) < 1, "it follows the aim pitch")
			expect.eq(Stance.offArm(swing, 30), swing, "a clip arm takes no tilt")
			expect.eq(Stance.offArm(nil, 10).pitch, 10, "the rest takes the tilt")
			-- revolver: up beside the head, the free left arm spread 15.
			local revRight, revLeft = Stance.lowArms("revolver", 0, 0, 24, swing)
			expect.eq(revRight.pitch, 145)
			expect.eq(revRight.roll, 9)
			expect.eq(revLeft.pitch, swing.pitch, "the left arm swings")
			expect.eq(revLeft.roll, 15, "spread")
			-- rifle: low ready right arm, the left arm hangs free a little out and swings.
			local rifleRight, rifleLeft = Stance.lowArms("rifle", 0, 0, -18, swing)
			expect.eq(rifleRight.pitch, 60)
			expect.eq(rifleRight.roll, 30)
			expect.eq(rifleLeft.pitch, swing.pitch, "the rifle's left arm swings with the stride")
			expect.eq(rifleLeft.roll, 8)
			local _, hanging = Stance.lowArms("rifle", 0, 0, -18, nil)
			expect.eq(hanging.pitch, 0, "and hangs with no clip arm")
			-- sniper, shotgun: two-handed carries.
			local sniperRight, sniperLeft = Stance.lowArms("sniper", 0, 0, -18, swing)
			expect.eq(sniperRight.pitch, 70)
			expect.eq(sniperRight.roll, -10)
			expect.eq(sniperLeft.pitch, 75)
			expect.eq(sniperLeft.roll, -35)
			local shotgunRight, shotgunLeft = Stance.lowArms("shotgun", 0, 0, -18, swing)
			expect.eq(shotgunRight.pitch, 100)
			expect.eq(shotgunRight.roll, -15)
			expect.eq(shotgunLeft.pitch, 95)
			expect.eq(shotgunLeft.roll, -30)
			-- grenade: right arm up-forward, left arm the clip's; no aim pose.
			local grenadeRight, grenadeLeft = Stance.lowArms("grenade", 0, 0, 0, swing)
			expect.eq(grenadeRight.pitch, 130)
			expect.eq(grenadeLeft, swing)
			local aimRight = Stance.aimArms("grenade", 0, 30, 0, 0, swing)
			expect.eq(aimRight.pitch, 130, "the grenade never aims")
			-- the tilt raises the held arms with the body.
			local tilted = Stance.lowArms("sniper", 0, 10, -18, swing)
			expect.eq(tilted.pitch, 80)
			-- rifle jump: high port, gun at head height.
			local airRight = Stance.airArms("rifle", 0)
			expect.eq(airRight.pitch, 110)
			expect.eq((Stance.airArms("pistol", 0)), nil, "other classes keep their hold in the air")
		end,
		["every weapon class has a hold"] = function()
			for _, class in Stance.CLASSES do
				local right, left = Stance.lowArms(class, 0, 0, 0, nil)
				expect.truthy(right ~= nil and left ~= nil, class .. " low hold")
				local aimRight, aimLeft = Stance.aimArms(class, 0, 0, 0, 0, nil)
				expect.truthy(aimRight ~= nil and aimLeft ~= nil, class .. " aim hold")
			end
			for id, def in Weapons.list do
				expect.truthy(Stance.isClass(def.class), `{id} class {def.class} has a hold`)
				expect.eq(Stance.classFor(id), def.class, id)
			end
			expect.eq(Stance.classFor("NOPE"), nil, "an unknown id is unarmed")
			expect.eq(Stance.classFor(nil), nil, "no weapon is unarmed")
			for class in Weapons.longClasses do
				expect.truthy(Stance.isLong(class), class .. " is long")
			end
			expect.truthy(not Stance.isLong("pistol"), "the pistol is not long")
		end,
		["unarmed arms are never overridden by a stance"] = function()
			local swing = { pitch = 25, roll = 2 }
			local right, left = Stance.lowArms("unarmed", 10, 5, 0, swing)
			expect.eq(right, nil, "no right arm: the clip's shows")
			expect.eq(left, nil, "no left arm: the clip's shows")
			local aimRight, aimLeft = Stance.aimArms("unarmed", 0, 10, 5, 0, swing)
			expect.eq(aimRight, nil)
			expect.eq(aimLeft, nil)
			expect.truthy(not Stance.canAim("unarmed"), "empty hands never aim")
			expect.truthy(not Stance.isClass("unarmed"))
			expect.eq((Stance.airArms("unarmed", 0)), nil)
			expect.eq(Stance.gripDir("unarmed", 1, 1, 1), nil)
		end,
		["aim timing: snap up in 0.1 s, drop 0.25 s after the last shot"] = function()
			expect.eq(Stance.FIRE_SECONDS, 0.25)
			expect.eq(Stance.aimFade("rifle", true), 0.1)
			expect.eq(Stance.aimFade("rifle", false), 0.25)
			expect.eq(Stance.aimFade("revolver", true), 0.1)
			expect.eq(Stance.aimFade("revolver", false), 0.3, "the revolver returns up over 0.3 s")
			expect.truthy(not Stance.canAim("grenade"), "the grenade has no aim pose")
			expect.truthy(Stance.canAim("sniper"))
		end,
		["grip directions point the barrel where the class holds it"] = function()
			local function elevation(dir: Vector3): number
				return math.deg(math.asin(dir.Y))
			end
			expect.eq(Stance.gripDir("pistol", 0, 0, 0), nil, "the pistol continues the arm line")
			expect.eq(Stance.gripDir("revolver", 1, 0, 0), nil, "so does the revolver, barrel up the arm")
			local rifle = Stance.gripDir("rifle", 0, 0, 0)
			expect.truthy(near(elevation(rifle), -65, 1), "rifle low ready: muzzle 65 below the horizontal")
			expect.truthy(rifle.Z < 0, "in front")
			local carry = Stance.gripDir("rifle", 1, 0, 0)
			expect.truthy(carry.Y > 0 and carry.Z < 0 and carry.X < 0, "sprint: up, forward and across the chest")
			expect.truthy(near(elevation(Stance.gripDir("sniper", 0, 0, 0)), 12, 1), "sniper 12 above")
			expect.truthy(near(elevation(Stance.gripDir("shotgun", 0, 0, 0)), 55, 1), "shotgun 55 above")
			local pumped = Stance.gripDir("shotgun", 0, 0, 1)
			expect.truthy(pumped.X < -0.5, "the pump turns the shotgun across the body")
			for _, dir in { rifle, carry, pumped, Stance.gripDir("rifle", 0.5, 0.3, 0) } do
				expect.truthy(near(dir.Magnitude, 1, 1e-6), "unit length")
			end
		end,
		["shotgun pump and grenade lean"] = function()
			expect.eq(Stance.pumpWeight(nil), 0)
			expect.eq(Stance.pumpWeight(-0.1), 0)
			expect.truthy(near(Stance.pumpWeight(0.25), 1, 1e-9), "full at the middle")
			expect.eq(Stance.pumpWeight(0.5), 0, "over after 0.5 s")
			expect.eq(Stance.grenadeLean(-35), 35, "looking down pitches the torso forward")
			expect.eq(Stance.grenadeLean(-70), 40, "up to 40")
			expect.eq(Stance.grenadeLean(15), 0, "not back")
		end,
		["upright clip numbers: idle, walk, run, back and strafe"] = function()
			for _, k in Clips.Idle.keys do
				expect.eq(k.pose.root.pitch, 0, "idle root pitch 0")
				expect.eq(k.pose.neck.pitch, 0, "idle neck 0")
				expect.eq(k.pose.rightArm.roll, 3, "arms barely off the body")
				expect.truthy(math.abs(k.pose.rightArm.pitch) <= 2, "breathing +-2")
				expect.truthy(k.pose.root.pos.Y >= 0 and k.pose.root.pos.Y <= 0.05 + 1e-6, "chest rise 0.05")
			end
			expect.eq(Clips.Walk.keys[1].pose.root.pitch, 0)
			expect.eq(Clips.Walk.keys[1].pose.neck.pitch, 0)
			expect.eq(Clips.Walk.keys[1].pose.rightArm.roll, 0, "no spread")
			local walkLow, walkHigh = armRange(Clips.Walk, "rightArm", "pitch")
			expect.truthy(walkLow >= -32 and walkLow < -28 and walkHigh <= 32 and walkHigh > 28, "arms +-32")
			local legLow, legHigh = armRange(Clips.Walk, "rightLeg", "pitch")
			expect.truthy(legLow >= -28 and legHigh <= 28, "legs +-28")
			expect.eq(Clips.Run.keys[1].pose.root.pitch, 12)
			expect.eq(Clips.Run.keys[1].pose.neck.pitch, 12)
			expect.eq(Clips.Run.keys[1].pose.rightArm.roll, 15, "the sprint arms spread 15")
			local runLow, runHigh = armRange(Clips.Run, "rightArm", "pitch")
			expect.truthy(runHigh > 90 and runLow < -65, `sprint arms pump from {runLow} to {runHigh}`)
			expect.eq(Clips.WalkBack.keys[1].pose.root.pitch, 0)
			local backLow, backHigh = armRange(Clips.WalkBack, "rightArm", "pitch")
			expect.truthy(backLow >= -30 and backHigh <= 30 and backHigh > 26, "walk back arms +-30")
			expect.eq(Clips.StrafeLeft.keys[1].pose.root.pitch, 0)
			expect.eq(Clips.StrafeRight.keys[5].pose.root.pitch, 0)
		end,
		["sprint holds: the pistol pumps forward, the revolver stays up, the rifle carries high"] = function()
			local keys = Clips.PistolSprint.keys
			expect.eq(keys[1].pose.rightArm.pitch, 70, "pumping between 70")
			expect.eq(keys[2].pose.rightArm.pitch, 95, "and 95")
			expect.eq(keys[1].pose.rightArm.roll, -10)
			for _, k in keys do
				expect.eq(k.pose.leftArm, nil, "left arm not driven")
			end
			local revLow, revHigh = armRange(Clips.RevolverSprint, "rightArm", "pitch")
			expect.eq(revLow, 125)
			expect.eq(revHigh, 135)
			local rifle = Clips.RifleSprint.keys
			expect.eq(rifle[1].pose.rightArm.roll, -15, "across the chest")
			local leftLow, leftHigh = armRange(Clips.RifleSprint, "leftArm", "pitch")
			expect.eq(leftLow, -35, "the left arm pumps")
			expect.eq(leftHigh, 20)
		end,
		["draws end on the hold and the revolver idle wobbles"] = function()
			expect.eq(Sampler.sample(Clips.PistolDraw, 0.1).rightArm.pitch, 150, "muzzle-up flick")
			expect.eq(Sampler.sample(Clips.PistolDraw, 0.3).rightArm.pitch, 90, "then level")
			local revolver = Clips.RevolverDraw
			expect.eq(Sampler.sample(revolver, 0).rightArm.pitch, 30)
			expect.eq(Sampler.sample(revolver, 0.15).rightArm.pitch, 90)
			expect.truthy(Sampler.sample(revolver, 0.3).rightArm.pitch > Stance.REVOLVER_UP.pitch, "overshoot")
			expect.eq(Sampler.sample(revolver, 0.4).rightArm.pitch, Stance.REVOLVER_UP.pitch)
			local wobble = Clips.RevolverIdle
			expect.eq(Sampler.sample(wobble, 0).rightArm.pitch, -5)
			expect.eq(Sampler.sample(wobble, 0.9).rightArm.pitch, 5, "rises over 0.9 s")
			expect.eq(Sampler.sample(wobble, 2.4).rightArm.pitch, -5, "falls over 1.5 s")
		end,
		["grenade throw: an underarm windmill released at 0.65 s"] = function()
			local throw = Clips.GrenadeThrow
			local function at(t: number): any
				return Sampler.sample(throw, t)
			end
			expect.eq(at(0).rightArm.pitch, Stance.GRENADE_RIGHT.pitch, "starts at the hold")
			expect.eq(at(0.25).rightArm.roll, 90, "out sideways")
			expect.eq(at(0.45).rightArm.pitch, -45, "down and back, held")
			expect.eq(at(0.7).rightArm.pitch, 90, "level forward after the release")
			expect.truthy(Stance.THROW_RELEASE > 0.6 and Stance.THROW_RELEASE < 0.7, "release on the forward swing")
			expect.eq(at(0.95).rightArm.pitch, 135, "follow-through")
			expect.eq(at(0.95).leftArm.pitch, -40, "left arm back")
			expect.eq(at(0.95).root.yaw, 15, "torso twisted")
			expect.eq(at(1.15).rightArm.pitch, Stance.GRENADE_RIGHT.pitch, "back to the hold")
		end,
		["crouch clips"] = function()
			local crouch = Clips.Crouch
			expect.eq(crouch.length, 2.4)
			expect.eq(crouch.loop, true)
			expect.eq(#crouch.keys, 3)
			for _, k in crouch.keys do
				expect.eq(k.ease, "sine")
				expect.eq(k.pose.root.pitch, 40)
				expect.eq(k.pose.root.yaw, -20, "turned 20 to the right of the camera")
				expect.eq(k.pose.rightArm.pitch, 40, "arms hang world-vertical")
				expect.truthy(k.pose.rightLeg.pitch > 80 and k.pose.leftLeg.pitch > 80, "legs folded forward")
				-- The head drops about 1.3: the root drop plus the pitch's own 1.5 * (1 - cos 40).
				local drop = -k.pose.root.pos.Y + 1.5 * (1 - math.cos(math.rad(40)))
				expect.truthy(near(drop, 1.3, 0.05), `head drop {drop}`)
			end
			local low, high = crouch.keys[1].pose.root.pos.Y, crouch.keys[2].pose.root.pos.Y
			expect.truthy(high > low, "rises at the top of the breath")
			local walk = Clips.CrouchWalk
			expect.eq(walk.length, 1)
			expect.eq(walk.loop, true)
			expect.eq(#walk.keys, 5)
			for i, t in { 0, 0.25, 0.5, 0.75, 1 } do
				expect.eq(walk.keys[i].t, t, "key time")
				expect.eq(walk.keys[i].ease, "sine")
				expect.eq(walk.keys[i].pose.root.pitch, 40)
				expect.eq(walk.keys[i].pose.neck.pitch, 30)
			end
			expect.eq(walk.keys[1].pose.rightLeg.pitch, 105)
			expect.eq(walk.keys[1].pose.leftLeg.pitch, 75)
			expect.eq(walk.keys[3].pose.rightLeg.pitch, 75)
			expect.eq(walk.keys[3].pose.leftLeg.pitch, 105)
			local armLow, armHigh = armRange(walk, "rightArm", "pitch")
			expect.eq(armHigh - armLow, 12, "arms swing +-6")
			expect.truthy(walk.keys[2].pose.root.pos.Y > walk.keys[1].pose.root.pos.Y, "higher at the passing keys")
			expect.eq(walk.keys[5].pose.rightLeg.pitch, walk.keys[1].pose.rightLeg.pitch, "loop closes")
			expect.eq(walk.keys[5].pose.root.yaw, walk.keys[1].pose.root.yaw, "yaw closes")
		end,
		["slide and dive"] = function()
			local slide = Sampler.sample(Clips.Slide, 0)
			expect.eq(slide.rightArm.pitch, 70, "right arm across the chest")
			expect.eq(slide.rightArm.roll, -60)
			expect.eq(slide.leftArm.pitch, 150, "left arm out by the head")
			expect.eq(slide.leftArm.roll, 40)
			expect.truthy(math.abs(slide.rightLeg.pitch - slide.leftLeg.pitch) <= 2, "legs together")
			local start = Sampler.sample(Clips.DiveStart, 0.2)
			expect.eq(start.rightArm.pitch, 140, "takeoff: the right arm reaches")
			expect.eq(start.leftArm.roll, 80, "the left out to the side")
			local wide = Sampler.sample(Clips.Dive, 0)
			expect.eq(wide.rightArm.roll, 90, "flight: arms straight out to the sides")
			local swept = Sampler.sample(Clips.Dive, 0.6)
			expect.eq(swept.rightArm.pitch, 130, "then swept forward")
			expect.eq(swept.rightArm.roll, 70)
			expect.eq(Stance.DIVE_LONG.pitch, 170, "a long gun reaches straight ahead")
		end,
		["ledge grab: hang, pull, over the top, crouch, stand in 0.9 s"] = function()
			local mantle = Clips.Mantle
			expect.eq(mantle.length, 0.9)
			expect.eq(mantle.loop, false)
			for _, t in { 0, 0.1, 0.15 } do
				local hang = Sampler.sample(mantle, t)
				expect.truthy(near(hang.rightArm.pitch, 175, 1e-9), `both arms straight up at {t}`)
				expect.truthy(near(hang.leftArm.pitch, 175, 1e-9), `both arms straight up at {t}`)
				expect.truthy(near(hang.root.pitch, 0, 1e-9), "body straight against the wall")
			end
			local pull = Sampler.sample(mantle, 0.35)
			expect.eq(pull.root.pitch, 70)
			expect.eq(pull.rightArm.pitch, 90, "forearm on the top")
			expect.eq(pull.leftArm.pitch, 120)
			local over = Sampler.sample(mantle, 0.5)
			expect.eq(over.rightArm.pitch, 30, "arms 30 down")
			expect.eq(over.rightLeg.pitch, 70, "legs tucked")
			local crouch = Sampler.sample(mantle, 0.6)
			expect.eq(crouch.root.pitch, 35)
			expect.truthy(near(crouch.root.pos.Y, -0.8, 1e-6), "crouched 0.8 down")
			local stand = Sampler.sample(mantle, 0.9)
			expect.eq(stand.root.pitch, 0, "standing")
			expect.eq(stand.root.pos.Y, 0)
		end,
		["wall run and sidestep mirror by side"] = function()
			local right = Sampler.sample(Clips.WallRunRight, 0)
			local left = Sampler.sample(Clips.WallRunLeft, 0)
			expect.eq(right.root.roll, -35, "wall on the right: feet to the right, head away")
			expect.eq(left.root.roll, 35)
			expect.eq(right.root.pitch, 10)
			expect.eq(right.leftArm.roll, 35, "the outside arm hangs world-vertical")
			expect.eq(right.rightArm.pitch, 30, "the wall-side arm")
			expect.eq(left.rightArm.roll, 35)
			expect.eq(right.rightLeg.pitch, 40, "legs +-40")
			expect.eq(Sampler.sample(Clips.WallRunRight, 0.25).rightLeg.pitch, -40, "a step every 0.25 s")
			local stepRight = Sampler.sample(Clips.SidestepRight, 0.15)
			local stepLeft = Sampler.sample(Clips.SidestepLeft, 0.15)
			expect.eq(stepRight.root.roll, 30, "rolls into the step")
			expect.eq(stepLeft.root.roll, -30)
			expect.truthy(near(stepRight.root.pos.Y, -0.6, 1e-6), "drops 0.6")
			expect.eq(stepRight.leftArm.roll, 60, "the trailing arm flies out")
			expect.eq(stepRight.leftLeg.roll, 25, "the trailing leg swings out")
			expect.eq(stepLeft.rightArm.roll, 60)
			expect.eq(stepLeft.rightLeg.roll, 25)
			expect.eq(Sampler.sample(Clips.SidestepRight, 0).rightArm.pitch, 15, "the gun arm drops to 15")
			expect.eq(Sampler.sample(Clips.SidestepRight, 0.3).root.roll, 0, "back upright")
		end,
	}
end

return makeTests()
