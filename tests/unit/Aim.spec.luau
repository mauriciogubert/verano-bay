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
		["crosshair base runs from rest to move and eases to aim"] = function()
			local cross = { rest = 10, move = 20, aim = 6, perShot = 5, max = 30, recover = 0.5 }
			expect.eq(Aim.crosshairBase(cross, 0, 0), 10, "rest")
			expect.eq(Aim.crosshairBase(cross, 8, 0), 15, "half walk speed")
			expect.eq(Aim.crosshairBase(cross, 16, 0), 20, "walk speed")
			expect.eq(Aim.crosshairBase(cross, 25, 0), 20, "sprint is no wider")
			expect.eq(Aim.crosshairBase(cross, 0, 1), 6, "aimed")
			expect.eq(Aim.crosshairBase(cross, 25, 1), 6, "aimed while moving")
			local half = Aim.crosshairBase(cross, 0, 0.5)
			expect.truthy(half < 10 and half > 6, "half way in")
		end,
		["aim-in takes 0.3 seconds each way"] = function()
			local t = 0
			for _ = 1, 9 do
				t = Aim.aimEase(t, true, 0.03, 0.3)
			end
			expect.truthy(t > 0.85 and t < 1, "not there before 0.3 s")
			t = Aim.aimEase(t, true, 0.03, 0.3)
			expect.truthy(math.abs(t - 1) < 1e-9, "in at 0.3 s")
			expect.eq(Aim.aimEase(t, true, 1, 0.3), 1, "stays in")
			expect.eq(Aim.aimEase(1, false, 0.3, 0.3), 0, "out in 0.3 s")
		end,
		["bloom adds per shot, caps at max and falls linearly"] = function()
			local cross = { rest = 10, move = 20, aim = 6, perShot = 5, max = 22, recover = 0.4 }
			local peak = Aim.bloomKick(cross, 0, 10)
			expect.eq(peak, 5, "one shot")
			peak = Aim.bloomKick(cross, peak, 10)
			expect.eq(peak, 10, "two shots")
			peak = Aim.bloomKick(cross, peak, 10)
			expect.eq(peak, 12, "capped at max minus base")
			expect.eq(Aim.bloomAt(12, 0, 0.4), 12, "at the shot")
			expect.truthy(math.abs(Aim.bloomAt(12, 0.2, 0.4) - 6) < 1e-9, "half way")
			expect.eq(Aim.bloomAt(12, 0.4, 0.4), 0, "recovered")
			expect.eq(Aim.bloomAt(12, math.huge, 0.4), 0, "long ago")
			expect.eq(Aim.bloomKick(cross, 0, 25), 0, "no bloom when the base is past max")
		end,
		["crosshair size adds bloom and the sidestep"] = function()
			local cross = { rest = 10, move = 20, aim = 6, perShot = 5, max = 22, recover = 0.4 }
			expect.eq(Aim.crosshairSize(cross, 0, 0, 0, false), 10, "still")
			expect.eq(Aim.crosshairSize(cross, 0, 0, 4, false), 14, "bloomed")
			expect.eq(Aim.crosshairSize(cross, 16, 0, 10, false), 22, "bloom capped at max")
			expect.eq(Aim.crosshairSize(cross, 0, 0, 0, true), 30, "sidestep adds 20")
		end,
		["sniper ring hides standing still unless bloomed"] = function()
			local sniper = Config.list.SR1.cross
			expect.truthy(Aim.crosshairShown(sniper, 0, 0) == false, "still")
			expect.truthy(Aim.crosshairShown(sniper, 2, 0), "moving")
			expect.truthy(Aim.crosshairShown(sniper, 0, 3), "bloomed")
			expect.truthy(Aim.crosshairShown(Config.list.P9.cross, 0, 0), "a pistol always shows")
		end,
		["cone follows the ring on screen"] = function()
			expect.eq(Aim.refScale(Config.aim.crosshairRefWidth), 1, "reference width")
			expect.eq(Aim.refScale(Config.aim.crosshairRefWidth * 4), 4, "four times wider")
			-- 32 px ring = 16 px radius; 480 px tall at 60 degrees = 8 px a degree.
			expect.eq(Aim.coneDegrees(32, 480, 60), 2, "degrees")
			expect.eq(Aim.coneDegrees(32, 0, 60), 0, "no viewport")
		end,
		["random shot offsets stay inside the ring"] = function()
			local seed = 1
			local function rand(): number
				seed = (seed * 16807) % 2147483647
				return seed / 2147483647
			end
			for _ = 1, 500 do
				local x, y = Aim.randomInDisc(2, rand)
				expect.truthy(x * x + y * y <= 4 + 1e-9, "inside")
			end
			local x, y = Aim.randomInDisc(0, rand)
			expect.truthy(x == 0 and y == 0, "zero radius")
		end,
		["offset directions turn by the asked angle"] = function()
			local x, y, z = Aim.offsetDir(0, 0, -1, 0, 0)
			expect.truthy(math.abs(x) < 1e-9 and math.abs(y) < 1e-9 and math.abs(z + 1) < 1e-9, "no offset")
			x, y, z = Aim.offsetDir(0, 0, -1, 2, 0)
			expect.truthy(x < 0, "positive yaw turns left")
			expect.truthy(math.abs(math.deg(math.acos(-z)) - 2) < 1e-6, "two degrees")
			-- Looking 40 degrees up, a 1 degree yaw offset is still 1 degree off the line.
			local bx, by, bz = Aim.anglesToDir(0, math.rad(40))
			x, y, z = Aim.offsetDir(bx, by, bz, 1, 0)
			local dot = math.clamp(x * bx + y * by + z * bz, -1, 1)
			expect.truthy(math.abs(math.deg(math.acos(dot)) - 1) < 0.01, "true angle up high")
			expect.truthy(math.abs(x * x + y * y + z * z - 1) < 1e-9, "unit")
		end,
		["body faces travel, or the camera when aiming, still or back-pedalling"] = function()
			local cam = 0.3
			expect.eq(Aim.facingYaw(cam, nil, false), cam, "still")
			expect.eq(Aim.facingYaw(cam, cam + math.rad(90), false), cam + math.rad(90), "strafing")
			expect.eq(Aim.facingYaw(cam, cam + math.rad(90), true), cam, "aiming")
			expect.eq(Aim.facingYaw(cam, cam - math.rad(109), false), cam - math.rad(109), "just inside")
			expect.eq(Aim.facingYaw(cam, cam + math.rad(150), false), cam, "back-pedal")
			expect.eq(Aim.facingYaw(cam, cam + math.pi, false), cam, "straight back")
		end,
		["every weapon has a recoil"] = function()
			for _, def in Config.list do
				expect.truthy(type(def.recoilDeg) == "number" and def.recoilDeg > 0, def.id)
			end
			expect.eq(Config.list.R12.recoilDeg, 3.5)
			expect.eq(Config.list.MX.recoilDeg, 1.2)
			expect.eq(Config.list.K7.recoilDeg, 1.3)
		end,
	}
end

return makeTests()
