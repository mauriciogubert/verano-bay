--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local Rig6 = loadShared("Anim/Rig6")
	local Clips = loadShared("Anim/Clips")
	local Sampler = loadShared("Anim/Sampler")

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
			expect.eq(Clips.Walk.stride, 9)
			expect.eq(Clips.Run.stride, 14)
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
			}
			for name, spec in expected do
				local clip = Clips[name]
				expect.truthy(clip ~= nil, name)
				expect.eq(clip.length, spec[1], name .. " length")
				expect.eq(clip.loop, spec[2], name .. " loop")
			end
		end,
		["cycles have keys at quarter turns and close the loop"] = function()
			for _, name in { "Walk", "Run" } do
				local keys = Clips[name].keys
				expect.eq(#keys, 5, name)
				for i, t in { 0, 0.25, 0.5, 0.75, 1 } do
					expect.eq(keys[i].t, t, name .. " key time")
					expect.eq(keys[i].ease, "sine", name .. " easing")
				end
				expect.eq(keys[5].pose.rightLeg.pitch, keys[1].pose.rightLeg.pitch, name .. " loop closes")
			end
			local run = Clips.Run.keys
			expect.eq(run[1].pose.rightLeg.pitch, 55)
			expect.eq(run[1].pose.leftLeg.pitch, -45)
			expect.eq(run[3].pose.rightLeg.pitch, -45)
			expect.eq(run[1].pose.root.pitch, 12)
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
	}
end

return makeTests()
