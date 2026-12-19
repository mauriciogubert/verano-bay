--!strict
-- Robbery definitions (GAME_PROMPT 7.7). The map model's Kind attribute picks one.
-- Steps are ProximityPrompts on parts tagged RobberyStep (attribute Step = the step's
-- key), offered in Index order.
--   share  = part of the robbery's random total (corner stores); cash = a fixed payout.
--   after  = offered once every step of at least one of these kinds is done.
--   group  = once one step of a group is done the rest of the group closes (two ways in).
--   gate   = offered only once the run's flag is set ("hack": the bank keypad hack,
--            "vault": the vault door is drilled open).
--   alarm  = seconds until this step sets the alarm off (0 = now; nil = silent). Once
--            the alarm is on, every step adds the robbery's Heat to its robber.
--   vanish = the part disappears when its step is done.
-- Scheduled robberies (opensEvery) are CLOSED between openings; the first opens
-- firstOpen s after the server starts.

export type Step = {
	kind: string,
	label: string,
	hold: number,
	share: number?,
	cash: number?,
	after: { string }?,
	group: string?,
	gate: string?,
	alarm: number?,
	vanish: boolean?,
}
export type Robbery = {
	label: string,
	heat: string, -- crime kind passed to HeatService when the alarm goes off
	cooldown: number, -- seconds, always-open robberies only
	opensEvery: number?, -- seconds between openings (scheduled robberies)
	openFor: number?, -- seconds a scheduled robbery stays open
	firstOpen: number?,
	timeLimit: number, -- seconds from the first step
	payout: { number }, -- min, max total (share steps)
	xp: number,
	stepDistance: number,
	steps: { [string]: Step },
}

local Robberies: { [string]: Robbery } = {
	CornerStore = {
		label = "Corner store",
		heat = "CornerStore",
		cooldown = 240,
		timeLimit = 120,
		payout = { 600, 1100 },
		xp = 100,
		stepDistance = 10,
		steps = {
			register = { kind = "register", label = "Rob register", hold = 6, share = 0.4, alarm = 0 },
			grab = {
				kind = "grab",
				label = "Grab cash",
				hold = 2,
				share = 0.2,
				after = { "register" },
				alarm = 0,
				vanish = true,
			},
		},
	},
	Jewelry = {
		label = "Jewelers",
		heat = "Jewelry",
		cooldown = 0,
		opensEvery = 720,
		openFor = 480,
		firstOpen = 60,
		timeLimit = 300,
		payout = { 0, 0 },
		xp = 400,
		stepDistance = 9,
		steps = {
			glass = { kind = "glass", label = "Smash glass", hold = 1, group = "entry", alarm = 0, vanish = true },
			lockpick = { kind = "lockpick", label = "Pick lock", hold = 8, group = "entry", alarm = 20, vanish = true },
			case = {
				kind = "case",
				label = "Grab jewels",
				hold = 1.5,
				cash = 500,
				after = { "glass", "lockpick" },
				vanish = true,
			},
			safe = { kind = "safe", label = "Crack safe", hold = 10, cash = 3000, after = { "glass", "lockpick" } },
		},
	},
	Bank = {
		label = "Bank",
		heat = "Bank",
		cooldown = 0,
		opensEvery = 1200,
		openFor = 600,
		firstOpen = 60,
		timeLimit = 420,
		payout = { 0, 0 },
		xp = 800,
		stepDistance = 9,
		steps = {
			keypad = { kind = "keypad", label = "Hack keypad", hold = 0.5 },
			drill = { kind = "drill", label = "Set drill", hold = 2, gate = "hack", alarm = 0 },
			cart = { kind = "cart", label = "Grab cash", hold = 2, cash = 1000, gate = "vault", vanish = true },
		},
	},
}

-- The bank keypad hack: the server's marker runs a triangle wave over [0, 1].
local Hack = {
	period = 1.6,
	zone = { 0.42, 0.58 },
	slack = 0.06, -- latency allowance either side of the zone
	hitsNeeded = 3,
	lockSeconds = 10,
}

-- Marker position at `t` seconds into the hack.
function Hack.marker(t: number): number
	local phase = (t / Hack.period) % 1
	return if phase < 0.5 then phase * 2 else 2 - phase * 2
end

function Hack.isHit(t: number): boolean
	local m = Hack.marker(t)
	return m >= Hack.zone[1] - Hack.slack and m <= Hack.zone[2] + Hack.slack
end

-- Even crew split: everyone gets floor(cash / n); the robber also gets the remainder.
function Hack.split(cash: number, n: number): (number, number)
	n = math.max(1, n)
	local each = cash // n
	return each, each + (cash - each * n)
end

return {
	defs = Robberies,
	Hack = Hack,
	DRILL_SECONDS = 60,
	DRILL_RANGE = 40,
	LASER_PERIOD = 6, -- seconds per turn of the jewelers' laser grid
	LASER_DAMAGE = 10,
}
