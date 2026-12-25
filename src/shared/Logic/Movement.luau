--!strict
-- Pure movement state machine (combat-movement plan, group A; reference video 2). No Roblox calls,
-- so Lune can test it. step() mutates the state table it is given and returns it with the events
-- of this step: "exit:<State>", "enter:<State>", "standUp" (Prone began to stand) and "wallJump"
-- (Jump pressed during a wall run: the controller adds the jump-off impulse). Timers live inside the state.

local Config = require("../Config/Movement")

export type State = {
	name: string,
	timer: number, -- seconds in the current state (in Prone: seconds since standing began)
	slideCooldown: number, -- seconds until a slide may start again
	wasGrounded: boolean, -- grounded at the previous step: the landing edge
	standing: boolean, -- Prone only: the stand-up timer is running
	autoStand: boolean, -- Prone only: a dive landing without the key held, which gets up by itself
	vaultKind: string, -- Vault only: "mantle" (the ledge grab, the only climb)
	airTime: number, -- seconds since the last grounded step (Crouch ends after too long in the air)
	diveCooldown: number, -- seconds until a dive or roll key press works again
	diveKind: string, -- Dive only: "slide" (slide + jump) | "air" (dive key in the air)
	sprintLatch: boolean, -- Crouch only: sprint has been held since the crouch began, so it does not end it
	wallSide: number, -- WallRun only: -1 wall on the left, 1 on the right
	wallRunCooldown: number, -- seconds until a wall run may start again
	stepSide: number, -- Sidestep only: -1 left, 1 right of the camera
	stepCooldown: number, -- seconds until a sidestep may start again
}

-- The fields after `aiming` are optional so callers that predate them still work.
export type Input = {
	sprint: boolean, -- sprint held (or toggled)
	crouchPressed: boolean, -- edge: pressed this step
	divePressed: boolean, -- edge: pressed this step
	jumpPressed: boolean, -- edge: pressed this step
	moving: boolean,
	aiming: boolean,
	diveHeld: boolean?, -- the dive key is down (a dive landing rolls instead of lying flat)
	forward: boolean?, -- moving roughly the way the camera looks
	stepPressed: number?, -- edge: -1 / 1 when A / D was double-tapped this step, else 0 or nil
}

export type Sensors = {
	grounded: boolean,
	speed: number, -- horizontal speed
	fallSpeed: number, -- downward speed, the value just before touching down on a landing step
	vault: string, -- "none" | "mantle": a ledge ahead to grab (scanned only on an airborne jump press)
	blocked: boolean, -- downed, jailed, stunned, seated or dead
	wallSide: number?, -- -1 / 1 a wall to run on at that side, 0 or nil none
	overhead: boolean?, -- Slide only: something within the headroom ray above the root
}

local Movement = {}

Movement.Walk = "Walk"
Movement.Sprint = "Sprint"
Movement.Slide = "Slide"
Movement.Dive = "Dive"
Movement.Prone = "Prone"
Movement.Roll = "Roll"
Movement.Vault = "Vault"
Movement.Crouch = "Crouch"
Movement.WallRun = "WallRun"
Movement.Sidestep = "Sidestep"

-- Letters only, at most 8 each: the MoveState remote's limit.
Movement.names = { "Walk", "Sprint", "Slide", "Dive", "Prone", "Roll", "Vault", "Crouch", "WallRun", "Sidestep" }

function Movement.isValidName(name: string): boolean
	return table.find(Movement.names, name) ~= nil
end

function Movement.newState(): State
	return {
		name = "Walk",
		timer = 0,
		slideCooldown = 0,
		wasGrounded = true,
		standing = false,
		autoStand = false,
		vaultKind = "mantle",
		airTime = 0,
		diveCooldown = 0,
		diveKind = "slide",
		sprintLatch = false,
		wallSide = 0,
		wallRunCooldown = 0,
		stepSide = 0,
		stepCooldown = 0,
	}
end

-- How long a Vault (the ledge climb) lasts.
function Movement.vaultDuration(): number
	return Config.vault.mantleTime
end

-- Slide speed `t` seconds in: from `entry` down to endSpeed over the duration with most of the
-- slow-down early, then endSpeed (a slide kept going under a ceiling).
function Movement.slideSpeed(entry: number, t: number): number
	local c = Config.slide
	local left = 1 - math.clamp(t / c.duration, 0, 1)
	return c.endSpeed + (entry - c.endSpeed) * left ^ c.decelPower
end

-- Sidestep speed `t` seconds in: a straight ease-out to endFraction of the start speed, sized so the
-- whole dash covers `distance`.
function Movement.sidestepSpeed(t: number): number
	local c = Config.sidestep
	local start = 2 * c.distance / (c.duration * (1 + c.endFraction))
	local alpha = math.clamp(t / c.duration, 0, 1)
	return start * (1 - (1 - c.endFraction) * alpha)
