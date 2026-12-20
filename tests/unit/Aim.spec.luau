--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Config = loadShared("Config/Weapons")
	local Aim = loadShared("Logic/Aim")

	return {
		["spring converges on its target"] = function()
			local spring = Aim.newSpring(0, 0)
			for _ = 1, 120 do
				Aim.step(spring, 1.0, -0.5, 1 / 60)
			end
			expect.truthy(math.abs(spring.yaw - 1.0) < 1e-3, "yaw")
			expect.truthy(math.abs(spring.pitch + 0.5) < 1e-3, "pitch")
			expect.truthy(math.abs(spring.vYaw) < 1e-2, "settled")
		end,
		["spring barely overshoots"] = function()
			local spring = Aim.newSpring(0, 0)
			local highest = 0
			for _ = 1, 120 do
				Aim.step(spring, 1.0, 0, 1 / 60)
				highest = math.max(highest, spring.yaw)
			end
			expect.truthy(highest <= 1.05, "overshoot")
		end,
		["spring turns the short way round"] = function()
			local spring = Aim.newSpring(3.0, 0)
			Aim.step(spring, -3.0, 0, 1 / 60)
			expect.truthy(spring.vYaw > 0, "heads through pi, not back through zero")
			expect.truthy(math.abs(Aim.angleDiff(3.0, -3.0) - (2 * math.pi - 6.0)) < 1e-9, "angle difference")
		end,
		["spring ignores a stalled frame"] = function()
			local a = Aim.newSpring(0, 0)
			local b = Aim.newSpring(0, 0)
			Aim.step(a, 1, 0, 5)
			Aim.step(b, 1, 0, 0.1)
			expect.truthy(math.abs(a.yaw - b.yaw) < 1e-9, "dt is capped")
		end,
		["angles and directions round-trip"] = function()
			local yaw, pitch = Aim.dirToAngles(0, 0, -1)
			expect.truthy(math.abs(yaw) < 1e-9 and math.abs(pitch) < 1e-9, "forward is zero")
			yaw = Aim.dirToAngles(-1, 0, 0)
			expect.truthy(math.abs(yaw - math.pi / 2) < 1e-9, "left of forward is +90 degrees")
			local len = math.sqrt(1 + 0.25 + 4)
			local x, y, z = 1 / len, 0.5 / len, -2 / len
			local yaw2, pitch2 = Aim.dirToAngles(x, y, z)
			local bx, by, bz = Aim.anglesToDir(yaw2, pitch2)
			expect.truthy(math.abs(bx - x) < 1e-9 and math.abs(by - y) < 1e-9 and math.abs(bz - z) < 1e-9, "back again")
		end,
		["sway amplitude follows the movement state"] = function()
			expect.eq(Aim.swayAmplitude("Walk", 0), 0, "still")
			expect.eq(Aim.swayAmplitude("Sprint", 0.1), 0, "still while sprint is held")
			expect.eq(Aim.swayAmplitude("Walk", 10), 0.6, "walking")
			expect.eq(Aim.swayAmplitude("Sprint", 25), 1.6, "sprinting")
			expect.eq(Aim.swayAmplitude("Prone", 4), 0.2, "prone")
		end,
		["sway stays inside its amplitude"] = function()
			for _, amp in { 0, 0.2, 0.6, 1.6 } do
				for i = 0, 600 do
					local yaw, pitch = Aim.sway(i * 0.05, amp)
					expect.truthy(math.abs(yaw) <= amp + 1e-9, "yaw")
					expect.truthy(math.abs(pitch) <= amp + 1e-9, "pitch")
				end
			end
		end,
		["recoil kicks up and decays to zero"] = function()
			local recoil = Aim.newRecoil()
			Aim.kick(recoil, 3.5, function()
				return 0.5
			end)
			expect.eq(recoil.pitch, 3.5, "pitch kick")
			expect.truthy(math.abs(recoil.yaw) < 1e-9, "centred yaw")
			local last = recoil.pitch
			for _ = 1, 120 do
				Aim.decay(recoil, 1 / 60)
				expect.truthy(recoil.pitch < last, "falls every frame")
				last = recoil.pitch
			end
			expect.truthy(math.abs(recoil.pitch) < 1e-3, "gone after two seconds")
		end,
		["recoil yaw stays within 30 percent"] = function()
			local low = Aim.kick(Aim.newRecoil(), 2, function()
				return 0
			end)
			expect.truthy(math.abs(low.yaw + 0.6) < 1e-9, "lowest")
			local high = Aim.kick(Aim.newRecoil(), 2, function()
				return 0.999999
			end)
			expect.truthy(high.yaw > 0.59 and high.yaw <= 0.6, "highest")
		end,
		["compose adds sway and recoil and keeps the pitch sane"] = function()
			local spring = Aim.newSpring(0.5, 0.1)
			local recoil = Aim.newRecoil()
			local yaw, pitch = Aim.compose(spring, 1, 1, recoil)
			expect.truthy(math.abs(yaw - (0.5 + math.rad(1))) < 1e-9, "yaw")
			expect.truthy(math.abs(pitch - (0.1 + math.rad(1))) < 1e-9, "pitch")
			spring.pitch = 1.49
			recoil.pitch = 30
			expect.eq(select(2, Aim.compose(spring, 0, 0, recoil)), 1.5, "clamped")
		end,
		["crosshair grows with sway and recoil"] = function()
			expect.eq(Aim.crosshairSize(14, 10, 0, 0), 14, "still")
			expect.truthy(Aim.crosshairSize(14, 10, 1.6, 0) > Aim.crosshairSize(14, 10, 0.6, 0), "sprint wider")
			expect.truthy(Aim.crosshairSize(14, 10, 0, 3) > 14, "recoil")
		end,
		["every weapon has a recoil"] = function()
			for _, def in Config.list do
				expect.truthy(type(def.recoilDeg) == "number" and def.recoilDeg > 0, def.id)
			end
			expect.eq(Config.list.R12.recoilDeg, 3.5)
			expect.eq(Config.list.MX.recoilDeg, 0.7)
		end,
	}
end

return makeTests()
