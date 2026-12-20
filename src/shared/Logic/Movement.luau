--!strict
-- Pure movement state machine (combat-movement plan, group A). No Roblox calls, so Lune
-- can test it. step() mutates the state table it is given and returns it with the events
-- of this step: "exit:<State>", "enter:<State>" and "standUp" (Prone began to stand).
-- Timers live inside the state.

local Config = require("../Config/Movement")

export type State = {
	name: string,
	timer: number, -- seconds in the current state (in Prone: seconds since standing began)
	slideCooldown: number, -- seconds until a slide may start again
	wasGrounded: boolean, -- grounded at the previous step: the landing edge
	standing: boolean, -- Prone only: the stand-up timer is running
	vaultKind: string, -- Vault only: "vault" | "mantle"
	vaultHeight: number, -- Vault only: height of the obstacle the scan found
	airTime: number, -- seconds since the last grounded step (Crouch ends after too long in the air)
	diveCooldown: number, -- seconds until a dive or roll key press works again
	diveKind: string, -- Dive only: "slide" (slide + jump) | "air" (dive key in the air)
	sprintLatch: boolean, -- Crouch only: sprint has been held since the crouch began, so it does not end it
}

export type Input = {
	sprint: boolean, -- sprint held (or toggled)
	crouchPressed: boolean, -- edge: pressed this step
	divePressed: boolean, -- edge: pressed this step
	jumpPressed: boolean, -- edge: pressed this step
	moving: boolean,
	aiming: boolean,
}

export type Sensors = {
	grounded: boolean,
	speed: number, -- horizontal speed
	fallSpeed: number, -- downward speed, the value just before touching down on a landing step
	vault: string, -- "none" | "vault" | "mantle"
	vaultHeight: number, -- height of the obstacle behind `vault` (0 when none)
	blocked: boolean, -- downed, jailed, stunned, seated or dead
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

Movement.names = { "Walk", "Sprint", "Slide", "Dive", "Prone", "Roll", "Vault", "Crouch" }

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
		vaultKind = "vault",
		vaultHeight = 0,
		airTime = 0,
		diveCooldown = 0,
		diveKind = "slide",
		sprintLatch = false,
	}
end

-- How long the current Vault lasts. A mantle takes longer the higher the ledge.
function Movement.vaultDuration(state: State): number
	local v = Config.vault
	if state.vaultKind == "mantle" then
		return v.mantleTime + v.mantleTimePerStud * math.max(0, state.vaultHeight - v.mantleBaseHeight)
	end
	return v.vaultTime
end

local function go(state: State, to: string, events: { string })
	local from = state.name
	table.insert(events, `exit:{from}`)
	if from == "Slide" then
		state.slideCooldown = Config.slide.cooldown
	elseif from == "Roll" or (from == "Dive" and to == "Prone") then
		state.diveCooldown = Config.roll.cooldown
	end
	state.name = to
	state.timer = 0
	state.standing = false
	-- Sprint still held from before the crouch must not end it: only a fresh press does.
	state.sprintLatch = to == "Crouch"
	table.insert(events, `enter:{to}`)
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

-- The dive key: a roll on the ground, a head-first dive in the air.
local function diveKey(state: State, sensors: Sensors, events: { string })
	if sensors.grounded then
		go(state, "Roll", events)
	else
		state.diveKind = "air"
		go(state, "Dive", events)
	end
end

-- Transitions shared by Walk and Sprint. Returns true when it moved to another state.
local function fromGround(state: State, input: Input, sensors: Sensors, landed: boolean, events: { string }): boolean
	if landed and input.moving and sensors.fallSpeed >= Config.roll.fallSpeedForRoll then
		go(state, "Roll", events)
		return true
	end
	if input.jumpPressed and sensors.grounded and sensors.vault ~= "none" then
		state.vaultKind = sensors.vault
		state.vaultHeight = sensors.vaultHeight
		go(state, "Vault", events)
		return true
	end
	return false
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
		state.slideCooldown = math.max(0, state.slideCooldown - dt)
		state.diveCooldown = math.max(0, state.diveCooldown - dt)
		return state, events
	end

	state.timer += dt
	state.slideCooldown = math.max(0, state.slideCooldown - dt)
	state.diveCooldown = math.max(0, state.diveCooldown - dt)
	local name = state.name

	if name == "Walk" then
		if fromGround(state, input, sensors, landed, events) then
			return state, events
		end
		if canDive(state, input) then
			diveKey(state, sensors, events)
		elseif input.crouchPressed and sensors.grounded then
			go(state, "Crouch", events)
		elseif canStartSprint(input, sensors) then
			go(state, "Sprint", events)
		end
	elseif name == "Crouch" then
		if not input.sprint then
			state.sprintLatch = false
		end
		if canDive(state, input) then
			diveKey(state, sensors, events)
		else
			-- Crouch or jump stands up; failing that a fresh sprint press runs; failing that a long fall stands up.
			local stand = input.crouchPressed or input.jumpPressed
			if not stand and not state.sprintLatch and canStartSprint(input, sensors) then
				go(state, "Sprint", events)
			elseif stand or state.airTime > Config.crouch.maxAirTime then
				go(state, "Walk", events)
			end
		end
	elseif name == "Sprint" then
		if fromGround(state, input, sensors, landed, events) then
			return state, events
		end
		if canDive(state, input) then
			diveKey(state, sensors, events)
		elseif
			input.crouchPressed
			and sensors.grounded
			and sensors.speed >= Config.slide.minEntrySpeed
			and state.slideCooldown <= 0
		then
			go(state, "Slide", events)
		elseif input.crouchPressed and sensors.grounded then
			go(state, "Crouch", events)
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
			go(state, "Walk", events)
		end
	elseif name == "Dive" then
		if sensors.grounded and state.timer >= Config.dive.minAirTime then
			go(state, if input.moving then "Roll" else "Prone", events)
		end
	elseif name == "Prone" then
		if state.standing then
			if state.timer >= Config.prone.standUp then
				go(state, "Walk", events)
			end
		elseif canDive(state, input) then
			go(state, "Roll", events)
		elseif input.crouchPressed or input.jumpPressed then
			state.standing = true
			state.timer = 0
			table.insert(events, "standUp")
		end
	elseif name == "Roll" then
		if state.timer >= Config.roll.duration then
			go(state, "Walk", events)
		end
	elseif name == "Vault" then
		if state.timer >= Movement.vaultDuration(state) then
			go(state, "Walk", events)
		end
	end

	return state, events
end

return Movement
