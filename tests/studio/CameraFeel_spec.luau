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
			expect.eq(CameraFeel.zoomDistance("Normal"), 5.2, "normal")
			expect.eq(CameraFeel.zoomDistance("Sprint"), 5.6, "sprint")
			expect.eq(CameraFeel.zoomDistance("Aim"), 3.7, "aim")
			expect.eq(CameraFeel.zoomDistance("Crouch"), 3.7, "crouch comes in")
			expect.eq(CameraFeel.zoomDistance("WallRun"), 4.1, "wall run")
			expect.eq(CameraFeel.zoomDistance("Climb"), 6.5, "climb")
			expect.eq(Camera.zoom.Dive, nil, "no dive pull-back")
			expect.eq(CameraFeel.zoomDistance("Dive"), 5.2, "a dive key falls back to normal")
			expect.eq(CameraFeel.zoomDistance("Nope"), 5.2, "unknown key")
		end,
		["the player can zoom out but never closer than the normal distance"] = function()
			local out = CameraFeel.zoomOut(0, 1 / Camera.zoomNotch)
			expect.eq(out, 0, "in at the closest")
			for _ = 1, 40 do
				out = CameraFeel.zoomOut(out, Camera.zoomNotch)
			end
			expect.truthy(near(CameraFeel.zoomDistance("Normal", out), Camera.zoomFarthest), "farthest")
			expect.eq(CameraFeel.zoomDistance("Aim", out), 3.7, "aiming stays at the shoulder")
			for _ = 1, 40 do
				out = CameraFeel.zoomOut(out, 1 / Camera.zoomNotch)
			end
			expect.truthy(near(CameraFeel.zoomDistance("Normal", out), 5.2), "back at the closest")
		end,
		["zoom priority is wall run, fast fall, aim, roll, crouch, forward sprint, normal"] = function()
			local fast = -Camera.climbFallSpeed - 1
			expect.eq(CameraFeel.zoomKey("WallRun", fast, true), "WallRun", "wall run")
			expect.eq(CameraFeel.zoomKey("Walk", fast, true), "Climb", "falling")
			expect.eq(CameraFeel.zoomKey("Dive", fast, false), "Climb", "a dive falling fast")
			expect.truthy(Camera.climbFallSpeed > 53, "a jump landing (53 studs/s) does not pull back")
			expect.eq(CameraFeel.zoomKey("Walk", -53, false), "Normal", "jump landing")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, true), "Aim", "aiming over sprint")
			expect.eq(CameraFeel.zoomKey("Roll", 0, true, "Sprint"), "Aim", "aiming in a roll")
			expect.eq(CameraFeel.zoomKey("Crouch", 0, true), "Aim", "aiming over crouch")
			expect.eq(CameraFeel.zoomKey("Walk", 0, true), "Aim", "aiming")
			expect.eq(CameraFeel.zoomKey("Crouch", 0, false), "Crouch", "crouch")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, false), "Sprint", "sprint")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, false, "Normal", false), "Sprint", "forward sprint")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, false, "Sprint", true), "Normal", "backward sprint")
			expect.eq(CameraFeel.zoomKey("Sprint", 0, false, nil, false, true), "Normal", "handgun sprint")
			for _, state in { "Walk", "Slide", "Dive", "Prone", "Vault", "Sidestep", "Unknown" } do
				expect.eq(CameraFeel.zoomKey(state, 0, false), "Normal", state)
			end
		end,
		["a roll keeps the distance it started with"] = function()
			expect.eq(CameraFeel.zoomKey("Roll", 0, false, "Sprint"), "Sprint", "out of a sprint")
			expect.eq(CameraFeel.zoomKey("Roll", 0, false, "Normal"), "Normal", "out of a walk")
			expect.eq(CameraFeel.zoomKey("Roll", 0, false, "Crouch"), "Crouch", "out of a crouch")
			expect.eq(CameraFeel.zoomKey("Roll", 0, false), "Normal", "no distance before it")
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
			expect.truthy(near(CameraFeel.zoomTau("Aim", "Normal"), 0.35 / s), "aim out")
			expect.truthy(near(CameraFeel.zoomTau("Sprint", "Aim"), 0.25 / s), "aim from a sprint")
			expect.truthy(near(CameraFeel.zoomTau("Aim", "Sprint"), 0.15 / s), "sprint from aiming")
			expect.truthy(near(CameraFeel.zoomTau("Normal", "Crouch"), 0.15 / s), "crouch in")
			expect.truthy(near(CameraFeel.zoomTau("Crouch", "Normal"), 0.2 / s), "stand up")
			expect.truthy(near(CameraFeel.zoomTau("Climb", "Normal"), 0.6 / s), "catch-up after a drop")
			expect.eq(CameraFeel.zoomTau("Normal", "WallRun"), Camera.zoom.WallRun.enter / s, "wall run")
			expect.eq(CameraFeel.zoomTau("Normal", "Climb"), Camera.zoom.Climb.enter / s, "climb")
		end,
		["the zoom settle time is the enter time, or the leave time going back to normal"] = function()
			expect.eq(CameraFeel.zoomSettle("Normal", "Sprint"), 0.15, "sprint out")
			expect.eq(CameraFeel.zoomSettle("Sprint", "Normal"), 0.35, "sprint back in")
			expect.eq(CameraFeel.zoomSettle("Sprint", "Aim"), 0.25, "aim from a sprint")
			expect.eq(CameraFeel.zoomSettle("Normal", "Normal"), 0, "nothing to time")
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
		["the spring settles 95% in its time, starts gently and never overshoots"] = function()
			local dt = 1 / 60
			local x, v = 5.2, 0
			x, v = CameraFeel.spring(x, v, 6.2, dt, 0.15)
			local firstOrder = CameraFeel.damp(5.2, 6.2, dt, 0.15 / 3)
			expect.truthy(x > 5.2 and x - 5.2 < 0.15, "first frame moves under 15%")
			expect.truthy(x < firstOrder, "gentler than the first-order ease")
			for _ = 2, 9 do
				x, v = CameraFeel.spring(x, v, 6.2, dt, 0.15)
			end
			expect.truthy(6.2 - x < 0.051, "95% there after 0.15 s")
			local peak = x
			for _ = 1, 120 do
				x, v = CameraFeel.spring(x, v, 6.2, dt, 0.15)
				peak = math.max(peak, x)
			end
			expect.truthy(peak <= 6.2 + 1e-9, "no overshoot")
			expect.truthy(math.abs(x - 6.2) < 1e-6 and math.abs(v) < 1e-4, "at rest on the target")
		end,
		["the spring keeps its speed through a change of target and jumps with no settle time"] = function()
			local x, v = CameraFeel.spring(0, 10, 0, 0.001, 0.2)
			expect.truthy(x > 0 and v > 0, "keeps moving the way it was going")
			local whole = CameraFeel.spring(1, 0, 3, 0.1, 0.3)
			local a, va = CameraFeel.spring(1, 0, 3, 0.05, 0.3)
			local b = CameraFeel.spring(a, va, 3, 0.05, 0.3)
			expect.truthy(math.abs(whole - b) < 1e-9, "two half steps equal one whole step")
			x, v = CameraFeel.spring(1, 5, 3, 0.1, 0)
			expect.truthy(x == 3 and v == 0, "settle 0 jumps")
		end,
		["shot kick is one degree per recoil degree, capped at 8"] = function()
			expect.truthy(near(CameraFeel.kick(1), 1.0), "scales")
			expect.truthy(near(CameraFeel.kick(1.3), 1.3), "rifle")
			expect.eq(CameraFeel.kick(7), 7, "sniper")
			expect.eq(CameraFeel.kick(100), Camera.kickMax, "cap")
			expect.eq(Camera.kickMax, 8, "cap value")
		end,
		["the lag keeps its part along the view and drops the part across it"] = function()
			local x, z = CameraFeel.lagAlongView(0.3, -0.5, 0, -1, 0)
			expect.truthy(near(x, 0) and near(z, -0.5), "across dropped")
			x, z = CameraFeel.lagAlongView(0.3, -0.5, 0, -1, 1)
			expect.truthy(near(x, 0.3) and near(z, -0.5), "share 1 keeps it all")
			expect.eq(Camera.lagSideways, 0, "shipped: no trail across the view")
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
