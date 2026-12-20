--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Camera = loadShared("Config/Camera")
	local CameraFeel = loadShared("Logic/CameraFeel")

	return {
		["damp reaches the target"] = function()
			local v = 0
			for _ = 1, 120 do
				v = CameraFeel.damp(v, 10, 1 / 60, 0.1)
			end
			expect.truthy(math.abs(v - 10) < 1e-3, "converged")
			expect.truthy(CameraFeel.damp(0, 10, 1 / 60, 0.1) < 10, "not instant")
			expect.eq(CameraFeel.damp(3, 10, 1 / 60, 0), 10, "tau zero")
			expect.eq(CameraFeel.damp(3, 10, 1 / 60, -1), 10, "tau negative")
		end,
		["a left turn rolls negative and a right strafe rolls positive"] = function()
			expect.truthy(CameraFeel.rollTarget(100, 0, "Walk", 0) < 0, "left turn")
			expect.truthy(CameraFeel.rollTarget(-100, 0, "Walk", 0) > 0, "right turn")
			expect.truthy(CameraFeel.rollTarget(0, 1, "Walk", 0) > 0, "right strafe")
			expect.truthy(CameraFeel.rollTarget(0, -1, "Walk", 0) < 0, "left strafe")
			expect.eq(CameraFeel.rollTarget(0, 1, "Walk", 0), Camera.rollStrafe, "full strafe")
		end,
		["slide adds its roll and the roll is clamped"] = function()
			expect.eq(CameraFeel.rollTarget(0, 0, "Slide", 0), Camera.rollSlide, "slide")
			expect.eq(CameraFeel.rollTarget(-10000, 1.5, "Walk", 0), Camera.rollMax, "upper clamp")
			expect.eq(CameraFeel.rollTarget(10000, -1.5, "Walk", 0), -Camera.rollMax, "lower clamp")
			expect.eq(CameraFeel.rollTarget(0, 9, "Walk", 0), Camera.rollStrafe * Camera.strafeCap, "strafe cap")
		end,
		["a vault drops the view toward the strafe side"] = function()
			expect.eq(CameraFeel.rollTarget(0, 0, "Vault", 0), Camera.rollDrop, "no strafe leans right")
			expect.truthy(CameraFeel.rollTarget(0, 0, "Walk", -40) > 0, "fast fall")
		end,
		["a dive leans harder than a roll, and a dive that falls fast adds only the dive term"] = function()
			expect.eq(CameraFeel.rollTarget(0, 0, "Dive", 0), Camera.rollDive, "dive leans right")
			expect.eq(CameraFeel.rollTarget(0, -1, "Dive", 0), -Camera.rollStrafe - Camera.rollDive, "dive left")
			expect.eq(CameraFeel.rollTarget(0, 0, "Dive", -40), Camera.rollDive, "dive and fast fall")
			local rollFall = math.min(Camera.rollRoll + Camera.rollDrop, Camera.rollMax)
			expect.eq(CameraFeel.rollTarget(0, 0, "Roll", -40), rollFall, "roll and fast fall")
			expect.eq(CameraFeel.rollTarget(0, 0, "Roll", 0), Camera.rollRoll, "roll leans right")
			expect.eq(CameraFeel.rollTarget(0, -1, "Roll", 0), -Camera.rollStrafe - Camera.rollRoll, "roll left")
			expect.truthy(Camera.rollDive > Camera.rollRoll, "dive leans more")
		end,
		["field of view follows scope, aim and sprint speed"] = function()
			expect.eq(CameraFeel.fovTarget("Walk", 0, true, true, 18), 18, "scoped")
			local aimed = CameraFeel.fovTarget("Sprint", 25, true, false, 18)
			expect.truthy(math.abs(aimed - Camera.baseFov * Camera.aimFovScale) < 1e-9, "aiming wins over sprint")
			expect.eq(CameraFeel.fovTarget("Sprint", 16, false, false, 18), Camera.baseFov, "sprint at 16")
			local half = CameraFeel.fovTarget("Sprint", 20.5, false, false, 18)
			expect.truthy(math.abs(half - (Camera.baseFov + Camera.sprintFov) / 2) < 1e-9, "sprint at 20.5")
			expect.eq(CameraFeel.fovTarget("Sprint", 25, false, false, 18), Camera.sprintFov, "sprint at 25")
			expect.eq(CameraFeel.fovTarget("Walk", 25, false, false, 18), Camera.baseFov, "walk")
		end,
		["zoom priority is climb, firing, sprint, normal"] = function()
			expect.eq(CameraFeel.zoomTarget("Vault", 0, true, true), Camera.zoomClimb, "vault")
			expect.eq(CameraFeel.zoomTarget("Walk", -31, true, false), Camera.zoomClimb, "falling")
			expect.eq(CameraFeel.zoomTarget("Dive", -40, true, true), Camera.zoomDive, "dive")
			expect.eq(CameraFeel.zoomTarget("Roll", 0, false, false), Camera.zoomSprint, "roll")
			expect.eq(CameraFeel.zoomTarget("Roll", 0, true, false), Camera.zoomFiring, "firing in a roll")
			expect.eq(CameraFeel.zoomTarget("Roll", 0, false, true), Camera.zoomFiring, "aiming in a roll")
			expect.eq(CameraFeel.zoomTarget("Sprint", 0, true, false), Camera.zoomFiring, "firing over sprint")
			expect.eq(CameraFeel.zoomTarget("Walk", 0, false, true), Camera.zoomFiring, "aiming")
			expect.eq(CameraFeel.zoomTarget("Sprint", 0, false, false), Camera.zoomSprint, "sprint")
			expect.eq(CameraFeel.zoomTarget("Walk", 0, false, false), Camera.zoomNormal, "normal")
		end,
		["shot kick is capped"] = function()
			expect.truthy(math.abs(CameraFeel.kick(1) - Camera.kickPerRecoilDeg) < 1e-9, "scales")
			expect.eq(CameraFeel.kick(4), Camera.kickMax, "heavy recoil hits the cap")
			expect.eq(CameraFeel.kick(100), Camera.kickMax, "cap")
		end,
		["the lag offset is clamped in length"] = function()
			local x, y, z = CameraFeel.clampMagnitude(3, 4, 0, 10)
			expect.truthy(x == 3 and y == 4 and z == 0, "short vectors are kept")
			x, y, z = CameraFeel.clampMagnitude(3, 4, 0, 2.5)
			expect.truthy(math.abs(math.sqrt(x * x + y * y + z * z) - 2.5) < 1e-9, "long vectors are cut")
			expect.truthy(math.abs(x / y - 0.75) < 1e-9, "direction kept")
		end,
	}
end

return makeTests()
