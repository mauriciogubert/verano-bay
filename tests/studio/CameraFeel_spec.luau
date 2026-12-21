--!strict
local expect = require("./expect")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return function(Shared: Instance): { [string]: () -> () }
	local Camera = (require :: any)((Shared :: any).Config.Camera)
	local CameraFeel = (require :: any)((Shared :: any).Logic.CameraFeel)
	local Weapons = (require :: any)((Shared :: any).Config.Weapons)

	-- Roll numbers for exercising the roll code path; the shipped ones are all 0.
	local T = {
		rollPerYawRate = 0.05,
		rollStrafe = 7,
		strafeCap = 1.5,
		rollSlide = 8,
		rollDrop = 10,
		rollDive = 18,
		rollRoll = 10,
		rollMax = 28,
		climbFallSpeed = 30,
	}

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
		["the shipped camera never rolls the horizon and has no blur"] = function()
			for _, name in { "rollPerYawRate", "rollStrafe", "rollSlide", "rollDrop", "rollDive", "rollRoll" } do
				expect.eq(Camera[name], 0, name)
			end
			expect.eq(Camera.blurSprint, 0, "blurSprint")
			expect.eq(Camera.blurPerYawRate, 0, "blurPerYawRate")
			for _, state in { "Walk", "Sprint", "Slide", "Dive", "Roll", "Vault", "WallRun", "Sidestep" } do
				expect.eq(CameraFeel.rollTarget(-500, 1.5, state, -40, 1), 0, state)
				expect.eq(CameraFeel.rollTarget(500, -1.5, state, -40, -1), 0, state .. " left shoulder")
			end
		end,
		["a left turn rolls negative and a right strafe rolls positive"] = function()
			expect.truthy(CameraFeel.rollTarget(100, 0, "Walk", 0, 1, T) < 0, "left turn")
			expect.truthy(CameraFeel.rollTarget(-100, 0, "Walk", 0, 1, T) > 0, "right turn")
			expect.truthy(CameraFeel.rollTarget(0, 1, "Walk", 0, 1, T) > 0, "right strafe")
			expect.truthy(CameraFeel.rollTarget(0, -1, "Walk", 0, 1, T) < 0, "left strafe")
			expect.eq(CameraFeel.rollTarget(0, 1, "Walk", 0, 1, T), T.rollStrafe, "full strafe")
		end,
		["slide adds its roll toward the shoulder and the roll is clamped"] = function()
			expect.eq(CameraFeel.rollTarget(0, 0, "Slide", 0, 1, T), T.rollSlide, "slide")
			expect.eq(CameraFeel.rollTarget(0, 0, "Slide", 0, -1, T), -T.rollSlide, "slide, left shoulder")
			expect.eq(CameraFeel.rollTarget(-10000, 1.5, "Walk", 0, 1, T), T.rollMax, "upper clamp")
			expect.eq(CameraFeel.rollTarget(10000, -1.5, "Walk", 0, 1, T), -T.rollMax, "lower clamp")
			expect.eq(CameraFeel.rollTarget(0, 9, "Walk", 0, 1, T), T.rollStrafe * T.strafeCap, "strafe cap")
		end,
		["a vault drops the view toward the strafe side, else the shoulder side"] = function()
			expect.eq(CameraFeel.rollTarget(0, 0, "Vault", 0, 1, T), T.rollDrop, "no strafe, right shoulder")
			expect.eq(CameraFeel.rollTarget(0, 0, "Vault", 0, -1, T), -T.rollDrop, "no strafe, left shoulder")
			expect.truthy(CameraFeel.rollTarget(0, 0, "Walk", -40, 1, T) > 0, "fast fall")
			expect.truthy(CameraFeel.rollTarget(0, 1, "Vault", 0, -1, T) > 0, "strafe beats the shoulder")
		end,
		["a dive leans harder than a roll, and a dive that falls fast adds only the dive term"] = function()
			expect.eq(CameraFeel.rollTarget(0, 0, "Dive", 0, 1, T), T.rollDive, "dive leans right")
			expect.eq(CameraFeel.rollTarget(0, -1, "Dive", 0, 1, T), -T.rollStrafe - T.rollDive, "dive left")
			expect.eq(CameraFeel.rollTarget(0, 0, "Dive", -40, 1, T), T.rollDive, "dive and fast fall")
			local rollFall = math.min(T.rollRoll + T.rollDrop, T.rollMax)
			expect.eq(CameraFeel.rollTarget(0, 0, "Roll", -40, 1, T), rollFall, "roll and fast fall")
			expect.eq(CameraFeel.rollTarget(0, 0, "Roll", 0, 1, T), T.rollRoll, "roll leans right")
			expect.eq(CameraFeel.rollTarget(0, -1, "Roll", 0, 1, T), -T.rollStrafe - T.rollRoll, "roll left")
			expect.truthy(T.rollDive > T.rollRoll, "dive leans more")
		end,
		["field of view: base 70, aim narrows 12%, sprint does not widen"] = function()
			expect.eq(Camera.baseFov, 70, "base")
			expect.truthy(near(CameraFeel.fovTarget("Walk", 0, true, nil), 70 * 0.88), "aim")
			local aimed = CameraFeel.fovTarget("Sprint", 25, true, nil)
			expect.truthy(near(aimed, Camera.baseFov * Camera.aimFovScale), "aiming wins over sprint")
			expect.eq(CameraFeel.fovTarget("Sprint", 25, false, nil), 70, "sprint at full speed")
			expect.eq(CameraFeel.fovTarget("Walk", 25, false, nil), Camera.baseFov, "walk")
			expect.eq(CameraFeel.fovTarget("WallRun", 25, false, nil), Camera.baseFov, "wall run")
			expect.eq(CameraFeel.fovTarget("Sidestep", 17, false, nil), Camera.baseFov, "sidestep")
		end,
		["the sprint ramp still runs from sprintFovFrom to sprintFovTo"] = function()
			local from, to = Camera.sprintFovFrom, Camera.sprintFovTo
			expect.eq(CameraFeel.fovTarget("Sprint", from, false, nil), Camera.baseFov, "ramp start")
			local half = CameraFeel.fovTarget("Sprint", (from + to) / 2, false, nil)
			expect.truthy(near(half, (Camera.baseFov + Camera.sprintFov) / 2), "ramp middle")
			expect.eq(CameraFeel.fovTarget("Sprint", to, false, nil), Camera.sprintFov, "ramp end")
		end,
		["a scope uses the weapon's scope steps"] = function()
			expect.eq(CameraFeel.fovTarget("Walk", 0, true, 25), 25, "scoped beats aiming")
			expect.eq(CameraFeel.fovTarget("Sprint", 25, false, 9), 9, "scoped beats sprint")
			local steps = Weapons.list.SR1.scope
			expect.eq(CameraFeel.scopeFov(steps, 1), 25, "step 1")
			expect.eq(CameraFeel.scopeFov(steps, 2), 9, "step 2")
			expect.eq(CameraFeel.scopeFov(steps, 3), 9, "past the last step")
			expect.eq(CameraFeel.scopeFov(steps, 0), 25, "before the first step")
			expect.eq(CameraFeel.scopeFov(nil, 1), nil, "no scope")
			expect.eq(CameraFeel.scopeFov({}, 1), nil, "empty scope")
		end,
		["camera distances by situation"] = function()
			expect.eq(CameraFeel.zoomDistance("Normal"), 3.6, "normal")
			expect.eq(CameraFeel.zoomDistance("Sprint"), 5.0, "sprint")
			expect.eq(CameraFeel.zoomDistance("Aim"), 1.9, "aim")
			expect.eq(CameraFeel.zoomDistance("Dive"), 6.0, "dive")
			expect.eq(CameraFeel.zoomDistance("WallRun"), 3.0, "wall run")
			expect.eq(CameraFeel.zoomDistance("Climb"), 4.5, "climb")
			expect.eq(CameraFeel.zoomDistance("Nope"), 3.6, "unknown key")
		end,
		["zoom priority is dive, climb, wall run, fast fall, aim, sprint, normal"] = function()
			expect.eq(CameraFeel.zoomKey("Dive", -40, true), "Dive", "dive")
			expect.eq(CameraFeel.zoomKey("Vault", 0, true), "Climb", "vault")
			expect.eq(CameraFeel.zoomKey("WallRun", 0, true), "WallRun", "wall run")
			expect.eq(CameraFeel.zoomKey("Walk", -31, true), "Climb", "falling")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, true), "Aim", "aiming over sprint")
			expect.eq(CameraFeel.zoomKey("Roll", 0, true), "Aim", "aiming in a roll")
			expect.eq(CameraFeel.zoomKey("Walk", 0, true), "Aim", "aiming")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, false), "Sprint", "sprint")
			expect.eq(CameraFeel.zoomKey("Roll", 0, false), "Sprint", "roll")
			for _, state in { "Walk", "Crouch", "Slide", "Prone", "Sidestep", "Unknown" } do
				expect.eq(CameraFeel.zoomKey(state, 0, false), "Normal", state)
			end
		end,
		["hip fire does not push the camera in"] = function()
			expect.eq(Camera.zoomFiring, nil, "no fire zoom")
			expect.eq(Camera.fireHold, nil, "no fire hold")
		end,
		["each distance has its own in and out time"] = function()
			local s = Camera.zoomSettle
			expect.truthy(near(CameraFeel.zoomTau("Normal", "Sprint"), 0.15 / s), "sprint out")
			expect.truthy(near(CameraFeel.zoomTau("Sprint", "Normal"), 0.35 / s), "sprint back in")
			expect.truthy(near(CameraFeel.zoomTau("Normal", "Aim"), 0.25 / s), "aim in")
			expect.truthy(near(CameraFeel.zoomTau("Aim", "Normal"), 0.3 / s), "aim out")
			expect.truthy(near(CameraFeel.zoomTau("Sprint", "Aim"), 0.25 / s), "aim from a sprint")
			expect.truthy(near(CameraFeel.zoomTau("Aim", "Sprint"), 0.15 / s), "sprint from aiming")
			expect.eq(CameraFeel.zoomTau("Dive", "Normal"), Camera.zoom.Dive.leave / s, "dive landing")
			expect.eq(CameraFeel.zoomTau("Normal", "WallRun"), Camera.zoom.WallRun.enter / s, "wall run")
			expect.eq(CameraFeel.zoomTau("Normal", "Climb"), Camera.zoom.Climb.enter / s, "climb")
		end,
		["the sprint pull-back settles in 0.15 s and comes back slower"] = function()
			local gap = 5.0 - 3.6
			local out = CameraFeel.damp(3.6, 5.0, 0.15, CameraFeel.zoomTau("Normal", "Sprint"))
			expect.truthy((5.0 - out) / gap < 0.051, "95% out after 0.15 s")
			local back = CameraFeel.damp(5.0, 3.6, 0.15, CameraFeel.zoomTau("Sprint", "Normal"))
			expect.truthy((back - 3.6) / gap > 0.2, "still on the way back after 0.15 s")
			back = CameraFeel.damp(5.0, 3.6, 0.35, CameraFeel.zoomTau("Sprint", "Normal"))
			expect.truthy((back - 3.6) / gap < 0.051, "95% back after 0.35 s")
		end,
		["shot kick is one degree per recoil degree, capped at 8"] = function()
			expect.truthy(near(CameraFeel.kick(1), 1.0), "scales")
			expect.truthy(near(CameraFeel.kick(1.3), 1.3), "rifle")
			expect.eq(CameraFeel.kick(7), 7, "sniper")
			expect.eq(CameraFeel.kick(100), Camera.kickMax, "cap")
			expect.eq(Camera.kickMax, 8, "cap value")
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
