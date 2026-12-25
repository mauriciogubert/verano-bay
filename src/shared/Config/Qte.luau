--!strict
-- Quick-time events: tuning, and which stages every robbery step is played with (Logic/Qte builds and judges them).
-- A stage spec is { kind, n = { min, max } of its elements, ... }; { kind = "pick", of = { { w, spec }, ... } } rolls
-- one of several with the seed, so repeated loot does not repeat itself.
--   bar    stop the marker in the gold band (n bands, each narrower)
--   rings  press as each ring closes on its target
--   mash   press n times before the time runs out
--   combo  enter a row of directions
--   dial   turn a safe dial to n numbers, alternating direction
--   pins   lockpick: press as each pin meets the shear line
--   wires  cut the wires in the order shown
--   heat   hold to heat up, stay in the green for `need` seconds, never reach the red
--   steady keep a drifting marker in the zone for `need` seconds
-- calm = true: left out while the clerk is held at gunpoint (the register opens faster).

export type StageSpec = {
	kind: string,
	n: { number }?,
	need: number?,
	calm: boolean?,
	of: { { any } }?,
}

-- Loot on the shelf: two or three rings, one time in four a bar.
local LOOT: StageSpec = {
	kind = "pick",
	of = { { 3, { kind = "rings", n = { 2, 3 } } }, { 1, { kind = "bar", n = { 1, 1 } } } },
}

-- Something shut away under glass: grab it, or first get past the cabinet's lock or its alarm.
local CABINET: StageSpec = {
	kind = "pick",
	of = {
		{ 4, { kind = "rings", n = { 2, 3 } } },
		{ 2, { kind = "pins", n = { 2, 2 } } },
		{ 1, { kind = "wires", n = { 3, 3 } } },
		{ 1, { kind = "bar", n = { 1, 1 } } },
	},
}
-- Cash by the armful: rings, or stuffing it in.
local STUFF: StageSpec = {
	kind = "pick",
	of = { { 3, { kind = "rings", n = { 2, 3 } } }, { 1, { kind = "mash", n = { 6, 8 } } } },
}

local Config = {
	-- Seconds either side of the due moment.
	good = 0.22,
	perfect = 0.09,
	barShare = 0.6, -- bars and pins: a sweeping marker is easier to read than a ring, so its band is this much of `good`
	difficultyShrink = 0.06, -- windows lose this much per difficulty level above 1
	windowMul = { 0.5, 2 }, -- the player's QteWindow attribute is kept inside this

	lead = 0.3, -- seconds before the first stage
	gap = 0.3, -- seconds between stages
	read = 0.5, -- seconds a prompt is on screen before its first press can be due

	retrySeconds = 0.6, -- after a failed event
	graceSeconds = 2, -- a result may be this much later than the plan's limit
	moveStuds = 14, -- moving this far, relative to the step, drops the event
	walkStuds = 14, -- an event played on the move (opts.walk): this far from the step itself drops it
	alarmMisses = 3, -- mistakes in a quiet run that set the alarm off (QteForgive adds to it)
	forgetSeconds = 90, -- mistakes on a site nobody has started robbing are forgotten after this
	perfectBonus = 0.1, -- extra cash for an event without a flaw

	drillJamEvery = 15, -- seconds of drilling between jams

	-- Stages per step kind.
	kinds = {
		register = { { kind = "mash", n = { 8, 11 }, calm = true }, { kind = "bar", n = { 1, 1 } } },
		grab = { LOOT },
		case = { CABINET },
		cart = { STUFF },
		watch = { CABINET },
		bullion = { LOOT },
		crate = { { kind = "mash", n = { 5, 7 } }, { kind = "rings", n = { 2, 2 } } },
		cage = { { kind = "rings", n = { 2, 2 } }, { kind = "dial", n = { 1, 1 } } },
		glass = { { kind = "bar", n = { 1, 1 } } },
		kick = { { kind = "bar", n = { 2, 2 } } },
		lockpick = { { kind = "pins", n = { 3, 5 } } },
		safe = { { kind = "dial", n = { 3, 3 } }, { kind = "bar", n = { 1, 1 } } },
		keypad = { { kind = "combo", n = { 4, 6 } }, { kind = "bar", n = { 2, 3 } }, { kind = "combo", n = { 3, 4 } } },
		drill = { { kind = "heat", need = 2.2 } },
		cut = { { kind = "steady", need = 4 } },
		keycard = { { kind = "bar", n = { 1, 1 } }, { kind = "rings", n = { 4, 4 } } },
		fence = { { kind = "wires", n = { 4, 4 } } },
		barrier = { { kind = "mash", n = { 11, 14 } } },
		manifest = { { kind = "combo", n = { 5, 7 } } },
		keys = { { kind = "bar", n = { 1, 1 } }, { kind = "rings", n = { 3, 3 } } },
		car = { { kind = "wires", n = { 4, 4 } }, { kind = "mash", n = { 8, 10 } } },
		hatchA = { { kind = "heat", need = 2.4 } },
		hatchB = { { kind = "heat", need = 2.4 } },
		flare = { { kind = "bar", n = { 1, 1 } } },
		-- Not steps: getting into a parked car and starting it without its key; clearing a jammed drill.
		hotwire = { { kind = "bar", n = { 1, 1 } }, { kind = "wires", n = { 3, 4 } }, { kind = "mash", n = { 6, 8 } } },
		jam = {
			{ kind = "pick", of = { { 2, { kind = "rings", n = { 1, 1 } } }, { 1, { kind = "heat", need = 0.8 } } } },
		},
		-- Breaking out of prison.
		fuse = { { kind = "mash", n = { 8, 10 } }, { kind = "bar", n = { 1, 1 } } },
		crack = { { kind = "rings", n = { 3, 3 } }, { kind = "mash", n = { 9, 12 } } },
		grate = { { kind = "steady", need = 4 } },
		pocket = { { kind = "bar", n = { 1, 1 } }, { kind = "rings", n = { 1, 1 } } },
	} :: { [string]: { StageSpec } },

	-- A robbery's own version of a step.
	robberies = {
		Jewelry = { glass = { { kind = "bar", n = { 2, 2 } } } },
		Exotic = { glass = { { kind = "bar", n = { 2, 2 } } } },
	} :: { [string]: { [string]: { StageSpec } } },

	-- Steps nobody presses a prompt for (another service judges them).
	judgedElsewhere = { deliver = true } :: { [string]: boolean },
}

return Config
