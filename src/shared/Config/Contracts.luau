--!strict
-- The contract board's dossiers, one per robbery kind (Config/Robberies), in the order they are filed. The reward,
-- the time limit and the difficulty come from Config/Robberies and the live state.

export type Contract = {
	kind: string,
	title: string,
	tagline: string,
	target: string, -- what the target is
	need: { string },
	orders: string,
	icon: string, -- Art.icons name of the target sketch
	props: { string }, -- two small icons beside it
}

local Contracts: { Contract } = {
	{
		kind = "CornerStore",
		title = "Petty Cash",
		tagline = "Everybody starts somewhere.",
		target = "A corner shop: one register, three piles of takings, one clerk with a panic button.",
		need = { "A steady thumb", "Any gun, if you want it quicker" },
		orders = "Register first, then the floor. Gone before the second siren.",
		icon = "chip",
		props = { "burger", "donut" },
	},
	{
		kind = "Jewelry",
		title = "Eighteen Carats",
		tagline = "Look with your hands.",
		target = "Marisol Jewelers. Sixteen display cases out front, one safe behind a turning laser grid.",
		need = { "A lockpick hand for the back door", "Room in the bag" },
		orders = "The back door buys twenty quiet seconds. The front window buys none.",
		icon = "gem",
		props = { "crown", "hammer" },
	},
	{
		kind = "Exotic",
		title = "Test Drive",
		tagline = "No deposit required.",
		target = "The Lambardi Aventor in the marina showroom. The buyer pays for paint, not for speed.",
		need = { "Clean driving", "A clear road to Night Heron Garage" },
		orders = "Key cabinet, shutter, car. Every dent comes out of your end.",
		icon = "car",
		props = { "key", "fuel" },
	},
	{
		kind = "Watches",
		title = "High Time",
		tagline = "It is a long way down.",
		target = "The Halcyon collection, forty floors up: twelve watches and the collector's own safe.",
		need = { "The roof lift", "A head for heights" },
		orders = "Rope down, cut the glass, keep it quiet for forty-five seconds.",
		icon = "watch",
		props = { "bolt", "needle" },
	},
	{
		kind = "Airport",
		title = "Lost Luggage",
		tagline = "Nothing to declare.",
		target = "Six crates of gold in a cargo plane at Pelican Field, listed as machine parts.",
		need = { "Wire cutters or no patience", "Cover from the tower guards" },
		orders = "Fence, manifest, plane. The hold stays locked until the paperwork says otherwise.",
		icon = "plane",
		props = { "key", "bolt" },
	},
	{
		kind = "Bank",
		title = "Early Withdrawal",
		tagline = "Please take a number.",
		target = "First Verano Bank. A keypad, a vault door, and twenty carts behind it.",
		need = { "A minute beside the drill", "Something to hold the lobby with" },
		orders = "The drill jams. Free it, or stand there all night.",
		icon = "key",
		props = { "eye", "gun" },
	},
	{
		kind = "Casino",
		title = "House Money",
		tagline = "The tables are closed.",
		target = "The Golden Tern count room, behind a keycard door and a floor of lasers.",
		need = { "Light fingers for the keycard", "Good feet for the lasers" },
		orders = "Card, keypad, count room. The cashier's cage is louder than it looks.",
		icon = "dice",
		props = { "chip", "cocktail" },
	},
	{
		kind = "Train",
		title = "Moving Violation",
		tagline = "All aboard, one way or another.",
		target = "The vault car of the South Shore freight. Six stacks of bullion at speed.",
		need = { "A ramp bike", "Nerve" },
		orders = "Jump, cut, load, light the flare. Miss the ladder and you walk home.",
		icon = "bolt",
		props = { "wrench", "fire" },
	},
}

return Contracts
