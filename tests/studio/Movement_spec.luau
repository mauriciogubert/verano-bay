--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local Config = (require :: any)((Shared :: any).Config.Movement)
	local Movement = (require :: any)((Shared :: any).Logic.Movement)

	local function input(overrides: { [string]: any }?): any
		local i: any = { sprint = false, crouchPressed = false, jumpPressed = false, moving = false, aiming = false }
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
		["state names are the seven the remote allows"] = function()
			expect.deepEq(Movement.names, { "Walk", "Sprint", "Slide", "Dive", "Prone", "Roll", "Vault" })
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
		["crouch while sprinting too slowly does not slide"] = function()
			local s = stateIn("Sprint")
			step(s, input(crouching), sensors({ speed = Config.slide.minEntrySpeed - 1 }))
			expect.eq(s.name, "Sprint")
		end,
		["a slide cooldown blocks the next slide"] = function()
			local s = stateIn("Slide")
			step(s, input(), sensors(), Config.slide.duration + 0.01)
			expect.eq(s.name, "Walk", "slide ended on its timer")
			expect.truthy(s.slideCooldown > 0, "cooldown running")
			s.name = "Sprint"
			step(s, input(crouching), sensors({ speed = 25 }), 0.016)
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
		["a Dive lands in Prone, or Roll when sprint is held and moving"] = function()
			local plain = stateIn("Dive")
			step(plain, input(), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(plain.name, "Prone")
			local rolling = stateIn("Dive")
			step(rolling, input(sprinting), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(rolling.name, "Roll")
			local heldStill = stateIn("Dive")
			step(heldStill, input({ sprint = true }), sensors(), Config.dive.minAirTime + 0.01)
			expect.eq(heldStill.name, "Prone", "sprint without moving")
		end,
		["a Dive stays a Dive while airborne"] = function()
			local s = stateIn("Dive")
			step(s, input(), sensors({ grounded = false }), 1)
			expect.eq(s.name, "Dive")
		end,
		["crouch while walking goes prone"] = function()
			local s = Movement.newState()
			local events = step(s, input({ crouchPressed = true }), sensors())
			expect.eq(s.name, "Prone")
			expect.deepEq(events, { "exit:Walk", "enter:Prone" })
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
