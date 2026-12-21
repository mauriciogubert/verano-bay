--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local Rig6 = (require :: any)((Shared :: any).Anim.Rig6)
	local NpcClips = (require :: any)((Shared :: any).Anim.NpcClips)
	local Lean = (require :: any)((Shared :: any).Anim.Lean)
	local Sampler = (require :: any)((Shared :: any).Anim.Sampler)
	local Stance = (require :: any)((Shared :: any).Anim.Stance)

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
		["NpcClips runs: Jog and Flee pump both arms, Chase holds the pistol forward"] = function()
			local function range(name: string, joint: string, field: string): (number, number)
				local low, high = math.huge, -math.huge
				for _, k in clips[name].keys do
					local value = k.pose[joint][field]
					low = math.min(low, value)
					high = math.max(high, value)
				end
				return low, high
			end
			-- The player's sprint arms: +130 / -50 on the keys, spread 15 forward and 30 at the back peak.
			for _, name in { "Jog", "Chase", "Flee" } do
				expect.truthy(NpcClips.RUN_CLIPS[name] == true, name .. " is a run clip")
				local low, high = range(name, "leftArm", "pitch")
				expect.truthy(near(low, -50) and near(high, 130), `{name} left arm swings from {low} to {high}`)
				expect.truthy(near(clips[name].keys[1].pose.leftArm.roll, 15), name .. " the forward arm spreads 15")
				expect.truthy(near(clips[name].keys[5].pose.leftArm.roll, 30), name .. " the back arm spreads 30")
				expect.truthy(clips[name].keys[1].pose.root.yaw < 0, name .. " the torso twists with the arms")
			end
			for _, name in { "Jog", "Flee" } do
				local low, high = range(name, "rightArm", "pitch")
				expect.truthy(near(low, -50) and near(high, 130), `{name} right arm swings from {low} to {high}`)
				expect.truthy(near(clips[name].keys[1].pose.rightArm.roll, 30), name .. " the back arm spreads 30")
			end
			local held = Stance.PISTOL_SPRINT
			local low, high = range("Chase", "rightArm", "pitch")
			expect.truthy(
				near(low, held.pitch - held.pump) and near(high, held.pitch + held.pump),
				`Chase pistol pumps from {low} to {high}`
			)
			expect.eq(clips.Chase.keys[1].pose.rightArm.roll, held.roll, "Chase pistol adducted inward")
		end,
		["NpcClips keys use the cubic ease"] = function()
			for name, clip in clips do
				for i, k in clip.keys do
					expect.eq(k.ease, "cubic", `{name} key {i}`)
				end
			end
		end,
		["NpcClips walks: upright, arms +-30 with no spread"] = function()
			for _, name in { "Stroll", "Brisk", "Slouch" } do
				local keys = clips[name].keys
				local right, left = keys[1].pose.rightArm.pitch, keys[5].pose.leftArm.pitch
				expect.truthy(near(right, left, 1e-9), name .. " mirrored arms")
				for i, k in keys do
					expect.eq(k.pose.root.pitch, 0, `{name} key {i} no lean`)
					expect.eq(k.pose.neck.pitch, 0, `{name} key {i} head level`)
					expect.eq(k.pose.rightArm.roll, 0, `{name} key {i} no spread`)
					expect.truthy(math.abs(k.pose.rightArm.pitch) <= 30, `{name} key {i} arm within 30`)
					expect.truthy(math.abs(k.pose.leftArm.pitch) <= 30, `{name} key {i} arm within 30`)
				end
				local swing = keys[5].pose.rightArm.pitch - keys[1].pose.rightArm.pitch
				expect.truthy(swing > 50, `{name} arms swing {swing}`)
			end
		end,
		["NpcClips runs lean about 18 degrees with the travel lean"] = function()
			for _, pair in { { "Jog", NpcClips.RUN_SPEED }, { "Chase", NpcClips.OFFICER_RUN_SPEED } } do
				local name, speed = pair[1], pair[2]
				local travel = Lean.target(speed, 0, 1)
				for i, k in clips[name].keys do
					local lean = k.pose.root.pitch + travel
					expect.truthy(near(lean, 18, 1.5), `{name} key {i} lean {lean}`)
					expect.eq(k.pose.neck.pitch, k.pose.root.pitch, `{name} key {i} the head looks ahead`)
				end
			end
			for i, k in clips.Flee.keys do
				expect.truthy(k.pose.root.pitch >= 13, `Flee key {i} leans at least as far as the jog`)
			end
		end,
		["NpcClips cycles take about 1.05 s walking and 0.55 s running"] = function()
			-- Seconds per cycle (two steps) = stride / speed.
			local function cycle(name: string, speed: number): number
				return clips[name].stride / speed
			end
			expect.eq(NpcClips.WALK_CYCLE, 1.05)
			expect.eq(NpcClips.RUN_CYCLE, 0.55)
			expect.truthy(near(cycle("Stroll", NpcClips.WALK_SPEED), 1.05, 0.01), "Stroll")
			expect.truthy(near(cycle("Brisk", NpcClips.WALK_SPEED), 1.05, 0.07), "Brisk")
			expect.truthy(near(cycle("Slouch", NpcClips.WALK_SPEED), 1.05, 0.07), "Slouch")
			expect.truthy(near(cycle("Jog", NpcClips.RUN_SPEED), 0.55, 0.01), "Jog")
			expect.truthy(near(cycle("Flee", NpcClips.RUN_SPEED), 0.55, 0.01), "Flee")
			expect.truthy(near(cycle("Chase", NpcClips.OFFICER_RUN_SPEED), 0.55, 0.01), "Chase")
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
