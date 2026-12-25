--!strict
-- What a heist says: the objective card, the handler's subtitles and the names of the things worth a closer look.
-- Robbery kinds as in Config/Robberies.
--   objectives: in order; the first one with an open step is the current one. `extra` ones have no step of their own.
--   lines: events are approach, first (first step done), alarm, last (one item left), police, escaped, busted.
--   items: shown turning in the hand after the step, a new one each time. `every`: shown on each such step,
--     otherwise only on the first of a run.

export type Objective = { id: string, steps: { string }, title: string, hint: string }
export type Item = { title: string, sub: string }
export type Showcase = { shape: string, every: boolean?, list: { Item } }

local HeistLines = {
	handler = "ANONYMOUS",

	extra = {
		drilling = { title = "Hold the lobby", hint = "Stay near the drill until it is through." },
		jammed = { title = "The drill is jammed", hint = "Get back to the vault door and free the bit." },
		deliver = { title = "Deliver the car", hint = "Drive it to Night Heron Garage. Dents cost money." },
		escape = { title = "Get away", hint = "Lose the police, then bank the bag at a safehouse." },
	} :: { [string]: { title: string, hint: string } },

	objectives = {
		CornerStore = {
			{
				id = "register",
				steps = { "register" },
				title = "Empty the register",
				hint = "A gun on the clerk makes it quicker.",
			},
			{
				id = "shelves",
				steps = { "grab" },
				title = "Grab the cash",
				hint = "Three piles around the shop floor.",
			},
		},
		Jewelry = {
			{
				id = "entry",
				steps = { "glass", "lockpick" },
				title = "Get inside",
				hint = "Smash the front, or pick the back door and stay quiet.",
			},
			{ id = "cases", steps = { "case" }, title = "Clear the cases", hint = "Take what the bag holds." },
			{ id = "safe", steps = { "safe" }, title = "Crack the safe", hint = "Back room, past the turning lasers." },
		},
		Bank = {
			{ id = "keypad", steps = { "keypad" }, title = "Hack the keypad", hint = "Beside the vault door." },
			{
				id = "drill",
				steps = { "drill" },
				title = "Set the drill",
				hint = "It goes on the vault door. It is loud.",
			},
			{
				id = "carts",
				steps = { "cart" },
				title = "Load the cash",
				hint = "Twenty carts in the vault. Take what the bag holds.",
			},
		},
		Watches = {
			{
				id = "entry",
				steps = { "cut", "kick" },
				title = "Open a window",
				hint = "Rappel from the roof. Cut it quietly or kick it in.",
			},
			{
				id = "cabinets",
				steps = { "watch" },
				title = "Empty the cabinets",
				hint = "Twelve watches along the two walls.",
			},
			{ id = "safe", steps = { "safe" }, title = "Crack the collector's safe", hint = "Far end of the floor." },
		},
		Casino = {
			{
				id = "card",
				steps = { "keycard" },
				title = "Lift the keycard",
				hint = "The manager's office, behind the guard.",
			},
			{
				id = "vault",
				steps = { "keypad" },
				title = "Hack the vault door",
				hint = "The keypad needs the card first.",
			},
			{
				id = "count",
				steps = { "cart" },
				title = "Empty the count room",
				hint = "Mind the lasers between the tables.",
			},
			{
				id = "cage",
				steps = { "cage" },
				title = "Clear the cashier's cage",
				hint = "Five trays of chips. It trips the alarm.",
			},
		},
		Airport = {
			{
				id = "entry",
				steps = { "fence", "barrier" },
				title = "Get on the field",
				hint = "Cut the west fence, or lift the gate and be seen.",
			},
			{ id = "manifest", steps = { "manifest" }, title = "Pull the manifest", hint = "The hangar office." },
			{ id = "hold", steps = { "crate" }, title = "Unload the gold", hint = "Six crates in the plane's hold." },
		},
		Exotic = {
			{
				id = "entry",
				steps = { "glass", "lockpick" },
				title = "Get into the showroom",
				hint = "Smash the glass, or pick the side door.",
			},
			{
				id = "keys",
				steps = { "keys" },
				title = "Open the key cabinet",
				hint = "The office at the back. It lifts the shutter.",
			},
			{ id = "car", steps = { "car" }, title = "Take the Lambardi Aventor", hint = "Centre of the showroom." },
		},
		Train = {
			{
				id = "hatch",
				steps = { "hatchA", "hatchB" },
				title = "Cut into the vault car",
				hint = "Board from a ramp bike. Either hatch will do.",
			},
			{ id = "bullion", steps = { "bullion" }, title = "Grab the bullion", hint = "Six stacks inside." },
			{
				id = "flare",
				steps = { "flare" },
				title = "Signal the helicopter",
				hint = "The flare box on the flat car.",
			},
		},
	} :: { [string]: { Objective } },

	lines = {
		CornerStore = {
			approach = { "One clerk, one camera. Do not overthink it.", "Small shop, small till. Good warm-up." },
			first = { "Till's open. Piles are still on the floor.", "Nice. Now the rest of it." },
			alarm = { "There goes the bell. Two minutes, tops.", "He hit the button. Keep your hands moving." },
			last = { "One pile left. Then the door.", "Last of it. Do not stop for snacks." },
			police = { "Car outside. Back way if you can.", "That siren is for you." },
			escaped = { "Clean enough. Go bank it.", "They gave up. I would too, over a till." },
			busted = { "Over a corner shop. I will tell nobody.", "They got you by the crisps, didn't they." },
		},
		Jewelry = {
			approach = {
				"Marisol shuts her eyes for eight minutes. Use them.",
				"Front is glass, back is a lock. Your pick.",
			},
			first = { "You're in. Mind the light show in the back.", "Good. Cases first, safe if you feel lucky." },
			alarm = { "Every phone on the street just rang.", "Alarm. Take the good ones and leave the rest." },
			last = { "One left. It is always the shiny one.", "Last piece. Walk, do not run. Actually, run." },
			police = { "Blue lights on the corner. Wrap it up.", "They brought friends. Out, now." },
			escaped = { "I can hear the bag rattling from here.", "Lost them. Do not wear any of it." },
			busted = { "Diamonds are for ever. So is this sentence.", "They want the stones back. Funny, that." },
		},
		Bank = {
			approach = {
				"Quiet lobby, loud vault. Start with the keypad.",
				"Guards change at the hour. We are not waiting.",
			},
			first = { "First lock's done. It gets noisier.", "Good hands. Now the heavy part." },
			alarm = {
				"That's the silent alarm. It is not very silent.",
				"They know. The drill does not care, so neither do you.",
			},
			last = { "One cart left. Greedy, but I respect it.", "Last cart. My back hurts just listening." },
			police = { "They are at the doors. Pick a side exit.", "Units outside. Vault's a bad place to be." },
			escaped = { "You robbed a bank. Go somewhere boring.", "Clear. Bank it. Not at that bank." },
			busted = { "So close I had picked a boat.", "Say nothing. You are good at the other thing." },
		},
		Watches = {
			approach = {
				"Forty floors up. Do not look at the street.",
				"Rope first, window second. That order matters.",
			},
			first = { "You're inside. Shoes off, figuratively.", "Nice entry. The cabinets are on both walls." },
			alarm = { "Tower security is awake. All of it.", "Time's up on quiet. Speed will have to do." },
			last = { "One more. He won't miss it. He will, though.", "Last cabinet. Then find a way down." },
			police = { "They are taking the lift. You should not.", "Lobby's full of uniforms. Think sideways." },
			escaped = { "Do you have the time? You have all of it.", "Down and gone. Lovely work." },
			busted = { "Time served. Sorry. I had to.", "They will want to know what time you left." },
		},
		Casino = {
			approach = { "House always wins. Not tonight.", "Keycard's in the office. Smile for nobody." },
			first = { "That's a start. Keep your face on.", "Good. Nobody looked up from the tables." },
			alarm = { "Every pit boss just turned round.", "Alarm. The tables are closed, and so is the front." },
			last = { "One left on the floor. Cash out.", "Last one. Quit while you're ahead." },
			police = { "Police at the fountain. Mind the fountain.", "Uniforms at the door. Fold and leave." },
			escaped = { "Jackpot. Now act broke.", "They lost you. Best odds all night." },
			busted = { "Bad beat.", "The house got its money back. And you." },
		},
		Airport = {
			approach = {
				"Night freight. Two fences, five guards, one plane.",
				"Cut or crash the gate. The gate is faster.",
			},
			first = { "You are on the field. Find the paperwork.", "Good. Keep off the runway lights." },
			alarm = { "Tower called it in. Clock's running.", "They stopped the traffic for you. Flattering." },
			last = { "One crate left. Lift with your knees.", "Last crate. The plane will fly lighter." },
			police = { "Cruisers on the service road.", "They are closing the field. Leave the field." },
			escaped = { "No luggage fees. Beautiful.", "Clear skies. Bank it." },
			busted = { "Flight cancelled.", "They have you down as oversize baggage." },
		},
		Exotic = {
			approach = { "One car, one buyer. Do not test the horn.", "Showroom's shut. The Vento isn't bolted down." },
			first = { "In. The key cabinet is in the office.", "Good. Do not touch the red one. It is a rental." },
			alarm = { "Shop alarm. The car is faster than they are.", "They heard that in the next street." },
			last = { "That's the car. Night Heron, and gently.", "She's yours for ten minutes. No dents." },
			police = { "Cruiser behind you. Use the gears.", "They want a race. Do not give them the paint." },
			escaped = { "The buyer sends his compliments.", "Not a siren in earshot. Very nice." },
			busted = { "The buyer just hung up.", "You had the fastest car in town. Think about that." },
		},
		Train = {
			approach = { "She does not stop. You will have to jump.", "Match her speed, then trust the ramp." },
			first = { "Hatch is open. Watch your step, both of them.", "You're in the vault car. Good balance." },
			alarm = { "Driver's on the radio. Bird's ready when you are.", "They know. Load up and light the flare." },
			last = { "One stack left. My pilot is getting bored.", "Last of the gold. Get to the flat car." },
			police = { "Cars along the line. Stay low.", "They are pacing the train. Do not wave." },
			escaped = { "Best seat I ever sold.", "Set down, no tail. Go bank it." },
			busted = { "End of the line. I am so sorry.", "Mind the gap between you and the money." },
		},
	} :: { [string]: { [string]: { string } } },

	items = {
		CornerStore = {},
		Jewelry = {
			case = {
				shape = "necklace",
				list = {
					{ title = "Marisol Tide", sub = "White gold, eleven stones" },
					{ title = "Lagoon Drop", sub = "Sea sapphire on silver" },
					{ title = "Harbour Light", sub = "Yellow diamond collar" },
				},
			},
			safe = {
				shape = "gem",
				every = true,
				list = { { title = "The Verano Star", sub = "Uncut, uninsured, unbelievable" } },
			},
		},
		Bank = {
			cart = {
				shape = "cash",
				list = {
					{ title = "Vault Cash", sub = "Banded, unmarked, still warm" },
					{ title = "Payroll", sub = "Somebody's Friday" },
				},
			},
		},
		Watches = {
			watch = {
				shape = "watch",
				list = {
					{ title = "Halcyon No. 7", sub = "Hand wound, rose gold" },
					{ title = "Meridian Tourer", sub = "Two time zones, one owner" },
					{ title = "Aldmoor Diver", sub = "Good to 300 metres" },
				},
			},
			safe = {
				shape = "watch",
				every = true,
				list = { { title = "Halcyon Prototype", sub = "Only one was ever made" } },
			},
		},
		Casino = {
			cage = { shape = "chips", list = { { title = "House Chips", sub = "Golden Tern, high table" } } },
			cart = { shape = "cash", list = { { title = "Count Room Cash", sub = "Tonight's losses. Theirs" } } },
		},
		Airport = {
			crate = {
				shape = "bar",
				list = {
					{ title = "Pelican Gold", sub = "Twelve kilos, no paperwork" },
					{ title = "Transit Bullion", sub = "Declared as machine parts" },
				},
			},
		},
		Exotic = {
			keys = {
				shape = "key",
				every = true,
				list = { { title = "Vento Key", sub = "Weighs more than it should" } },
			},
		},
		Train = {
			bullion = {
				shape = "bar",
				list = {
					{ title = "South Shore Bullion", sub = "Stamped, numbered, gone" },
					{ title = "Reserve Bar", sub = "Not in reserve any more" },
				},
			},
		},
	} :: { [string]: { [string]: Showcase } },
}

return HeistLines
