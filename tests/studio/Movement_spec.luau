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
		local s: any = { grounded = true, speed = 0, fallSpeed = 0, vault = "none", vaultHeight = 0, blocked = false }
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

	local function step(state: any, i: any, s: any, dt: number?): { string }
		local _, events = Movement.step(state, i, s, dt or 0.016)
		return events
	end

	local sprinting = { sprint = true, moving = true }
	local crouching = { sprint = true, moving = true, crouchPressed = true }

	return {
		["a new state is Walk with no timers running"] = function()
			local s = Movement.newState()
			expect.eq(s.name, "Walk")
			expect.eq(s.timer, 0)
			expect.eq(s.slideCooldown, 0)
		end,
		["state names are the eight the remote allows"] = function()
			expect.deepEq(Movement.names, { "Walk", "Sprint", "Slide", "Dive", "Prone", "Roll", "Vault", "Crouch" })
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
		["a Dive lands in Roll when a movement key is held, Prone when not"] = function()
			local plain = stateIn("Dive")
			step(plain, input(), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(plain.name, "Prone")
			local rolling = stateIn("Dive")
			step(rolling, input({ moving = true }), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(rolling.name, "Roll", "moving without sprint")
			expect.eq(rolling.diveCooldown, 0, "landing in Roll starts no cooldown")
			local heldStill = stateIn("Dive")
			step(heldStill, input({ sprint = true }), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(heldStill.name, "Prone", "sprint without moving")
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
		["jump at a low wall vaults, at a ledge mantles"] = function()
			local walk = Movement.newState()
			local events = step(walk, input({ jumpPressed = true }), sensors({ vault = "vault" }))
			expect.eq(walk.name, "Vault")
			expect.eq(walk.vaultKind, "vault")
			expect.deepEq(events, { "exit:Walk", "enter:Vault" })
			local sprint = stateIn("Sprint")
			step(sprint, input({ sprint = true, moving = true, jumpPressed = true }), sensors({ vault = "mantle" }))
			expect.eq(sprint.name, "Vault", "from Sprint")
			expect.eq(sprint.vaultKind, "mantle")
		end,
		["no vault without the sensor, the jump press or the ground"] = function()
			local a = Movement.newState()
			step(a, input({ jumpPressed = true }), sensors({ vault = "none" }))
			expect.eq(a.name, "Walk", "nothing to vault")
			local b = Movement.newState()
			step(b, input(), sensors({ vault = "vault" }))
			expect.eq(b.name, "Walk", "no jump press")
			local c = Movement.newState()
			step(c, input({ jumpPressed = true }), sensors({ vault = "vault", grounded = false }))
			expect.eq(c.name, "Walk", "airborne")
		end,
		["Vault lasts vaultTime and mantle lasts mantleTime"] = function()
			local vault = stateIn("Vault")
			vault.vaultKind = "vault"
			step(vault, input(), sensors(), Config.vault.vaultTime - 0.05)
			expect.eq(vault.name, "Vault")
			step(vault, input(), sensors(), 0.06)
			expect.eq(vault.name, "Walk")
			local mantle = stateIn("Vault")
			mantle.vaultKind = "mantle"
			step(mantle, input(), sensors(), Config.vault.vaultTime + 0.05)
			expect.eq(mantle.name, "Vault", "mantle is longer")
			step(mantle, input(), sensors(), Config.vault.mantleTime)
			expect.eq(mantle.name, "Walk")
		end,
		["a mantle lasts longer the higher the ledge"] = function()
			local low = stateIn("Vault")
			low.vaultKind = "mantle"
			low.vaultHeight = 7
			expect.truthy(math.abs(Movement.vaultDuration(low) - 0.5) < 1e-6, "height 7")
			local high = stateIn("Vault")
			high.vaultKind = "mantle"
			high.vaultHeight = 9
			expect.truthy(math.abs(Movement.vaultDuration(high) - 0.7) < 1e-6, "height 9")
			step(high, input(), sensors(), 0.6)
			expect.eq(high.name, "Vault", "still climbing")
			step(high, input(), sensors(), 0.11)
			expect.eq(high.name, "Walk")
		end,
		["a vault keeps vaultTime whatever the height"] = function()
			local s = stateIn("Vault")
			s.vaultKind = "vault"
			s.vaultHeight = 4
			expect.eq(Movement.vaultDuration(s), Config.vault.vaultTime)
		end,
		["entering Vault stores the obstacle height"] = function()
			local s = Movement.newState()
			step(s, input({ jumpPressed = true }), sensors({ vault = "mantle", vaultHeight = 8.5 }))
			expect.eq(s.name, "Vault")
			expect.eq(s.vaultHeight, 8.5)
		end,
		["a hard landing while moving rolls"] = function()
			local s = Movement.newState()
			step(s, input({ moving = true }), sensors({ grounded = false, fallSpeed = 60 }))
			expect.eq(s.name, "Walk", "still falling")
			local events = step(s, input({ moving = true }), sensors({ grounded = true, fallSpeed = 60 }))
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
			step(s, input({ divePressed = true }), sensors(), 0.1)
			expect.eq(s.name, "Walk", "cooling down")
			step(s, input({ divePressed = true }), sensors(), 0.3)
			expect.eq(s.name, "Roll", "cooldown over")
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
			expect.eq(s.diveCooldown, Config.roll.cooldown)
		end,
		["the dive cooldown counts down while blocked"] = function()
			local s = Movement.newState()
			s.diveCooldown = 0.3
			step(s, input(), sensors({ blocked = true }), 0.4)
			expect.eq(s.diveCooldown, 0)
			step(s, input({ divePressed = true }), sensors(), 0.016)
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
			step(s, input(everything), sensors({ blocked = true, vault = "vault", speed = 30 }))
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
