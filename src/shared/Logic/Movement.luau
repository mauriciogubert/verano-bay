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
}

export type Input = {
	sprint: boolean, -- sprint held (or toggled)
	crouchPressed: boolean, -- edge: pressed this step
	jumpPressed: boolean, -- edge: pressed this step
	moving: boolean,
	aiming: boolean,
}

export type Sensors = {
	grounded: boolean,
	speed: number, -- horizontal speed
	fallSpeed: number, -- downward speed, the value just before touching down on a landing step
	vault: string, -- "none" | "vault" | "mantle"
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

Movement.names = { "Walk", "Sprint", "Slide", "Dive", "Prone", "Roll", "Vault" }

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
	}
end

-- How long the current Vault lasts.
function Movement.vaultDuration(state: State): number
	return if state.vaultKind == "mantle" then Config.vault.mantleTime else Config.vault.vaultTime
end

local function go(state: State, to: string, events: { string })
	local from = state.name
	table.insert(events, `exit:{from}`)
	if from == "Slide" then
		state.slideCooldown = Config.slide.cooldown
	end
	state.name = to
	state.timer = 0
	state.standing = false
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

-- Transitions shared by Walk and Sprint. Returns true when it moved to another state.
local function fromGround(state: State, input: Input, sensors: Sensors, landed: boolean, events: { string }): boolean
	if landed and input.moving and sensors.fallSpeed >= Config.roll.fallSpeedForRoll then
		go(state, "Roll", events)
		return true
	end
	if input.jumpPressed and sensors.grounded and sensors.vault ~= "none" then
		state.vaultKind = sensors.vault
		go(state, "Vault", events)
		return true
	end
	return false
end

function Movement.step(state: State, input: Input, sensors: Sensors, dt: number): (State, { string })
	local events: { string } = {}
	local landed = sensors.grounded and not state.wasGrounded
	state.wasGrounded = sensors.grounded

	if sensors.blocked then
		if state.name ~= "Walk" then
			go(state, "Walk", events)
		end
		state.slideCooldown = math.max(0, state.slideCooldown - dt)
		return state, events
	end

	state.timer += dt
	state.slideCooldown = math.max(0, state.slideCooldown - dt)
	local name = state.name

	if name == "Walk" then
		if fromGround(state, input, sensors, landed, events) then
			return state, events
		end
		if input.crouchPressed and sensors.grounded then
			go(state, "Prone", events)
		elseif canStartSprint(input, sensors) then
			go(state, "Sprint", events)
		end
	elseif name == "Sprint" then
		if fromGround(state, input, sensors, landed, events) then
			return state, events
		end
		if input.crouchPressed and sensors.speed >= Config.slide.minEntrySpeed and state.slideCooldown <= 0 then
			go(state, "Slide", events)
		elseif not canKeepSprint(input) then
			go(state, "Walk", events)
		end
	elseif name == "Slide" then
		if input.jumpPressed then
			go(state, "Dive", events)
		elseif state.timer >= Config.slide.duration then
			go(state, "Walk", events)
		end
	elseif name == "Dive" then
		if sensors.grounded and state.timer >= Config.dive.minAirTime then
			go(state, if input.sprint and input.moving then "Roll" else "Prone", events)
		end
	elseif name == "Prone" then
		if state.standing then
			if state.timer >= Config.prone.standUp then
				go(state, "Walk", events)
			end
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
