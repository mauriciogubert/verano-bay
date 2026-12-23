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
				Aim.step(spring, 1.0, -0.5, 1 / 60, 15)
			end
			expect.truthy(math.abs(spring.yaw - 1.0) < 1e-3, "yaw")
			expect.truthy(math.abs(spring.pitch + 0.5) < 1e-3, "pitch")
			expect.truthy(math.abs(spring.vYaw) < 1e-2, "settled")
		end,
		["spring barely overshoots"] = function()
			local spring = Aim.newSpring(0, 0)
			local highest = 0
			for _ = 1, 120 do
				Aim.step(spring, 1.0, 0, 1 / 60, 15)
				highest = math.max(highest, spring.yaw)
			end
			expect.truthy(highest <= 1.05, "overshoot")
		end,
		["spring turns the short way round"] = function()
			local spring = Aim.newSpring(3.0, 0)
			Aim.step(spring, -3.0, 0, 1 / 60, 15)
			expect.truthy(spring.vYaw > 0, "heads through pi, not back through zero")
			expect.truthy(math.abs(Aim.angleDiff(3.0, -3.0) - (2 * math.pi - 6.0)) < 1e-9, "angle difference")
		end,
		["spring ignores a stalled frame"] = function()
			local a = Aim.newSpring(0, 0)
			local b = Aim.newSpring(0, 0)
			Aim.step(a, 1, 0, 5, 15)
			Aim.step(b, 1, 0, 0.1, 15)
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
			expect.eq(Aim.swayAmplitude("Walk", 0), Config.aim.swayIdle, "still")
			expect.eq(Aim.swayAmplitude("Sprint", 0.1), Config.aim.swayIdle, "still while sprint is held")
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
		["body faces travel, or the camera when aiming, still or back-pedalling"] = function()
			local cam = 0.3
			expect.eq(Aim.facingYaw(cam, nil, false), cam, "still")
			expect.eq(Aim.facingYaw(cam, cam + math.rad(90), false), cam + math.rad(90), "strafing")
			expect.eq(Aim.facingYaw(cam, cam + math.rad(90), true), cam, "aiming")
			expect.eq(Aim.facingYaw(cam, cam - math.rad(109), false), cam - math.rad(109), "just inside")
			expect.eq(Aim.facingYaw(cam, cam + math.rad(150), false), cam, "back-pedal")
			expect.eq(Aim.facingYaw(cam, cam + math.pi, false), cam, "straight back")
		end,
		["a heavier gun comes round later"] = function()
			local light, heavy = Aim.newSpring(0, 0), Aim.newSpring(0, 0)
			for _ = 1, 6 do
				Aim.step(light, 1, 0, 1 / 60, Config.heft.pistol)
				Aim.step(heavy, 1, 0, 1 / 60, Config.heft.sniper)
			end
			expect.truthy(light.yaw > heavy.yaw * 1.5, "pistol first")
			for _, def in Config.list do
				expect.truthy(def.class == "grenade" or Config.heft[def.class] ~= nil, def.id)
			end
		end,
		["steps throw the barrel about, more the faster"] = function()
			local still, turn = Aim.stride("Walk", 0, 0.1)
			expect.eq(still, 0)
			expect.eq(turn, 0)
			local walk = Aim.stride("Walk", 16, 0.1)
			local sprint = Aim.stride("Sprint", 26, 0.1)
			expect.truthy(sprint > walk and walk > 0, "sprinting is worse")
			for i = 0, 20 do
				local yaw, pitch = Aim.bob(i / 3, walk)
				expect.truthy(math.abs(yaw) <= walk and math.abs(pitch) <= walk, "within the throw")
			end
		end,
		["bloom opens with every shot, stops at its limit and closes again"] = function()
			local b, last = 0, -1
			for _ = 1, 40 do
				b = Aim.bloomKick(b, 1.2, false)
				expect.truthy(b >= last and b <= Config.aim.bloomMax, "grows up to the limit")
				last = b
			end
			expect.eq(b, Config.aim.bloomMax, "full after a long burst")
			expect.truthy(Aim.bloomKick(0, 1.2, true) < Aim.bloomKick(0, 1.2, false), "aiming keeps it tighter")
			expect.eq(Aim.bloomClose(b, 0.05, 0), b, "held right after a shot")
			for _ = 1, 120 do
				b = Aim.bloomClose(b, 1 / 60, 1)
			end
			expect.truthy(b < 0.01, "closed after two seconds")
		end,
		["every weapon has a recoil"] = function()
			for _, def in Config.list do
				expect.truthy(type(def.recoilDeg) == "number" and def.recoilDeg > 0, def.id)
			end
			expect.eq(Aim.refScale(Config.aim.crosshairRefWidth * 4), 4, "four times wider")
			expect.eq(Config.list.R12.recoilDeg, 3.5)
			expect.eq(Config.list.MX.recoilDeg, 1.2)
		end,
	}
end

return makeTests()
