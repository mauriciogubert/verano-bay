--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local Config = (require :: any)((Shared :: any).Config.Movement)
	local Movement = (require :: any)((Shared :: any).Logic.Movement)

	local function input(overrides: { [string]: any }?): any
		local i: any = {
			sprint = false,
			crouchPressed = false,
			divePressed = false,
			jumpPressed = false,
			moving = false,
			aiming = false,
		}
		for k, v in overrides or {} do
			i[k] = v
		end
		return i
	end

	local function sensors(overrides: { [string]: any }?): any
		local s: any = { grounded = true, speed = 0, fallSpeed = 0, vault = "none", blocked = false }
		for k, v in overrides or {} do
			s[k] = v
		end
		return s
	end

	-- A state already in `name`, as if it had just been entered.
	local function stateIn(name: string): any
		local s: any = Movement.newState()
		s.name = name
		return s
	end

	-- A state in `name` well into the air (past every take-off delay).
	local function airborne(name: string): any
		local s = stateIn(name)
		s.wasGrounded = false
		s.airTime = 0.5
		return s
	end

	local function step(state: any, i: any, s: any, dt: number?): { string }
		local _, events = Movement.step(state, i, s, dt or 0.016)
		return events
	end

	local sprinting = { sprint = true, moving = true }
	local crouching = { sprint = true, moving = true, crouchPressed = true }
	local running = { sprint = true, moving = true, forward = true }

	return {
		["a new state is Walk with no timers running"] = function()
			local s = Movement.newState()
			expect.eq(s.name, "Walk")
			expect.eq(s.timer, 0)
			expect.eq(s.slideCooldown, 0)
		end,
		["state names are the ten the remote allows"] = function()
			local names = {
				"Walk",
				"Sprint",
				"Slide",
				"Dive",
				"Prone",
				"Roll",
				"Vault",
				"Crouch",
				"WallRun",
				"Sidestep",
			}
			expect.deepEq(Movement.names, names)
			for _, name in Movement.names do
				expect.truthy(#name <= 8 and string.match(name, "^%a+$") ~= nil, name)
			end
			expect.truthy(Movement.isValidName("WallRun"))
			expect.truthy(Movement.isValidName("Sidestep"))
			expect.truthy(Movement.isValidName("Crouch"))
			expect.truthy(Movement.isValidName("Prone"))
			expect.falsy(Movement.isValidName("Fly"))
		end,
		["sprint held while moving on the ground enters Sprint"] = function()
			local s = Movement.newState()
			local events = step(s, input(sprinting), sensors())
			expect.eq(s.name, "Sprint")
			expect.deepEq(events, { "exit:Walk", "enter:Sprint" })
		end,
		["sprint needs moving, ground and no aiming"] = function()
			local a = Movement.newState()
			step(a, input({ sprint = true }), sensors())
			expect.eq(a.name, "Walk", "standing still")
			local b = Movement.newState()
			step(b, input(sprinting), sensors({ grounded = false }))
			expect.eq(b.name, "Walk", "airborne")
			local c = Movement.newState()
			step(c, input({ sprint = true, moving = true, aiming = true }), sensors())
			expect.eq(c.name, "Walk", "aiming")
		end,
		["Sprint drops to Walk when sprint is released, you stop or aim"] = function()
			local cases = {
				{ input = { sprint = false, moving = true }, sensors = {} },
				{ input = { sprint = true, moving = false }, sensors = {} },
				{ input = { sprint = true, moving = true, aiming = true }, sensors = {} },
			}
			for n, case in cases do
				local s = stateIn("Sprint")
				step(s, input(case.input), sensors(case.sensors))
				expect.eq(s.name, "Walk", `case {n}`)
			end
		end,
		["Sprint stays Sprint mid-air"] = function()
			local s = stateIn("Sprint")
			local events = step(s, input(sprinting), sensors({ grounded = false }))
			expect.eq(s.name, "Sprint")
			expect.deepEq(events, {})
		end,
		["sprint needs ground to start"] = function()
			local air = Movement.newState()
			step(air, input(sprinting), sensors({ grounded = false }))
			expect.eq(air.name, "Walk", "airborne")
			local ground = Movement.newState()
			step(ground, input(sprinting), sensors())
			expect.eq(ground.name, "Sprint", "grounded")
		end,
		["crouch while sprinting fast enough slides"] = function()
			local s = stateIn("Sprint")
			local events = step(s, input(crouching), sensors({ speed = 25 }))
			expect.eq(s.name, "Slide")
			expect.deepEq(events, { "exit:Sprint", "enter:Slide" })
		end,
		["crouch while sprinting too slowly crouches instead of sliding"] = function()
			local s = stateIn("Sprint")
			step(s, input(crouching), sensors({ speed = Config.slide.minEntrySpeed - 1 }))
			expect.eq(s.name, "Crouch")
		end,
		["a slide cooldown blocks the next slide"] = function()
			local s = stateIn("Slide")
			step(s, input(), sensors(), Config.slide.duration + 0.01)
			expect.eq(s.name, "Walk", "slide ended on its timer")
			expect.truthy(s.slideCooldown > 0, "cooldown running")
			s.name = "Sprint"
			step(s, input(crouching), sensors({ speed = 25, grounded = false }), 0.016)
			expect.eq(s.name, "Sprint", "still cooling down")
			step(s, input(sprinting), sensors({ speed = 25 }), Config.slide.cooldown)
			step(s, input(crouching), sensors({ speed = 25 }), 0.016)
			expect.eq(s.name, "Slide", "cooldown over")
		end,
		["Slide lasts its duration then returns to Walk"] = function()
			local s = stateIn("Slide")
			step(s, input(), sensors(), Config.slide.duration - 0.05)
			expect.eq(s.name, "Slide", "still sliding")
			local events = step(s, input(), sensors(), 0.06)
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Slide", "enter:Walk" })
		end,
		["jump during Slide dives"] = function()
			local s = stateIn("Slide")
			local events = step(s, input({ jumpPressed = true }), sensors())
			expect.eq(s.name, "Dive")
			expect.deepEq(events, { "exit:Slide", "enter:Dive" })
		end,
		["a Dive cannot land before its minimum air time"] = function()
			local s = stateIn("Dive")
			step(s, input(), sensors({ grounded = true }), Config.dive.minAirTime - 0.05)
			expect.eq(s.name, "Dive")
		end,
		["a Dive lands in Roll when the dive key is held, Prone when not"] = function()
			local plain = stateIn("Dive")
			step(plain, input(), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(plain.name, "Prone")
			expect.truthy(plain.autoStand, "a dive landing gets up by itself")
			local moving = stateIn("Dive")
			step(moving, input({ sprint = true, moving = true }), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(moving.name, "Prone", "moving without the key")
			local held = stateIn("Dive")
			step(held, input({ diveHeld = true }), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(held.name, "Roll", "key held")
			expect.eq(held.diveCooldown, 0, "landing in Roll starts no cooldown")
		end,
		["a Dive that lands after flopBefore lands on its feet"] = function()
			local late = Config.dive.flopBefore + 0.01
			local walk = stateIn("Dive")
			local events = step(walk, input(), sensors(), late)
			expect.eq(walk.name, "Walk", "no sprint held")
			expect.deepEq(events, { "exit:Dive", "enter:Walk" })
			expect.falsy(walk.autoStand, "nothing to get up from")
			local sprint = stateIn("Dive")
			step(sprint, input(sprinting), sensors(), late)
			expect.eq(sprint.name, "Sprint", "sprint held")
			local held = stateIn("Dive")
			step(held, input({ diveHeld = true }), sensors(), late)
			expect.eq(held.name, "Roll", "key held still rolls")
			local quick = stateIn("Dive")
			step(quick, input(sprinting), sensors(), Config.dive.flopBefore - 0.01)
			expect.eq(quick.name, "Prone", "an early landing flops even when sprinting")
		end,
		["a dive landing in Prone gets up by itself after landStand"] = function()
			local s = stateIn("Dive")
			step(s, input(), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(s.name, "Prone")
			local events = step(s, input(), sensors(), Config.dive.landStand - 0.05)
			expect.falsy(s.standing, "still lying")
			expect.deepEq(events, {})
			events = step(s, input(), sensors(), 0.06)
			expect.truthy(s.standing, "getting up")
			expect.deepEq(events, { "standUp" })
			step(s, input(), sensors(), Config.prone.standUp + 0.01)
			expect.eq(s.name, "Walk")
		end,
		["a Prone that is not a dive landing stays down"] = function()
			local s = stateIn("Prone")
			step(s, input(), sensors(), Config.dive.landStand + 1)
			expect.eq(s.name, "Prone")
			expect.falsy(s.standing)
		end,
		["a Dive stays a Dive while airborne"] = function()
			local s = stateIn("Dive")
			step(s, input(), sensors({ grounded = false }), 1)
			expect.eq(s.name, "Dive")
		end,
		["crouch while walking crouches"] = function()
			local s = Movement.newState()
			local events = step(s, input({ crouchPressed = true }), sensors())
			expect.eq(s.name, "Crouch")
			expect.deepEq(events, { "exit:Walk", "enter:Crouch" })
		end,
		["a second crouch press stands up"] = function()
			local s = Movement.newState()
			step(s, input({ crouchPressed = true }), sensors())
			local events = step(s, input({ crouchPressed = true }), sensors())
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Crouch", "enter:Walk" })
		end,
		["jump while crouched stands up"] = function()
			local s = stateIn("Crouch")
			local events = step(s, input({ jumpPressed = true }), sensors())
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Crouch", "enter:Walk" })
		end,
		["sprint held and moving while crouched sprints"] = function()
			local s = stateIn("Crouch")
			local events = step(s, input(sprinting), sensors())
			expect.eq(s.name, "Sprint")
			expect.deepEq(events, { "exit:Crouch", "enter:Sprint" })
		end,
		["a crouch holds while aiming with sprint held"] = function()
			local s = stateIn("Crouch")
			step(s, input({ sprint = true, moving = true, aiming = true }), sensors())
			expect.eq(s.name, "Crouch")
		end,
		["sprint held since before the crouch does not end it"] = function()
			local s = stateIn("Sprint")
			step(s, input({ sprint = true, moving = true, crouchPressed = true }), sensors({ speed = 1 }))
			expect.eq(s.name, "Crouch")
			step(s, input(sprinting), sensors())
			expect.eq(s.name, "Crouch", "still held")
			step(s, input({ moving = true }), sensors())
			expect.eq(s.name, "Crouch", "released")
			step(s, input(sprinting), sensors())
			expect.eq(s.name, "Sprint", "fresh press")
		end,
		["crouch in the air while sprinting does not slide"] = function()
			local s = stateIn("Sprint")
			local held = input({ sprint = true, moving = true, crouchPressed = true })
			step(s, held, sensors({ speed = 25, grounded = false }))
			expect.eq(s.name, "Sprint")
		end,
		["a crouch ends after 0.3 s without ground"] = function()
			local s = stateIn("Crouch")
			step(s, input(), sensors({ grounded = false }), 0.1)
			expect.eq(s.name, "Crouch", "short hop")
			step(s, input(), sensors({ grounded = false }), 0.2)
			expect.eq(s.name, "Walk")
			local fresh = stateIn("Crouch")
			step(fresh, input(), sensors({ grounded = false }), 0.3)
			expect.eq(fresh.name, "Walk", "one long step")
		end,
		["blocked in a crouch returns to Walk"] = function()
			local s = stateIn("Crouch")
			local events = step(s, input(), sensors({ blocked = true }))
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Crouch", "enter:Walk" })
		end,
		["crouch in the air does not go prone"] = function()
			local s = Movement.newState()
			step(s, input({ crouchPressed = true }), sensors({ grounded = false }))
			expect.eq(s.name, "Walk")
		end,
		["Prone stands up after standUp on crouch"] = function()
			local s = stateIn("Prone")
			local events = step(s, input({ crouchPressed = true }), sensors())
			expect.eq(s.name, "Prone", "standing begins")
			expect.truthy(s.standing, "standing flag")
			expect.deepEq(events, { "standUp" })
			step(s, input(), sensors(), Config.prone.standUp - 0.05)
			expect.eq(s.name, "Prone", "not yet")
			events = step(s, input(), sensors(), 0.06)
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Prone", "enter:Walk" })
		end,
		["Prone stands up on jump too, and ignores input while standing"] = function()
			local s = stateIn("Prone")
			step(s, input({ jumpPressed = true }), sensors())
			expect.truthy(s.standing, "standing flag")
			step(s, input({ crouchPressed = true, jumpPressed = true }), sensors(), 0.1)
			expect.eq(s.name, "Prone")
			expect.truthy(s.timer < Config.prone.standUp, "timer not reset by more input")
		end,
		["a jump on the ground never vaults: a plain jump clears low cover"] = function()
			for _, name in { "Walk", "Sprint" } do
				local s = stateIn(name)
				step(s, input({ sprint = true, moving = true, jumpPressed = true }), sensors({ vault = "mantle" }))
				expect.truthy(s.name ~= "Vault", name)
			end
		end,
		["a second jump press in the air grabs a ledge"] = function()
			for _, name in { "Walk", "Sprint", "Dive" } do
				local s = airborne(name)
				local events = step(s, input({ jumpPressed = true }), sensors({ grounded = false, vault = "mantle" }))
				expect.eq(s.name, "Vault", name)
				expect.eq(s.vaultKind, "mantle", name)
				expect.deepEq(events, { `exit:{name}`, "enter:Vault" }, name)
			end
		end,
		["a ledge grab needs the air, the press, a ledge and grabAfter since takeoff"] = function()
			local ground = Movement.newState()
			step(ground, input({ jumpPressed = true }), sensors({ vault = "mantle" }))
			expect.eq(ground.name, "Walk", "grounded")
			local noPress = airborne("Walk")
			step(noPress, input(), sensors({ grounded = false, vault = "mantle" }))
			expect.eq(noPress.name, "Walk", "no jump press")
			local noLedge = airborne("Walk")
			step(noLedge, input({ jumpPressed = true }), sensors({ grounded = false }))
			expect.eq(noLedge.name, "Walk", "no ledge")
			local early = Movement.newState()
			local ledge = sensors({ grounded = false, vault = "mantle" })
			step(early, input(), sensors({ grounded = false }), 0.1)
			step(early, input({ jumpPressed = true }), ledge, 0.03)
			expect.eq(early.name, "Walk", "too soon after takeoff")
			step(early, input({ jumpPressed = true }), ledge, 0.03)
			expect.eq(early.name, "Vault", "grabAfter passed")
		end,
		["a ledge climb lasts mantleTime (0.7 s)"] = function()
			expect.truthy(math.abs(Movement.vaultDuration() - 0.7) < 1e-6, "0.7 s")
			local s = stateIn("Vault")
			step(s, input(), sensors(), Config.vault.mantleTime - 0.05)
			expect.eq(s.name, "Vault", "still climbing")
			local events = step(s, input(), sensors(), 0.06)
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Vault", "enter:Walk" })
		end,
		["a move key held ends the ledge climb at moveAfter"] = function()
			local s = stateIn("Vault")
			step(s, input({ moving = true }), sensors(), Config.vault.moveAfter - 0.05)
			expect.eq(s.name, "Vault", "still pulling up")
			local events = step(s, input({ moving = true }), sensors(), 0.06)
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Vault", "enter:Walk" })
			local still = stateIn("Vault")
			step(still, input(), sensors(), Config.vault.moveAfter + 0.01)
			expect.eq(still.name, "Vault", "no move key: the whole climb")
		end,
		["a sprint jump beside a wall starts a wall run"] = function()
			for _, side in { 1, -1 } do
				local s = airborne("Sprint")
				local events = step(s, input(running), sensors({ grounded = false, wallSide = side }))
				expect.eq(s.name, "WallRun", `side {side}`)
				expect.eq(s.wallSide, side, `side {side}`)
				expect.deepEq(events, { "exit:Sprint", "enter:WallRun" }, `side {side}`)
			end
		end,
		["no wall run without sprint, forward, the air, a wall or minAirTime"] = function()
			local function runs(i: { [string]: any }, s: { [string]: any }, fresh: boolean?): boolean
				local st = if fresh then stateIn("Sprint") else airborne("Sprint")
				st.wasGrounded = false
				step(st, input(i), sensors(s))
				return st.name == "WallRun"
			end
			local wall = { grounded = false, wallSide = 1 }
			expect.truthy(runs(running, wall), "all set")
			expect.falsy(runs({ moving = true, forward = true }, wall), "sprint released")
			expect.falsy(runs({ sprint = true, moving = true }, wall), "not forward")
			expect.falsy(runs({ sprint = true, moving = true, forward = true, aiming = true }, wall), "aiming")
			expect.falsy(runs(running, { grounded = false, wallSide = 0 }), "no wall")
			expect.falsy(runs(running, { wallSide = 1 }), "grounded")
			expect.falsy(runs(running, wall, true), "just took off")
		end,
		["a wall run ends on its timer and lands back in Sprint"] = function()
			local s = airborne("WallRun")
			s.wallSide = 1
			local wall = sensors({ grounded = false, wallSide = 1 })
			step(s, input(running), wall, Config.wallRun.duration - 0.05)
			expect.eq(s.name, "WallRun", "still running")
			local events = step(s, input(running), wall, 0.06)
			expect.eq(s.name, "Sprint")
			expect.deepEq(events, { "exit:WallRun", "enter:Sprint" })
		end,
		["Jump during a wall run jumps off it"] = function()
			local s = airborne("WallRun")
			s.wallSide = -1
			local jump = { sprint = true, moving = true, forward = true, jumpPressed = true }
			local events = step(s, input(jump), sensors({ grounded = false, wallSide = -1, vault = "mantle" }))
			expect.eq(s.name, "Sprint")
			expect.deepEq(events, { "wallJump", "exit:WallRun", "enter:Sprint" })
			local walk = airborne("WallRun")
			walk.wallSide = 1
			local walking = input({ moving = true, forward = true, jumpPressed = true })
			step(walk, walking, sensors({ grounded = false, wallSide = 1 }))
			expect.eq(walk.name, "Walk", "sprint released")
		end,
		["a wall run ends when the wall, forward or the air is lost"] = function()
			local function ends(i: { [string]: any }, s: { [string]: any }): boolean
				local st = airborne("WallRun")
				st.wallSide = 1
				local events = step(st, input(i), sensors(s))
				return st.name ~= "WallRun" and events[1] == "exit:WallRun"
			end
			local wall = { grounded = false, wallSide = 1 }
			expect.truthy(ends(running, { grounded = false, wallSide = 0 }), "wall ends")
			expect.truthy(ends(running, { grounded = false, wallSide = -1 }), "other side")
			expect.truthy(ends({ sprint = true, moving = true }, wall), "forward released")
			expect.truthy(ends(running, { wallSide = 1 }), "grounded")
			expect.falsy(ends(running, wall), "still on the wall")
		end,
		["a wall run cooldown blocks the next one"] = function()
			local s = airborne("WallRun")
			s.wallSide = 1
			local wall = sensors({ grounded = false, wallSide = 1 })
			step(s, input(running), sensors({ grounded = false, wallSide = 0 }))
			expect.eq(s.name, "Sprint", "wall ended")
			expect.eq(s.wallRunCooldown, Config.wallRun.cooldown)
			step(s, input(running), wall)
			expect.eq(s.name, "Sprint", "cooling down")
			step(s, input(running), sensors({ grounded = false }), Config.wallRun.cooldown)
			step(s, input(running), wall)
			expect.eq(s.name, "WallRun", "cooldown over")
		end,
		["a double-tapped A or D sidesteps from Walk, Sprint and Crouch"] = function()
			for _, name in { "Walk", "Sprint", "Crouch" } do
				local s = stateIn(name)
				local events = step(s, input({ sprint = true, moving = true, stepPressed = -1 }), sensors())
				expect.eq(s.name, "Sidestep", name)
				expect.eq(s.stepSide, -1, name)
				expect.deepEq(events, { `exit:{name}`, "enter:Sidestep" }, name)
			end
		end,
		["no sidestep in the air, without a tap or from a slide"] = function()
			local air = Movement.newState()
			step(air, input({ stepPressed = 1 }), sensors({ grounded = false }))
			expect.eq(air.name, "Walk", "airborne")
			local none = Movement.newState()
			step(none, input({ stepPressed = 0 }), sensors())
			expect.eq(none.name, "Walk", "no tap")
			local slide = stateIn("Slide")
			step(slide, input({ stepPressed = 1 }), sensors())
			expect.eq(slide.name, "Slide", "sliding")
		end,
		["a Sidestep lasts its duration, then a cooldown"] = function()
			local s = Movement.newState()
			step(s, input({ stepPressed = 1 }), sensors())
			expect.eq(s.name, "Sidestep")
			expect.eq(s.stepSide, 1)
			step(s, input(), sensors(), Config.sidestep.duration - 0.05)
			expect.eq(s.name, "Sidestep", "still stepping")
			local events = step(s, input(), sensors(), 0.06)
			expect.eq(s.name, "Walk")
			expect.deepEq(events, { "exit:Sidestep", "enter:Walk" })
			expect.eq(s.stepCooldown, Config.sidestep.cooldown)
			step(s, input({ stepPressed = -1 }), sensors())
			expect.eq(s.name, "Walk", "cooling down")
			step(s, input(), sensors(), Config.sidestep.cooldown)
			step(s, input({ stepPressed = -1 }), sensors())
			expect.eq(s.name, "Sidestep", "cooldown over")
			expect.eq(s.stepSide, -1)
		end,
		["a sidestep covers its distance and eases out"] = function()
			local c = Config.sidestep
			local n = 300
			local dist = 0
			for i = 1, n do
				dist += Movement.sidestepSpeed((i - 0.5) * c.duration / n) * c.duration / n
			end
			expect.truthy(math.abs(dist - c.distance) < 0.01, `distance {dist}`)
			expect.truthy(Movement.sidestepSpeed(0) > Movement.sidestepSpeed(c.duration), "eases out")
		end,
		["a double tap is two taps within tapWindow"] = function()
			expect.truthy(Movement.isDoubleTap(1, 1 + Config.sidestep.tapWindow - 0.01), "inside")
			expect.falsy(Movement.isDoubleTap(1, 1 + Config.sidestep.tapWindow + 0.01), "too slow")
			expect.falsy(Movement.isDoubleTap(-math.huge, 5), "no first tap")
		end,
		["a Slide under something keeps going, then crouches at maxDuration"] = function()
			local s = stateIn("Slide")
			step(s, input(), sensors({ overhead = true }), Config.slide.duration + 0.01)
			expect.eq(s.name, "Slide", "ceiling: keeps sliding")
			step(s, input(), sensors({ overhead = false }))
			expect.eq(s.name, "Walk", "clear: stands up")
			local stuck = stateIn("Slide")
			step(stuck, input(), sensors({ overhead = true }), Config.slide.maxDuration - 0.05)
			expect.eq(stuck.name, "Slide", "still under")
			local events = step(stuck, input(), sensors({ overhead = true }), 0.06)
			expect.eq(stuck.name, "Crouch")
			expect.deepEq(events, { "exit:Slide", "enter:Crouch" })
		end,
		["slide speed drops mostly early and ends at endSpeed"] = function()
			local c = Config.slide
			local entry = 31
			expect.eq(Movement.slideSpeed(entry, 0), entry)
			expect.truthy(math.abs(Movement.slideSpeed(entry, c.duration) - c.endSpeed) < 1e-6, "end")
			expect.truthy(math.abs(Movement.slideSpeed(entry, c.maxDuration) - c.endSpeed) < 1e-6, "kept going")
			local early = (entry - Movement.slideSpeed(entry, 0.4)) / (entry - c.endSpeed)
			expect.truthy(early > 0.7, `{early} of the slow-down in 0.4 s`)
		end,
		["a hard landing while moving rolls"] = function()
			local s = Movement.newState()
			local hard = Config.roll.fallSpeedForRoll + 5
			step(s, input({ moving = true }), sensors({ grounded = false, fallSpeed = hard }))
			expect.eq(s.name, "Walk", "still falling")
			local events = step(s, input({ moving = true }), sensors({ grounded = true, fallSpeed = hard }))
			expect.eq(s.name, "Roll")
			expect.deepEq(events, { "exit:Walk", "enter:Roll" })
		end,
		["a soft landing, or a hard one standing still, does not roll"] = function()
			local soft = Movement.newState()
			step(soft, input({ moving = true }), sensors({ grounded = false }))
			step(soft, input({ moving = true }), sensors({ fallSpeed = Config.roll.fallSpeedForRoll - 1 }))
			expect.eq(soft.name, "Walk", "soft")
			local still = Movement.newState()
			step(still, input(), sensors({ grounded = false }))
			step(still, input(), sensors({ fallSpeed = 80 }))
			expect.eq(still.name, "Walk", "standing still")
		end,
		["Roll lasts its duration then returns to Walk"] = function()
			local s = stateIn("Roll")
			step(s, input(), sensors(), Config.roll.duration - 0.05)
			expect.eq(s.name, "Roll")
			step(s, input(), sensors(), 0.06)
			expect.eq(s.name, "Walk")
		end,
		["a Roll with sprint held ends straight in Sprint"] = function()
			local s = stateIn("Roll")
			local events = step(s, input(sprinting), sensors(), Config.roll.duration + 0.01)
			expect.eq(s.name, "Sprint")
			expect.deepEq(events, { "exit:Roll", "enter:Sprint" })
			local air = stateIn("Roll")
			step(air, input(sprinting), sensors({ grounded = false }), Config.roll.duration + 0.01)
			expect.eq(air.name, "Walk", "Sprint still needs the ground to start")
		end,
		["the roll lasts 0.6 s and is ready 1.5 s after it starts; a dive keeps 0.35 s"] = function()
			expect.truthy(math.abs(Config.roll.duration - 0.6) < 1e-6, "matches the Roll clip length")
			expect.truthy(math.abs(Config.roll.duration + Config.roll.cooldown - 1.5) < 1e-6, "ready at 1.5 s")
			expect.truthy(math.abs(Config.dive.cooldown - 0.35) < 1e-6, "dive cooldown")
		end,
		["the dive key on the ground rolls from Walk, Sprint and Crouch"] = function()
			for _, name in { "Walk", "Sprint", "Crouch" } do
				local s = stateIn(name)
				local events = step(s, input({ divePressed = true, sprint = true, moving = true }), sensors())
				expect.eq(s.name, "Roll", name)
				expect.deepEq(events, { `exit:{name}`, "enter:Roll" }, name)
			end
		end,
		["the dive key in the air from Walk and Sprint is an air dive"] = function()
			for _, name in { "Walk", "Sprint" } do
				local s = stateIn(name)
				s.wasGrounded = false
				local held = input({ divePressed = true, sprint = true, moving = true })
				local events = step(s, held, sensors({ grounded = false }))
				expect.eq(s.name, "Dive", name)
				expect.eq(s.diveKind, "air", name)
				expect.deepEq(events, { `exit:{name}`, "enter:Dive" }, name)
			end
		end,
		["slide plus jump is a slide dive"] = function()
			local s = stateIn("Slide")
			s.diveKind = "air"
			step(s, input({ jumpPressed = true }), sensors())
			expect.eq(s.name, "Dive")
			expect.eq(s.diveKind, "slide")
		end,
		["the dive key does nothing during the cooldown and works after it"] = function()
			local s = Movement.newState()
			s.diveCooldown = 0.3
			step(s, input({ divePressed = true, moving = true }), sensors(), 0.1)
			expect.eq(s.name, "Walk", "cooling down")
			step(s, input({ divePressed = true, moving = true }), sensors(), 0.3)
			expect.eq(s.name, "Roll", "cooldown over")
		end,
		["the dive key does nothing standing still on the ground, and dives in the air"] = function()
			for _, name in { "Walk", "Crouch" } do
				local s = stateIn(name)
				step(s, input({ divePressed = true }), sensors(), 0.016)
				expect.eq(s.name, name, name .. " standing still")
			end
			local air = Movement.newState()
			air.wasGrounded = false
			step(air, input({ divePressed = true }), sensors({ grounded = false }), 0.016)
			expect.eq(air.name, "Dive", "in the air")
		end,
		["leaving Roll starts the dive cooldown"] = function()
			local s = stateIn("Roll")
			step(s, input(), sensors(), Config.roll.duration + 0.01)
			expect.eq(s.name, "Walk")
			expect.eq(s.diveCooldown, Config.roll.cooldown)
			step(s, input({ divePressed = true }), sensors(), 0.016)
			expect.eq(s.name, "Walk", "too soon to roll again")
		end,
		["landing a Dive in Prone starts the dive cooldown"] = function()
			local s = stateIn("Dive")
			step(s, input(), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(s.name, "Prone")
			expect.eq(s.diveCooldown, Config.dive.cooldown)
		end,
		["the dive cooldown counts down while blocked"] = function()
			local s = Movement.newState()
			s.diveCooldown = 0.3
			step(s, input(), sensors({ blocked = true }), 0.4)
			expect.eq(s.diveCooldown, 0)
			step(s, input({ divePressed = true, moving = true }), sensors(), 0.016)
			expect.eq(s.name, "Roll")
		end,
		["Crouch in the air plus the dive key is an air dive"] = function()
			local s = stateIn("Crouch")
			s.wasGrounded = false
			step(s, input({ divePressed = true }), sensors({ grounded = false }))
			expect.eq(s.name, "Dive")
			expect.eq(s.diveKind, "air")
		end,
		["Sprint plus the dive key and crouch in one step rolls, not slides"] = function()
			local s = stateIn("Sprint")
			step(s, input({ divePressed = true, crouchPressed = true, sprint = true, moving = true }), sensors())
			expect.eq(s.name, "Roll")
		end,
		["Slide plus the dive key rolls"] = function()
			local s = stateIn("Slide")
			local events = step(s, input({ divePressed = true }), sensors())
			expect.eq(s.name, "Roll")
			expect.deepEq(events, { "exit:Slide", "enter:Roll" })
		end,
		["Slide plus crouch crouches only after cancelAfter"] = function()
			local early = stateIn("Slide")
			step(early, input({ crouchPressed = true }), sensors(), Config.slide.cancelAfter - 0.05)
			expect.eq(early.name, "Slide", "too early")
			local late = stateIn("Slide")
			local events = step(late, input({ crouchPressed = true }), sensors(), Config.slide.cancelAfter + 0.01)
			expect.eq(late.name, "Crouch")
			expect.deepEq(events, { "exit:Slide", "enter:Crouch" })
		end,
		["Prone plus the dive key rolls"] = function()
			local s = stateIn("Prone")
			local events = step(s, input({ divePressed = true }), sensors())
			expect.eq(s.name, "Roll")
			expect.deepEq(events, { "exit:Prone", "enter:Roll" })
		end,
		["blocked returns to Walk at once from every state"] = function()
			for _, name in Movement.names do
				local s = stateIn(name)
				local events = step(s, input(sprinting), sensors({ blocked = true }))
				expect.eq(s.name, "Walk", name)
				if name ~= "Walk" then
					expect.deepEq(events, { `exit:{name}`, "enter:Walk" }, name)
				else
					expect.deepEq(events, {}, name)
				end
			end
		end,
		["blocked ignores every input"] = function()
			local s = Movement.newState()
			local everything = { sprint = true, moving = true, crouchPressed = true, jumpPressed = true }
			step(s, input(everything), sensors({ blocked = true, vault = "mantle", wallSide = 1, speed = 30 }))
			expect.eq(s.name, "Walk")
		end,
		["leaving a slide by block still starts the cooldown"] = function()
			local s = stateIn("Slide")
			step(s, input(), sensors({ blocked = true }))
			expect.eq(s.name, "Walk")
			expect.truthy(s.slideCooldown > 0, "cooldown")
		end,
	}
end
