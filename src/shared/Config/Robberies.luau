--!strict
-- Robbery definitions (GAME_PROMPT 7.7). The map model's Kind attribute picks one.
-- Steps are ProximityPrompts on parts tagged RobberyStep (attribute Step = the step's
-- key), offered in Index order.
--   share  = part of the robbery's random total (corner stores); cash = a fixed payout.
--   after  = offered once every step of at least one of these kinds is done.
--   group  = once one step of a group is done the rest of the group closes (two ways in).
--   gate   = offered only once the run's flag is set ("vault": the vault door is drilled open).
--   alarm  = seconds until this step sets the alarm off (0 = now; nil = silent). Once
--            the alarm is on, every step adds the robbery's Heat to its robber.
--   vanish = the part disappears when its step is done.
--   alt    = uses the second button: only one prompt per button shows at a time.
-- Scheduled robberies (opensEvery) are CLOSED between openings; the first opens
-- firstOpen s after the server starts.

export type Step = {
	kind: string,
	label: string,
	hold: number, -- the prompt; the work itself is a quick-time event (Config/Qte)
	share: number?,
	cash: number?,
	after: { string }?,
	group: string?,
	gate: string?,
	alarm: number?,
	vanish: boolean?,
	alt: boolean?, -- on the second button (F / Y), for a choice right beside another step
	flag: string?, -- set on the run when the step is done (opens gates and parts with OpensOn = flag)
	tip: string?, -- told to the robber when the step is done
}
export type Robbery = {
	label: string,
	heat: string, -- crime kind passed to HeatService when the alarm goes off
	difficulty: number, -- 1 to 5: tightens the quick-time events, shown on the contract board
	cooldown: number, -- seconds, always-open robberies only
	opensEvery: number?, -- seconds between openings (scheduled robberies)
	openFor: number?, -- seconds a scheduled robbery stays open
	firstOpen: number?,
	timeLimit: number, -- seconds from the first step
	payout: { number }, -- min, max total: of the share steps, or of a delivery another service judges
	stepDistance: number,
	roam: boolean?, -- the job leaves its site: robbers may go anywhere without ending it
	ride: string?, -- map blip kind of the bikes it is reached with: a marked job leads to one first, then to the job
	steps: { [string]: Step },
}

local PROMPT = 0.2 -- seconds every step's key is held before its quick-time event starts

