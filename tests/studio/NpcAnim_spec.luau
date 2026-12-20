--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local Rig6 = (require :: any)((Shared :: any).Anim.Rig6)
	local NpcClips = (require :: any)((Shared :: any).Anim.NpcClips)
	local Sampler = (require :: any)((Shared :: any).Anim.Sampler)

	local function near(a: number, b: number, eps: number?): boolean
		return math.abs(a - b) <= (eps or 1e-4)
	end

	local clips = NpcClips.clips

	-- Every number field of a joint's angles (pos as a Vector3 length), by name.
	local function fields(angles: any): { [string]: number }
		local out: { [string]: number } = {}
		for field, value in angles do
			out[field] = if field == "pos" then value.Magnitude else value
		end
		return out
	end

	local function cycleNames(): { string }
		return { "Stroll", "Brisk", "Slouch", "Jog", "Chase", "Flee" }
	end

	return {
		["NpcClips every clip samples and every joint transform stays near the body"] = function()
			for name, clip in clips do
				for _, t in { 0, clip.length * 0.37, clip.length } do
					local pose = Sampler.sample(clip, t)
					for key, angles in pose do
						local transform = Rig6.toTransform(key, angles, angles.pos)
						expect.truthy(transform.Position.Magnitude < 5, name .. " " .. key)
					end
				end
			end
		end,
		["NpcClips looping clips end where they start"] = function()
			for name, clip in clips do
				if not clip.loop then
					continue
				end
				local first, last = clip.keys[1].pose, clip.keys[#clip.keys].pose
				for key, angles in first do
					local a, b = fields(angles), fields(last[key] or {})
					for field, value in a do
						expect.truthy(b[field] ~= nil and near(value, b[field]), `{name} {key}.{field}`)
					end
				end
				for key in last do
					expect.truthy(first[key] ~= nil, `{name} {key} only in the last key`)
				end
			end
		end,
		["NpcClips fidgets finish on neutral zeros"] = function()
			for _, name in NpcClips.FIDGETS do
				local clip = clips[name]
				expect.truthy(clip ~= nil and not clip.loop, name .. " is a one-shot clip")
				local last = clip.keys[#clip.keys].pose
				for key, angles in last do
					for field, value in fields(angles) do
						expect.truthy(near(value, 0), `{name} {key}.{field} is zero`)
					end
				end
			end
		end,
		["NpcClips style helpers pick by seed"] = function()
			expect.eq(NpcClips.walkStyle(0), "Stroll")
			expect.eq(NpcClips.walkStyle(1), "Brisk")
			expect.eq(NpcClips.walkStyle(2), "Slouch")
			expect.eq(NpcClips.idleStyle(0), "IdleA")
			expect.eq(NpcClips.idleStyle(3), "IdleB")
			expect.eq(NpcClips.idleStyle(6), "IdleC")
			for _, name in NpcClips.FIDGETS do
				expect.truthy(clips[name] ~= nil, name .. " exists")
			end
		end,
		["NpcClips gaits have a stride and 9 keys"] = function()
			for _, name in cycleNames() do
				local clip = clips[name]
				expect.truthy(clip.stride ~= nil and clip.stride > 0, name .. " stride")
				expect.eq(#clip.keys, 9, name .. " key count")
			end
		end,
		["NpcClips run gaits carry the right hand up and swing the left arm"] = function()
			for _, name in { "Jog", "Chase", "Flee" } do
				expect.truthy(NpcClips.RUN_CLIPS[name] == true, name .. " is a run clip")
				local low, high = math.huge, -math.huge
				for i, k in clips[name].keys do
					local held = k.pose.rightArm.pitch
					expect.truthy(held >= 74 and held <= 86, `{name} key {i} right arm pitch {held}`)
					low = math.min(low, k.pose.leftArm.pitch)
					high = math.max(high, k.pose.leftArm.pitch)
				end
				expect.truthy(low < -20 and high > 30, `{name} left arm swings from {low} to {high}`)
			end
			-- The walks swing both arms.
			for _, name in { "Stroll", "Brisk", "Slouch" } do
				local keys = clips[name].keys
				local right, left = keys[1].pose.rightArm.pitch, keys[5].pose.leftArm.pitch
				expect.truthy(near(right, left, 1e-9), name .. " mirrored arms")
			end
		end,
		["NpcClips walk gaits lean between 8 and 16 degrees"] = function()
			for _, name in { "Stroll", "Brisk", "Slouch" } do
				for i, k in clips[name].keys do
					local lean = k.pose.root.pitch
					expect.truthy(lean >= 8 and lean <= 16, `{name} key {i} lean {lean}`)
				end
			end
		end,
		["NpcClips run gaits lean 20 to 25 degrees"] = function()
			for _, name in { "Jog", "Chase", "Flee" } do
				for i, k in clips[name].keys do
					local lean = k.pose.root.pitch
					expect.truthy(lean >= 20 and lean <= 25, `{name} key {i} lean {lean}`)
				end
			end
		end,
		["NpcClips strides give about 2 steps a second walking and 3.5 running"] = function()
			-- A cycle is two steps; steps a second = 2 * speed / stride.
			local function stepsPerSecond(name: string, speed: number): number
				return 2 * speed / clips[name].stride
			end
			expect.truthy(near(stepsPerSecond("Stroll", NpcClips.WALK_SPEED), 2, 0.01), "Stroll")
			expect.truthy(near(stepsPerSecond("Brisk", NpcClips.WALK_SPEED), 2 / 1.06, 0.01), "Brisk")
			expect.truthy(near(stepsPerSecond("Slouch", NpcClips.WALK_SPEED), 2 / 0.94, 0.01), "Slouch")
			expect.truthy(near(stepsPerSecond("Jog", NpcClips.RUN_SPEED), 3.5, 0.01), "Jog")
			expect.truthy(near(stepsPerSecond("Flee", NpcClips.RUN_SPEED), 3.5, 0.01), "Flee")
			expect.truthy(near(stepsPerSecond("Chase", NpcClips.OFFICER_RUN_SPEED), 3.5, 0.01), "Chase")
		end,
		["NpcClips idles share the hunch"] = function()
			for _, name in { "IdleA", "IdleB", "IdleC" } do
				for i, k in clips[name].keys do
					expect.truthy(k.pose.root.pitch >= 6, `{name} key {i} root pitch`)
				end
			end
		end,
	}
end