end

-- A second tap of the same key within the window. `lastTap` is -math.huge when there was none.
function Movement.isDoubleTap(lastTap: number, now: number): boolean
	return now - lastTap <= Config.sidestep.tapWindow
end

local function go(state: State, to: string, events: { string })
	local from = state.name
	table.insert(events, `exit:{from}`)
	if from == "Slide" then
		state.slideCooldown = Config.slide.cooldown
	elseif from == "Roll" then
		state.diveCooldown = Config.roll.cooldown
	elseif from == "Dive" and to == "Prone" then
		state.diveCooldown = Config.dive.cooldown
	elseif from == "WallRun" then
		state.wallRunCooldown = Config.wallRun.cooldown
	elseif from == "Sidestep" then
		state.stepCooldown = Config.sidestep.cooldown
	end
	state.name = to
	state.timer = 0
	state.standing = false
	state.autoStand = false
	-- Sprint still held from before the crouch must not end it: only a fresh press does.
	state.sprintLatch = to == "Crouch"
	table.insert(events, `enter:{to}`)
end

local function tickCooldowns(state: State, dt: number)
	state.slideCooldown = math.max(0, state.slideCooldown - dt)
	state.diveCooldown = math.max(0, state.diveCooldown - dt)
	state.wallRunCooldown = math.max(0, state.wallRunCooldown - dt)
	state.stepCooldown = math.max(0, state.stepCooldown - dt)
end

-- Staying in Sprint needs no ground, so a sprint-jump keeps its speed.
local function canKeepSprint(input: Input): boolean
	return input.sprint and input.moving and not input.aiming
end

-- Starting Sprint still needs the ground.
local function canStartSprint(input: Input, sensors: Sensors): boolean
	return canKeepSprint(input) and sensors.grounded
end

local function canDive(state: State, input: Input): boolean
	return input.divePressed and state.diveCooldown <= 0
end

-- Walk and Crouch: the dive key rolls only while moving; standing still on the ground it does nothing.
local function canDiveFromFeet(state: State, input: Input, sensors: Sensors): boolean
	return canDive(state, input) and (input.moving or not sensors.grounded)
end

-- The dive key: a roll on the ground, a head-first dive in the air.
local function diveKey(state: State, sensors: Sensors, events: { string })
	if sensors.grounded then
		go(state, "Roll", events)
	else
		state.diveKind = "air"
		go(state, "Dive", events)
	end
end

-- A hard landing while moving rolls (Walk and Sprint).
local function hardLanding(input: Input, sensors: Sensors, landed: boolean): boolean
	return landed and input.moving and sensors.fallSpeed >= Config.roll.fallSpeedForRoll
end

-- The ledge grab: a jump press in the air, long enough after takeoff, with a ledge ahead.
local function canGrab(state: State, input: Input, sensors: Sensors): boolean
	return input.jumpPressed
		and not sensors.grounded
		and sensors.vault ~= "none"
		and state.airTime >= Config.vault.grabAfter
		and state.name ~= "Vault"
		and state.name ~= "WallRun"
end

-- A double-tapped A or D on the ground (Walk, Sprint and Crouch call this).
local function tryStep(state: State, input: Input, sensors: Sensors, events: { string }): boolean
	local side = input.stepPressed or 0
	if side == 0 or not sensors.grounded or state.stepCooldown > 0 then
		return false
	end
	state.stepSide = if side < 0 then -1 else 1
	go(state, "Sidestep", events)
	return true
end

-- Airborne with sprint held, moving forward, beside a wall (Walk and Sprint call this).
local function tryWallRun(state: State, input: Input, sensors: Sensors, events: { string }): boolean
	local side = sensors.wallSide or 0
	if
		side == 0
		or sensors.grounded
		or not canKeepSprint(input)
		or input.forward ~= true
		or state.wallRunCooldown > 0
		or state.airTime < Config.wallRun.minAirTime
	then
		return false
	end
	state.wallSide = if side < 0 then -1 else 1
	go(state, "WallRun", events)
	return true
end