local Robberies: { [string]: Robbery } = {
	CornerStore = {
		label = "Corner store",
		heat = "CornerStore",
		difficulty = 1,
		cooldown = 240,
		timeLimit = 120,
		payout = { 600, 1100 },
		stepDistance = 10,
		steps = {
			register = { kind = "register", label = "Rob register", hold = PROMPT, share = 0.4, alarm = 0 },
			grab = {
				kind = "grab",
				label = "Grab cash",
				hold = PROMPT,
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
		difficulty = 2,
		cooldown = 0,
		opensEvery = 720,
		openFor = 480,
		firstOpen = 60,
		timeLimit = 300,
		payout = { 0, 0 },
		stepDistance = 9,
		steps = {
			glass = { kind = "glass", label = "Smash glass", hold = PROMPT, group = "entry", alarm = 0, vanish = true },
			lockpick = {
				kind = "lockpick",
				label = "Pick lock",
				hold = PROMPT,
				group = "entry",
				alarm = 20,
				vanish = true,
			},
			case = {
				kind = "case",
				label = "Grab jewels",
				hold = PROMPT,
				cash = 500,
				after = { "glass", "lockpick" },
				vanish = true,
			},
			safe = { kind = "safe", label = "Crack safe", hold = PROMPT, cash = 3000, after = { "glass", "lockpick" } },
		},
	},
	Bank = {
		label = "Bank",
		heat = "Bank",
		difficulty = 4,
		cooldown = 0,
		opensEvery = 1200,
		openFor = 600,
		firstOpen = 60,
		timeLimit = 420,
		payout = { 0, 0 },
		stepDistance = 9,
		steps = {
			keypad = {
				kind = "keypad",
				label = "Hack keypad",
				hold = PROMPT,
				flag = "hack",
				tip = "Keypad hacked. Set the drill!",
			},
			drill = { kind = "drill", label = "Set drill", hold = PROMPT, gate = "hack", alarm = 0 },
			cart = { kind = "cart", label = "Grab cash", hold = PROMPT, cash = 1000, gate = "vault", vanish = true },
		},
	},
	-- Halcyon Tower: rappel from the roof, cut the window (quiet) or kick it in (loud), empty the watch cabinets,
	-- then crack the collector's safe.
	Watches = {
		label = "Halcyon collection",
		heat = "Watches",
		difficulty = 3,
		cooldown = 0,
		opensEvery = 900,
		openFor = 600,
		firstOpen = 60,
		timeLimit = 360,
		payout = { 0, 0 },
		stepDistance = 9,
		steps = {
			cut = { kind = "cut", label = "Cut the glass", hold = PROMPT, group = "entry", alarm = 45, vanish = true },
			kick = {
				kind = "kick",
				label = "Kick the window in",
				hold = PROMPT,
				group = "entry",
				alarm = 0,
				vanish = true,
				alt = true,
			},
			watch = {
				kind = "watch",
				label = "Take watch",
				hold = PROMPT,
				cash = 600,
				after = { "cut", "kick" },
				vanish = true,
			},
			safe = {
				kind = "safe",
				label = "Crack safe",
				hold = PROMPT,
				cash = 5000,
				after = { "cut", "kick" },
				alarm = 10,
			},
		},
	},
	-- Golden Tern Casino: lift the manager's keycard, hack the vault door, dance round the lasers, empty the count
	-- room. The cashier's cage is there for a loud smash and grab.
	Casino = {
		label = "Casino",
		heat = "Casino",
		difficulty = 4,
		cooldown = 0,
		opensEvery = 1200,
		openFor = 600,
		firstOpen = 180,
		timeLimit = 420,
		payout = { 0, 0 },
		stepDistance = 9,
		steps = {
			keycard = {
				kind = "keycard",
				label = "Take keycard",
				hold = PROMPT,
				flag = "card",
				vanish = true,
				tip = "Keycard taken. Hack the vault door.",
			},
			cage = { kind = "cage", label = "Grab chips", hold = PROMPT, cash = 400, alarm = 0, vanish = true },
			keypad = {
				kind = "keypad",
				label = "Hack vault door",
				hold = PROMPT,
				gate = "card",
				flag = "hack",
				tip = "Keypad hacked. The door is open!",
			},
			cart = {
				kind = "cart",
				label = "Grab cash",
				hold = PROMPT,
				cash = 1100,
				gate = "hack",
				alarm = 8,
				vanish = true,
			},
		},
	},
	-- Pelican Field: cut the fence or lift the barrier, pull the manifest in the hangar, unload the cargo plane.
	Airport = {
		label = "Air cargo",
		heat = "Airport",
		difficulty = 3,
		cooldown = 0,
		opensEvery = 1200,
		openFor = 600,
		firstOpen = 300,
		timeLimit = 420,
		payout = { 0, 0 },
		stepDistance = 10,
		steps = {
			fence = {
				kind = "fence",
				label = "Cut fence",
				hold = PROMPT,
				group = "entry",
				alarm = 90,
				vanish = true,
				tip = "Find the manifest in the hangar office.",
			},
			barrier = {
				kind = "barrier",
				label = "Lift barrier",
				hold = PROMPT,
				group = "entry",
				alarm = 0,
				vanish = true,
				tip = "Find the manifest in the hangar office.",
			},
			manifest = {
				kind = "manifest",
				label = "Pull manifest",
				hold = PROMPT,
				after = { "fence", "barrier" },
				flag = "manifest",
				tip = "The gold is in the plane's hold.",
			},
			crate = {
				kind = "crate",
				label = "Grab gold",
				hold = PROMPT,
				cash = 1300,
				gate = "manifest",
				alarm = 0,
				vanish = true,
			},
		},
	},
	-- Corso Marina: get in, open the key cabinet (it raises the shutter), take the car, and drive it to the garage.
	-- ExoticService hands over the real car and judges the delivery.
	Exotic = {
		label = "Exotic cars",
		heat = "Exotic",
		difficulty = 3,
		cooldown = 0,
		opensEvery = 900,
		openFor = 480,
		firstOpen = 120,
		timeLimit = 420,
		payout = { 3000, 9000 }, -- by the condition the car is delivered in
		stepDistance = 11,
		roam = true,
		steps = {
			glass = { kind = "glass", label = "Smash glass", hold = PROMPT, group = "entry", alarm = 0, vanish = true },
			lockpick = {
				kind = "lockpick",
				label = "Pick lock",
				hold = PROMPT,
				group = "entry",
				alarm = 40,
				vanish = true,
			},
			keys = {
				kind = "keys",
				label = "Crack key cabinet",
				hold = PROMPT,
				after = { "glass", "lockpick" },
				flag = "keys",
				tip = "Shutter's up. Take the car!",
			},
			car = {
				kind = "car",
				label = "Steal Lambardi Aventor",
				hold = PROMPT,
				gate = "keys",
				alarm = 0,
				flag = "car",
				tip = "Take it to Night Heron. Don't dent it!",
			},
			deliver = { kind = "deliver", label = "Deliver", hold = PROMPT, gate = "never" },
		},
	},
	-- South Shore freight: jump a motorcycle on to the moving train, cut into the vault car, load up, and signal the
	-- helicopter. TrainService runs the train, the bikes and the extraction.
	Train = {
		label = "Freight train",
		heat = "Train",
		ride = "bike",
		difficulty = 5,
		cooldown = 0,
		opensEvery = 1080,
		openFor = 600,
		firstOpen = 60,
		timeLimit = 420,
		payout = { 0, 0 },
		stepDistance = 10,
		steps = {
			hatchA = {
				kind = "hatchA",
				label = "Cut hatch",
				hold = PROMPT,
				group = "hatch",
				alarm = 15,
				vanish = true,
				flag = "hatch",
			},
			hatchB = {
				kind = "hatchB",
				label = "Cut hatch",
				hold = PROMPT,
				group = "hatch",
				alarm = 15,
				vanish = true,
				flag = "hatch",
			},
			bullion = {
				kind = "bullion",
				label = "Grab bullion",
				hold = PROMPT,
				cash = 1500,
				gate = "hatch",
				vanish = true,
			},
			flare = {
				kind = "flare",
				label = "Signal helicopter",
				hold = PROMPT,
				gate = "hatch",
				alarm = 0,
				tip = "Bird's inbound. Grab the ladder!",
			},
		},
	},
}

-- Even crew split: everyone gets floor(cash / n); the robber also gets the remainder.
local function split(cash: number, n: number): (number, number)
	n = math.max(1, n)
	local each = cash // n
	return each, each + (cash - each * n)
end

return {
	defs = Robberies,
	split = split,
	DRILL_SECONDS = 60,
	DRILL_RANGE = 40,
	LASER_PERIOD = 6, -- seconds per turn of the jewelers' laser grid
	LASER_DAMAGE = 10,
}
