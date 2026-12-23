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

	-- A clip's pose at t as Sampler.CHANNELS numbers.
	local function channels(clip: any, t: number): { number }
		return Sampler.flatten(Sampler.sample(clip, t))
	end

	-- Per channel, the fastest a clip moves over one cycle (central differences, units per clip second).
	local function peakSpeeds(clip: any, eps: number): { number }
		local peak = table.create(Sampler.CHANNELS, 0)
		for i = 0, 399 do
			local t = clip.length * i / 400
			local ahead, behind = channels(clip, t + eps), channels(clip, t - eps)
			for c = 1, Sampler.CHANNELS do
				peak[c] = math.max(peak[c], math.abs(ahead[c] - behind[c]) / (2 * eps))
			end
		end
		return peak
	end

	-- Clips with at least one "cubic" key, by name.
	local function cubicClips(): { [string]: any }
		local out: { [string]: any } = {}
		for name, clip in Clips do
			for _, k in clip.keys do
				if k.ease == "cubic" then
					out[name] = clip
					break
				end
			end
		end
		return out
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
			for _, kind in { "linear", "sine", "out", "in", "cubic" } do
				expect.eq(Sampler.ease(kind, 0), 0, kind)
				expect.truthy(near(Sampler.ease(kind, 1), 1, 1e-9), kind)
			end
			expect.truthy(near(Sampler.ease("linear", 0.3), 0.3, 1e-9), "linear")
			expect.truthy(near(Sampler.ease("sine", 0.5), 0.5, 1e-9), "sine middle")
			expect.truthy(near(Sampler.ease("out", 0.5), 0.875, 1e-9), "out")
			expect.truthy(near(Sampler.ease("in", 0.5), 0.125, 1e-9), "in")
			expect.truthy(near(Sampler.ease("cubic", 0.5), 0.5, 1e-9), "cubic middle")
			expect.truthy(near(Sampler.ease("cubic", 0.25), 0.15625, 1e-9), "cubic is smoothstep by name")
		end,
		["smooth is a clamped smoothstep"] = function()
			expect.eq(Sampler.smooth(0), 0)
			expect.eq(Sampler.smooth(1), 1)
			expect.truthy(near(Sampler.smooth(0.5), 0.5, 1e-12), "middle")
			expect.eq(Sampler.smooth(-1), 0, "clamped below")
			expect.eq(Sampler.smooth(2), 1, "clamped above")
		end,
		["extrapolate carries a velocity that halves every half-life"] = function()
			local x, v, h = 12, 300, 0.03
			expect.eq(Sampler.extrapolate(x, v, 0, h), x, "starts where it is")
			local start = (Sampler.extrapolate(x, v, 1e-5, h) - x) / 1e-5
			expect.truthy(near(start, v, 0.05), `starts at its own speed ({start})`)
			expect.truthy(near(Sampler.extrapolate(x, v, 10, h), x + v * h / math.log(2), 1e-6), "comes to rest")
			expect.eq(Sampler.extrapolate(x, v, 0.1, 0), x, "a zero half-life stops dead")
		end,
		["flatten and unflatten use the fixed channel order"] = function()
			expect.eq(Sampler.CHANNELS, 21)
			local neutral = Sampler.flatten(Sampler.neutral())
			expect.eq(#neutral, Sampler.CHANNELS)
			for c = 1, Sampler.CHANNELS do
				expect.eq(neutral[c], 0, `neutral channel {c}`)
			end
			local back = Sampler.unflatten(neutral)
			for _, joint in Rig6.KEYS do
				expect.truthy(back[joint] ~= nil, joint .. " set")
				expect.eq(back[joint].pitch, 0, joint)
			end
			local partial = { rightArm = { pitch = 30 }, root = { yaw = 7, pos = Vector3.new(0, -1, 0) } }
			local flat = Sampler.flatten(partial)
			expect.eq(flat[3], 7, "root yaw is channel 3")
			expect.truthy(near(flat[5], -1, 1e-6), "root pos Y is channel 5")
			expect.eq(flat[10], 30, "right arm pitch is channel 10")
			expect.eq(flat[11], 0, "a missing field is 0")
			expect.eq(flat[19], 0, "a missing joint is 0")
			local pose = Sampler.unflatten(flat)
			expect.eq(pose.rightArm.pitch, 30)
			expect.eq(pose.rightArm.roll, 0)
			expect.eq(pose.root.yaw, 7)
			expect.truthy(near(pose.root.pos.Y, -1, 1e-6), "pos")
			expect.eq(pose.leftLeg.pitch, 0)
			local again = Sampler.flatten(pose)
			for c = 1, Sampler.CHANNELS do
				expect.truthy(near(again[c], flat[c], 1e-6), `round trip channel {c}`)
			end
		end,
		["cubic clips pass exactly through every key"] = function()
			for _, name in { "Walk", "Run", "CrouchWalk", "GrenadeThrow", "Roll" } do
				local clip = Clips[name]
				for i, k in clip.keys do
					-- Every field the key sets, as channels; unset channels read 0 both ways.
					local want, got = Sampler.flatten(k.pose), channels(clip, k.t)
					for c = 1, Sampler.CHANNELS do
						expect.truthy(near(got[c], want[c], 1e-9), `{name} key {i} channel {c}: {got[c]} vs {want[c]}`)
					end
				end
			end
		end,
		["cubic gaits are C1 through every key and across the loop seam"] = function()
			local eps = 1e-5
			for _, name in { "Walk", "Run" } do
				local clip = Clips[name]
				local peak = peakSpeeds(clip, eps)
				for i = 2, #clip.keys - 1 do
					local t = clip.keys[i].t
					local at, before, after = channels(clip, t), channels(clip, t - eps), channels(clip, t + eps)
					for c = 1, Sampler.CHANNELS do
						local left, right = (at[c] - before[c]) / eps, (after[c] - at[c]) / eps
						local gap = math.abs(left - right)
						expect.truthy(gap <= 0.01 * peak[c] + 1e-6, `{name} key {i} channel {c}: {left} vs {right}`)
					end
				end
				local e1, e2 = channels(clip, 1 - eps), channels(clip, 1 - 2 * eps)
				local s1, s2 = channels(clip, eps), channels(clip, 2 * eps)
				for c = 1, Sampler.CHANNELS do
					local ending, starting = (e1[c] - e2[c]) / eps, (s2[c] - s1[c]) / eps
					local gap = math.abs(ending - starting)
					expect.truthy(gap <= 0.01 * peak[c] + 1e-6, `{name} seam channel {c}: {ending} vs {starting}`)
				end
			end
		end,
		["cubic segments never overshoot their keys"] = function()
			for name, clip in cubicClips() do
				local keys = clip.keys
				for i = 1, #keys - 1 do
					local k0, k1 = keys[i], keys[i + 1]
					if k0.ease ~= "cubic" or k1.t <= k0.t then
						continue
					end
					local p0, p1 = Sampler.flatten(k0.pose), Sampler.flatten(k1.pose)
					for j = 0, 19 do
						local v = Sampler.flatten(Sampler.sample(clip, k0.t + (k1.t - k0.t) * j / 20))
						for c = 1, Sampler.CHANNELS do
							local low, high = math.min(p0[c], p1[c]), math.max(p0[c], p1[c])
							expect.truthy(
								v[c] >= low - 1e-6 and v[c] <= high + 1e-6,
								`{name} segment {i} channel {c}: {v[c]} outside {low}..{high}`
							)
						end
					end
				end
			end
		end,
		["cubic gaits do not stop dead mid-swing"] = function()
			local function legSpeed(clip: any, t: number): number
				local eps = 1e-5
				local ahead = Sampler.sample(clip, t + eps).rightLeg.pitch
				local behind = Sampler.sample(clip, t - eps).rightLeg.pitch
				return math.abs(ahead - behind) / (2 * eps)
			end
			local walk = legSpeed(Clips.Walk, 2 / 8)
			expect.truthy(walk > 60, `walk right leg at the passing key moves {walk} per cycle second`)
			local run = legSpeed(Clips.Run, 6 / 8)
			expect.truthy(run > 300, `run right leg mid whip moves {run} per cycle second`)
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
			expect.eq(Clips.Run.stride, 12.5)
			expect.eq(Clips.Crawl.stride, 3)
		end,
		["gait cycles match the reference timing"] = function()
			-- Seconds per cycle = stride / speed: walk 1.05 s at 16, sprint 0.5 s at 25, back-pedal 1.0 s at 16,
			-- backward sprint 0.5 s at 20, crouch-walk 0.9 s at 8.
			expect.truthy(near(Clips.Walk.stride / 16, 1.05, 0.02), "walk")
			expect.truthy(near(Clips.Run.stride / 25, 0.5, 0.01), "run")
			expect.truthy(near(Clips.WalkBack.stride / 16, 1.0, 0.01), "walk back")
			expect.truthy(near(Clips.RunBack.stride / 20, 0.5, 0.01), "run back")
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
				RunBack = { 1, true },
				Air = { 0.7, false },
				AirUp = { 0.7, false },
				AirDown = { 0.6, true },
				Fall = { 0.6, true },
				Land = { 0.25, false },
				Slide = { 0.4, true },
				DiveStart = { 0.2, false },
				Dive = { 0.8, true },
				DiveRecover = { 0.3, false },
				Prone = { 2.5, true },
				ProneBack = { 1.6, true },
				GetUpBack = { 0.45, false },
				Crawl = { 1, true },
				Roll = { 0.6, false },
				Vault = { 0.35, false },
				Mantle = { 0.7, false },
				Crouch = { 2.4, true },
				CrouchWalk = { 1, true },
				WallRunRight = { 0.5, true },
				WallRunLeft = { 0.5, true },
				SidestepRight = { 0.3, false },
				SidestepLeft = { 0.3, false },
				PistolDraw = { 0.6, false },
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
				"RunBack",
				"StrafeRight",
				"StrafeLeft",
				"AirUp",
				"AirDown",
				"Fall",
				"Slide",
				"DiveStart",
				"Dive",
				"DiveRecover",
				"Prone",
				"ProneBack",
				"GetUpBack",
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
					expect.eq(keys[i].ease, "cubic", name .. " easing")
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
			for _, name in { "WalkBack", "RunBack", "StrafeRight", "StrafeLeft" } do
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
			local reach = Sampler.sample(Clips.AirUp, 0.15)
			expect.eq(reach.rightArm.pitch, 120, "right arm forward-up, the hand just above the shoulder")
			expect.eq(reach.rightArm.roll, 30)
			expect.eq(reach.leftArm.pitch, -30, "left arm back")
			expect.eq(reach.rightLeg.pitch, -30, "the right leg trails at takeoff")
			expect.eq(reach.leftLeg.pitch, 0)
			local held = Sampler.sample(Clips.AirUp, 0.2)
			expect.eq(held.rightArm.pitch, 120, "the reach holds")
			expect.eq(held.rightArm.roll, 30)
			expect.truthy(near(held.leftArm.pitch, -30, 2), "left arm still back")
			expect.truthy(held.rightLeg.pitch < -18, "the right leg still trails")
			for _, t in { 0.34, 0.38, 0.42 } do
				local apex = Sampler.sample(Clips.AirUp, t)
				expect.eq(apex.rightArm.pitch, 80, `T at {t}: the right arm about 20 forward`)
				expect.eq(apex.rightArm.roll, 70, `T at {t}`)
				expect.eq(apex.leftArm.pitch, -30, `T at {t}: the left arm a little back`)
				expect.eq(apex.leftArm.roll, 78, `T at {t}`)
				expect.eq(apex.rightLeg.pitch, apex.leftLeg.pitch, "legs together")
			end
			local landing = Sampler.sample(Clips.AirUp, 0.6)
			expect.eq(landing.rightArm.roll, 70, "touchdown: still spread, the landing fade lowers the arms")
			expect.eq(landing.leftArm.roll, 62)
			local down = Sampler.sample(Clips.AirDown, 0)
			expect.eq(down.rightArm.roll, 70, "long air time: the arms stay spread")
			expect.eq(down.leftArm.roll, 78)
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
			local inverted = Sampler.sample(roll, 0.33).root.pitch
			expect.truthy(inverted > 180 and inverted < 230, `upside down at 0.33 s ({inverted})`)
			expect.truthy(near(Sampler.sample(roll, 0.55).root.pitch, 370), "past a full turn by 0.55 s")
			expect.truthy(near(Sampler.sample(roll, 0.6).root.pitch, 400), "a full turn into a 40 degree crouch")
			local previous = -1
			for i = 0, 30 do
				local pitch = Sampler.sample(roll, i / 50).root.pitch
				expect.truthy(pitch > previous, "always turning forward")
				previous = pitch
			end
			expect.truthy(near(Sampler.sample(roll, 0.38).root.pos.Y, -2.05), "on the shoulders inverted")
			expect.truthy(near(Sampler.sample(roll, 0.6).root.pos.Y, -0.4), "a low crouch at the end")
			expect.truthy(near(Sampler.sample(roll, 0.08).rightArm.roll, 85), "arms out to the sides at entry")
			expect.truthy(near(Sampler.sample(roll, 0.38).rightArm.pitch, 120), "forearms flat beside the head")
			expect.truthy(near(Sampler.sample(roll, 0.38).rightLeg.pitch, 20), "legs straight up inverted")
			expect.truthy(near(Sampler.sample(roll, 0.6).rightArm.pitch, 40), "arms forward at the exit")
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
		["Stance.neckAlong looks along the direction and stays level"] = function()
			for _, lean in { 0, 25 } do
				local torso = CFrame.Angles(math.rad(-lean), 0, math.rad(lean / 2))
				local up = torso:VectorToObjectSpace(Vector3.new(0, 1, 0))
				for yaw = -120, 120, 15 do
					for pitch = -60, 60, 20 do
						local want = aimDir(yaw, pitch)
						local angles = Stance.neckAlong(torso:VectorToObjectSpace(want), up)
						local head = torso * placed(NECK_C0, Rig6.toTransform("neck", angles), NECK_C1)
						local err = degreesBetween(head.LookVector, want)
						local at = `lean {lean} yaw {yaw} pitch {pitch}`
						expect.truthy(err < 0.5, `{at} looks {err} degrees off`)
						expect.truthy(near(head.RightVector.Y, 0, 1e-3), `{at} is tilted`)
						expect.truthy(head.UpVector.Y > 0, `{at} is upside down`)
					end
				end
			end
		end,
		["Stance twist follows the plan numbers"] = function()
			expect.eq(Stance.twistFor("pistol", true, false), 12)
			expect.eq(Stance.twistFor("pistol", false, false), 24)
			expect.eq(Stance.twistFor("pistol", true, true), 30)
			expect.eq(Stance.twistFor("revolver", false, false), 12)
			expect.eq(Stance.twistFor("rifle", true, false), -10)
			expect.eq(Stance.twistFor("rifle", false, false), -12)
			expect.eq(Stance.twistFor("rifle", true, true), -12)
			expect.eq(Stance.twistFor("sniper", false, false), -12)
			expect.eq(Stance.twistFor("shotgun", true, false), -10)
			expect.eq(Stance.twistFor("grenade", false, false), 0)
			expect.eq(Stance.twistFor("unarmed", true, false), 0, "empty hands do not twist")
			expect.eq(Stance.twistFor("unarmed", false, false), 0)
			expect.eq(Stance.NECK_COUNTER, -0.9)
			expect.eq(Stance.TWIST_TAU, 0.12)
			expect.eq(Stance.TWIST_REVOLVER_STANDING, 12)
			expect.truthy(Stance.CARRY_SHIFT.X < 0, "the carried rifle shifts inward")
			expect.truthy(Stance.CARRY_SHIFT.Z >= 0, "and is not lifted")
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
			-- pistol: right arm straight forward (pitch 90 plus the aim), at the camera; left arm free.
			local right, left = Stance.lowArms("pistol", 0, 0, 24, swing)
			local world = CFrame.Angles(0, math.rad(24), 0):VectorToWorldSpace(armDown("right", right))
			expect.truthy(degreesBetween(world, aimDir(0, 0)) < 1, "ready points level, at the camera")
			expect.eq(left, swing, "the left arm keeps the stride swing")
			local upRight = Stance.lowArms("pistol", 20, 0, 24, swing)
			local upWorld = CFrame.Angles(0, math.rad(24), 0):VectorToWorldSpace(armDown("right", upRight))
			expect.truthy(degreesBetween(upWorld, aimDir(0, 20)) < 1, "it follows the aim pitch")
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
			expect.eq(rifleRight.pitch, 80)
			expect.eq(rifleRight.roll, -15)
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
			expect.truthy(near(elevation(rifle), -6, 1), "rifle low ready: level across the chest, 6 below")
			expect.truthy(rifle.Z < 0, "in front")
			local carry = Stance.gripDir("rifle", 1, 0, 0)
			expect.truthy(math.abs(carry.Y) < 0.05 and carry.Z < 0 and carry.X < 0, "sprint: level, across the chest")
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
				expect.eq(k.pose.rightArm.pitch, 0, "the breath moves no arm fore and aft")
				expect.truthy(k.pose.rightArm.roll >= 3 and k.pose.rightArm.roll <= 4.5, "arms barely off the body")
				expect.truthy(k.pose.root.pos.Y >= 0 and k.pose.root.pos.Y <= 0.05 + 1e-6, "chest rise 0.05")
			end
			local exhale, inhale = Clips.Idle.keys[1].pose, Clips.Idle.keys[2].pose
			expect.truthy(inhale.rightArm.roll < exhale.rightArm.roll, "the arms come in on the inhale")
			expect.eq(Clips.Walk.keys[1].pose.root.pitch, 0)
			expect.eq(Clips.Walk.keys[1].pose.neck.pitch, 0)
			expect.eq(Clips.Walk.keys[1].pose.rightArm.roll, 0, "no spread")
			local walkLow, walkHigh = armRange(Clips.Walk, "rightArm", "pitch")
			expect.truthy(near(walkLow, -36, 1e-9) and near(walkHigh, 32, 1e-9), "arms +32 / -36 on the keys")
			local legLow, legHigh = armRange(Clips.Walk, "rightLeg", "pitch")
			expect.truthy(legLow >= -28 and legHigh <= 28, "legs +-28")
			expect.eq(Clips.Run.keys[1].pose.root.pitch, 12)
			expect.eq(Clips.Run.keys[1].pose.neck.pitch, 12)
			-- t = 0: the right arm is back (spread 30), the left forward (spread 15).
			expect.truthy(near(Clips.Run.keys[1].pose.rightArm.roll, 30, 1e-9), "the back arm spreads 30")
			expect.truthy(near(Clips.Run.keys[1].pose.leftArm.roll, 15, 1e-9), "the forward arm spreads 15")
			local runLow, runHigh = armRange(Clips.Run, "rightArm", "pitch")
			expect.truthy(near(runLow, -50, 1e-9) and near(runHigh, 130, 1e-9), `sprint arms {runLow} to {runHigh}`)
			-- The twist follows the arms: with the right arm back (t = 0) the root turns right (negative yaw).
			expect.truthy(Clips.Run.keys[1].pose.root.yaw < 0, "the back arm's shoulder comes back")
			expect.eq(Clips.WalkBack.keys[1].pose.root.pitch, 0)
			local backLow, backHigh = armRange(Clips.WalkBack, "rightArm", "pitch")
			expect.truthy(near(backLow, -30, 1e-9) and near(backHigh, 30, 1e-9), "walk back arms +-30")
			for _, name in { "WalkBack", "RunBack" } do
				local first = Clips[name].keys[1].pose
				expect.truthy(first.rightLeg.pitch < 0 and first.rightArm.pitch > 0, name .. ": arm opposite its leg")
			end
			local runBackLow, runBackHigh = armRange(Clips.RunBack, "rightArm", "pitch")
			expect.truthy(near(runBackLow, -50, 1e-9) and near(runBackHigh, 115, 1e-9), "back sprint: the full pump")
			expect.truthy(near(Clips.RunBack.keys[5].pose.rightArm.roll, 30, 1e-9), "the arm swung back spreads 30")
			expect.eq(Clips.StrafeLeft.keys[1].pose.root.pitch, 0)
			expect.eq(Clips.StrafeRight.keys[5].pose.root.pitch, 0)
		end,
		["sprint holds: the pistol pumps forward, the revolver stays up, the rifle carries high"] = function()
			local pistol = Stance.PISTOL_SPRINT
			local keys = Clips.PistolSprint.keys
			expect.eq(keys[1].pose.rightArm.pitch, pistol.pitch - pistol.pump, "bobbing down")
			expect.eq(keys[2].pose.rightArm.pitch, pistol.pitch + pistol.pump, "and up with the steps")
			expect.eq(keys[1].pose.rightArm.roll, pistol.roll)
			-- The free left arm swings small and low (never the run's full pump), forward while the right leg is.
			local leftLow, leftHigh = armRange(Clips.PistolSprint, "leftArm", "pitch")
			expect.eq(leftLow, -22, "the free arm swings back to -22")
			expect.eq(leftHigh, 20, "and forward to 20")
			expect.eq(keys[1].pose.leftArm.pitch, 20, "forward at t = 0")
			for _, k in keys do
				expect.eq(k.pose.leftArm.roll, 8, "spread 8")
			end
			local revLow, revHigh = armRange(Clips.RevolverSprint, "rightArm", "pitch")
			expect.eq(revLow, Stance.REVOLVER_SPRINT.pitch - Stance.REVOLVER_SPRINT.rock)
			expect.eq(revHigh, Stance.REVOLVER_SPRINT.pitch + Stance.REVOLVER_SPRINT.rock)
			-- The revolver run's free arm hangs as low as the pistol's (never the run's full pump).
			local revLeftLow, revLeftHigh = armRange(Clips.RevolverSprint, "leftArm", "pitch")
			expect.truthy(math.max(-revLeftLow, revLeftHigh) <= 25, "the revolver free arm stays low")
			for _, k in Clips.RevolverSprint.keys do
				expect.eq(k.pose.leftArm.roll, 8, "revolver spread 8")
			end
			local rifle = Clips.RifleSprint.keys
			expect.eq(rifle[1].pose.rightArm.roll, Stance.RIFLE_SPRINT.roll, "across the chest")
			local rifleLow, rifleHigh = armRange(Clips.RifleSprint, "leftArm", "pitch")
			expect.eq(rifleLow, Stance.RIFLE_SPRINT.leftBack, "the left arm pumps")
			expect.eq(rifleHigh, Stance.RIFLE_SPRINT.leftFwd)
		end,
		["draws end on the hold and the revolver idle wobbles"] = function()
			-- The pistol rises low and forward to just past level; the arm never goes up beside the head.
			local top = Sampler.sample(Clips.PistolDraw, 0.45).rightArm.pitch
			expect.truthy(top >= 100 and top < 110, `the top of the rise is {top}`)
			for i = 0, 60 do
				local pitch = Sampler.sample(Clips.PistolDraw, i / 100).rightArm.pitch
				expect.truthy(pitch < 110, `no vertical arm at {i / 100} ({pitch})`)
			end
			expect.eq(Sampler.sample(Clips.PistolDraw, 0.6).rightArm.pitch, 90, "then level")
			expect.eq(Stance.pistolFlip(0.1), 0, "the flick waits for the low phase")
			expect.eq(Stance.pistolFlip(0.45), 60, "the muzzle is cocked up about 60")
			expect.eq(Stance.pistolFlip(0.6), 0, "and level again on the hold")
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
				expect.eq(k.ease, "cubic")
				expect.eq(k.pose.root.pitch, 50, "a hip hinge, torso 50 forward")
				expect.eq(k.pose.root.yaw, -20, "turned 20 to the right of the camera")
				expect.eq(k.pose.neck.pitch, -5, "the head droops with the torso")
				expect.eq(k.pose.rightArm.pitch, 50, "arms hang world-vertical")
				expect.truthy(k.pose.rightLeg.pitch < 45 and k.pose.leftLeg.pitch < 45, "legs hang nearly straight")
				-- The head drops about 0.96: the root drop plus the pitch's own 1.5 * (1 - cos 50).
				local drop = -k.pose.root.pos.Y + 1.5 * (1 - math.cos(math.rad(50)))
				expect.truthy(near(drop, 0.96, 0.05), `head drop {drop}`)
			end
			local low, high = crouch.keys[1].pose.root.pos.Y, crouch.keys[2].pose.root.pos.Y
			expect.truthy(high > low, "rises at the top of the breath")
			local walk = Clips.CrouchWalk
			expect.eq(walk.length, 1)
			expect.eq(walk.loop, true)
			expect.eq(#walk.keys, 5)
			for i, t in { 0, 0.25, 0.5, 0.75, 1 } do
				expect.eq(walk.keys[i].t, t, "key time")
				expect.eq(walk.keys[i].ease, "cubic")
				expect.eq(walk.keys[i].pose.root.pitch, 50)
				expect.eq(walk.keys[i].pose.neck.pitch, -5)
			end
			expect.eq(walk.keys[1].pose.rightLeg.pitch, 56)
			expect.eq(walk.keys[1].pose.leftLeg.pitch, 12)
			expect.eq(walk.keys[3].pose.rightLeg.pitch, 12)
			expect.eq(walk.keys[3].pose.leftLeg.pitch, 56)
			local armLow, armHigh = armRange(walk, "rightArm", "pitch")
			expect.eq(armHigh - armLow, 16, "arms swing +-8")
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
			expect.eq(slide.rightLeg.roll, 3, "a small gap at the feet")
			expect.eq(slide.leftLeg.roll, 3)
			local start = Sampler.sample(Clips.DiveStart, 0.2)
			expect.eq(start.rightArm.pitch, 0, "takeoff: no arm overhead")
			expect.eq(start.rightArm.roll, 85, "both arms nearly open to the T")
			expect.eq(start.leftArm.roll, 85)
			expect.eq(Sampler.sample(Clips.DiveStart, 0).rightArm.roll, 45, "out and down at the press")
			expect.eq(Sampler.sample(Clips.DiveStart, 0.1).rightArm.roll, 45, "still out and down as the body pitches")
			local wide = Sampler.sample(Clips.Dive, 0)
			expect.eq(wide.rightArm.roll, 90, "flight: arms straight out to the sides")
			local swept = Sampler.sample(Clips.Dive, 0.4)
			expect.eq(swept.rightArm.pitch, 10, "then swept 40 toward the head")
			expect.eq(swept.rightArm.roll, 130)
			expect.eq(Stance.DIVE_LONG.pitch, 170, "a long gun reaches straight ahead")
		end,
		["dive outcomes: right itself, lie on the back, get up"] = function()
			local recover = Clips.DiveRecover
			expect.eq(Sampler.sample(recover, 0).root.pitch, 80, "starts as the plank")
			expect.eq(Sampler.sample(recover, 0.1).root.pitch, 45, "half pitched at 0.1 s")
			expect.eq(Sampler.sample(recover, 0.2).root.pitch, 15, "nearly upright at 0.2 s")
			expect.eq(Sampler.sample(recover, 0.3).root.pitch, 0, "upright to land on its feet")
			local back = Sampler.sample(Clips.ProneBack, 0)
			expect.eq(back.rightArm.pitch, 90, "face-up: the arms point at the sky")
			expect.eq(back.rightLeg.pitch, 0, "legs straight")
			local sag = Sampler.sample(Clips.ProneBack, 0.8)
			expect.truthy(sag.rightArm.pitch < back.rightArm.pitch, "the arms sag")
			local getUp = Clips.GetUpBack
			local lying = Sampler.sample(getUp, 0)
			expect.eq(lying.root.pitch, -90, "starts lying on the back")
			expect.truthy(near(lying.root.pos.Y, -2.4, 1e-6), "at floor height")
			local sitting = Sampler.sample(getUp, 0.15)
			expect.eq(sitting.root.pitch, -15, "sits up")
			expect.eq(sitting.rightLeg.pitch, 100, "legs flat forward")
			local crouched = Sampler.sample(getUp, 0.3)
			expect.eq(crouched.root.pitch, 40, "a crouch by 0.3 s")
			local standing = Sampler.sample(getUp, 0.45)
			expect.eq(standing.root.pitch, 0, "standing by 0.45 s")
			expect.eq(standing.root.pos.Y, 0)
			local previous = -math.huge
			for i = 0, 45 do
				local y = Sampler.sample(getUp, i / 100).root.pos.Y
				expect.truthy(y >= previous - 1e-6, "rises without dipping back")
				previous = y
			end
		end,
		["ledge grab: hang, pull, over the top, crouch, stand in 0.7 s"] = function()
			local mantle = Clips.Mantle
			expect.eq(mantle.length, 0.7)
			expect.eq(mantle.loop, false)
			for _, t in { 0, 0.05, 0.1 } do
				local hang = Sampler.sample(mantle, t)
				expect.truthy(near(hang.rightArm.pitch, 175, 1e-9), `both arms straight up at {t}`)
				expect.truthy(near(hang.leftArm.pitch, 175, 1e-9), `both arms straight up at {t}`)
				expect.truthy(near(hang.rightArm.roll, 10, 1e-9), "a little out from the head")
				expect.truthy(near(hang.root.pitch, 0, 1e-9), "body straight against the wall")
			end
			local pull = Sampler.sample(mantle, 0.17)
			expect.eq(pull.root.pitch, 25)
			expect.eq(pull.rightArm.pitch, 110, "forearm on the top")
			expect.eq(pull.leftArm.roll, 55, "the left arm swings out")
			local over = Sampler.sample(mantle, 0.24)
			expect.eq(over.root.pitch, 65, "over the top")
			expect.eq(over.rightArm.pitch, 15, "the arms push down on the cap")
			expect.eq(over.rightLeg.pitch, 90, "the right knee up")
			expect.eq(over.leftLeg.pitch, -25, "the left leg trails")
			local crouch = Sampler.sample(mantle, 0.38)
			expect.eq(crouch.root.pitch, 35)
			expect.truthy(near(crouch.root.pos.Y, -1.0, 1e-6), "a low crouch on the top")
			expect.eq(crouch.rightArm.roll, 30, "arms 30 out")
			local stand = Sampler.sample(mantle, 0.7)
			expect.eq(stand.root.pitch, 0, "standing")
			expect.eq(stand.root.pos.Y, 0)
		end,
		["wall run and sidestep mirror by side"] = function()
			local right = Sampler.sample(Clips.WallRunRight, 0)
			local left = Sampler.sample(Clips.WallRunLeft, 0)
			expect.eq(right.root.roll, -35, "wall on the right: feet to the right, head away")
			expect.eq(left.root.roll, 35)
			expect.eq(right.root.pitch, 22, "leaning like the sprint")
			expect.eq(right.neck.pitch, 18, "the head counters the lean")
			expect.eq(right.leftArm.roll, 35, "the outside arm hangs world-vertical")
			expect.eq(right.leftArm.pitch, 30, "pitch 22 + 8 against the lean")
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