function Movement.step(state: State, input: Input, sensors: Sensors, dt: number): (State, { string })
	local events: { string } = {}
	local landed = sensors.grounded and not state.wasGrounded
	state.wasGrounded = sensors.grounded
	state.airTime = if sensors.grounded then 0 else state.airTime + dt

	if sensors.blocked then
		if state.name ~= "Walk" then
			go(state, "Walk", events)
		end
		tickCooldowns(state, dt)
		return state, events
	end

	state.timer += dt
	tickCooldowns(state, dt)
	local name = state.name

	if canGrab(state, input, sensors) then
		state.vaultKind = sensors.vault
		go(state, "Vault", events)
		return state, events
	end

	if name == "Walk" then
		if hardLanding(input, sensors, landed) then
			go(state, "Roll", events)
		elseif canDiveFromFeet(state, input, sensors) then
			diveKey(state, sensors, events)
		elseif tryStep(state, input, sensors, events) then
			return state, events
		elseif input.crouchPressed and sensors.grounded then
			go(state, "Crouch", events)
		elseif canStartSprint(input, sensors) then
			go(state, "Sprint", events)
		else
			tryWallRun(state, input, sensors, events)
		end
	elseif name == "Crouch" then
		if not input.sprint then
			state.sprintLatch = false
		end
		if canDiveFromFeet(state, input, sensors) then
			diveKey(state, sensors, events)
		elseif not tryStep(state, input, sensors, events) then
			-- Crouch or jump stands up; failing that a fresh sprint press runs; failing that a long fall stands up.
			local stand = input.crouchPressed or input.jumpPressed
			if not stand and not state.sprintLatch and canStartSprint(input, sensors) then
				go(state, "Sprint", events)
			elseif stand or state.airTime > Config.crouch.maxAirTime then
				go(state, "Walk", events)
			end
		end
	elseif name == "Sprint" then
		if hardLanding(input, sensors, landed) then
			go(state, "Roll", events)
		elseif canDive(state, input) then
			diveKey(state, sensors, events)
		elseif tryStep(state, input, sensors, events) then
			return state, events
		elseif
			input.crouchPressed
			and sensors.grounded
			and sensors.speed >= Config.slide.minEntrySpeed
			and state.slideCooldown <= 0
		then
			go(state, "Slide", events)
		elseif input.crouchPressed and sensors.grounded then
			go(state, "Crouch", events)
		elseif tryWallRun(state, input, sensors, events) then
			return state, events
		elseif not canKeepSprint(input) then
			go(state, "Walk", events)
		end
	elseif name == "Slide" then
		if input.jumpPressed then
			state.diveKind = "slide"
			go(state, "Dive", events)
		elseif canDive(state, input) then
			go(state, "Roll", events)
		elseif input.crouchPressed and state.timer >= Config.slide.cancelAfter then
			go(state, "Crouch", events)
		elseif state.timer >= Config.slide.duration then
			-- Never stand up under something: slide on at endSpeed, then crouch if it is still there.
			if sensors.overhead ~= true then
				go(state, "Walk", events)
			elseif state.timer >= Config.slide.maxDuration then
				go(state, "Crouch", events)
			end
		end
	elseif name == "Dive" then
		if sensors.grounded and state.timer >= Config.dive.minAirTime then
			if input.diveHeld == true then
				go(state, "Roll", events)
			elseif state.timer < Config.dive.flopBefore then
				-- Hit the ground almost at once: flops onto its back, then gets up by itself.
				go(state, "Prone", events)
				state.autoStand = true
			else
				-- A real air dive rights itself and lands on its feet.
				go(state, if canKeepSprint(input) then "Sprint" else "Walk", events)
			end
		end
	elseif name == "Prone" then
		-- A dive landing without the key held gets up by itself after landStand.
		local autoUp = state.autoStand and state.timer >= Config.dive.landStand
		if state.standing then
			if state.timer >= Config.prone.standUp then
				go(state, "Walk", events)
			end
		elseif canDive(state, input) then
			go(state, "Roll", events)
		elseif input.crouchPressed or input.jumpPressed or autoUp then
			state.standing = true
			state.timer = 0
			table.insert(events, "standUp")
		end
	elseif name == "Roll" then
		if state.timer >= Config.roll.duration then
			-- Straight into Sprint when it is held: one crossfade, not Roll -> Walk -> Sprint.
			go(state, if canStartSprint(input, sensors) then "Sprint" else "Walk", events)
		end
	elseif name == "Vault" then
		-- A move key held frees the player once the body is over the top; Sprint re-enters next step.
		local early = input.moving and state.timer >= Config.vault.moveAfter
		if state.timer >= Movement.vaultDuration() or early then
			go(state, "Walk", events)
		end
	elseif name == "WallRun" then
		-- Leaving lands in Sprint while it is still held.
		local after = if canKeepSprint(input) then "Sprint" else "Walk"
		local wallGone = sensors.wallSide ~= state.wallSide
		if input.jumpPressed then
			table.insert(events, "wallJump")
			go(state, after, events)
		elseif sensors.grounded or wallGone or input.forward ~= true or state.timer >= Config.wallRun.duration then
			go(state, after, events)
		end
	elseif name == "Sidestep" then
		if canDive(state, input) then
			diveKey(state, sensors, events)
		elseif state.timer >= Config.sidestep.duration then
			go(state, "Walk", events)
		end
	end

	return state, events
end

return Movement
