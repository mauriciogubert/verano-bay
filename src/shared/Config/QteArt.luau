--!strict
-- The pictures of the quick-time events (rendered for this game), and which props each robbery step is played with.

export type Picture = { image: string, w: number, h: number }

local function p(id: string, w: number, h: number): Picture
	return { image = "rbxassetid://" .. id, w = w, h = h }
end

local QteArt = {}

QteArt.pictures = {
	watchA = p("116293563660239", 384, 384),
	watchB = p("96851179947402", 384, 384),
	watchC = p("111080816204963", 384, 384),
	cash = p("137010719840334", 384, 384),
	goldbar = p("110709990115474", 384, 384),
	chips = p("117339924285136", 384, 384),
	necklace = p("133736248061258", 384, 384),
	ring = p("79401121031865", 384, 384),
	crate = p("86602713198729", 384, 384),
	bag = p("123691406978003", 512, 384),
	hammer = p("106001681480459", 384, 384),
	boot = p("117068584622283", 384, 384),
	drill = p("73579300749731", 512, 384),
	torch = p("109038427047381", 512, 256),
	crowbar = p("127241746393436", 384, 384),
	pliers = p("128041994608460", 384, 384),
	cutter = p("135097809480254", 256, 256),
	suction = p("74382528811432", 384, 384),
	carkey = p("70382214657022", 384, 384),
	keycard = p("102653110564696", 384, 384),
	flare = p("94337567958417", 384, 384),
	fuse = p("121412561661259", 256, 384),
	brick = p("73854103073359", 384, 384),
	starter = p("76885701418085", 384, 384),
	wallet = p("105345010012649", 384, 384),
	register = p("117794482173109", 512, 384),
	grinder = p("93284764881768", 512, 384),
	safe_plate = p("122020299157501", 1024, 1024),
	safe_dial = p("138505527288585", 768, 768),
	safe_handle = p("91702380961453", 512, 512),
	lock_body = p("116253636003835", 1024, 512),
	chamber = p("83412151513417", 128, 420),
	pin_low = p("89164720158167", 96, 256),
	pin_high = p("79629195032327", 96, 192),
	spring = p("136297278523925", 96, 256),
	pick = p("117976570704846", 1024, 160),
	tension = p("140668151558480", 512, 384),
	hacker = p("92221753834637", 1024, 704),
	wirebox = p("99397083595833", 1024, 768),
	slot = p("122703256042600", 1024, 192),
	gauge = p("131266613376199", 768, 768),
	needle = p("72467200855161", 96, 640),
	grate = p("124601334350745", 1024, 704),
} :: { [string]: Picture }

-- What a step looks like. loot = what the rings and the bar are about (one of them, by the event's id);
-- bar = the prop over the bar, or "signal" for the hacking device; pane = the bar is a blow against glass;
-- mash = the prop being worked on, tool = what works on it, move = how it gives way ("pry" | "pull" | "push" | "shake");
-- drops = what is hit falls down instead of going into the bag; heat = "drill" | "torch"; steady = "glass" | "grate";
-- screen = the words on the hacking device.
export type Theme = {
	loot: { string }?,
	bar: string?,
	pane: boolean?,
	mash: string?,
	tool: string?,
	move: string?,
	drops: boolean?,
	heat: string?,
	steady: string?,
	screen: string?,
}
QteArt.themes = {
	register = { loot = { "cash" }, mash = "register", tool = "crowbar", move = "shake", bar = "cash" },
	grab = { loot = { "cash" } },
	case = { loot = { "ring", "necklace", "watchB" } },
	cart = { loot = { "cash" } },
	watch = { loot = { "watchA", "watchB", "watchC" } },
	bullion = { loot = { "goldbar" } },
	crate = { loot = { "goldbar" }, mash = "crate", tool = "crowbar", move = "shake" },
	cage = { loot = { "chips" } },
	glass = { bar = "hammer", pane = true },
	kick = { bar = "boot", pane = true },
	safe = { bar = "safe_handle", loot = { "goldbar" } },
	keypad = { bar = "signal", screen = "VAULT CONTROL" },
	keycard = { bar = "keycard", loot = { "keycard" } },
	manifest = { screen = "CARGO MANIFEST" },
	keys = { bar = "carkey", loot = { "carkey" } },
	barrier = { mash = "crowbar", move = "pry" },
	car = { mash = "starter", move = "push" },
	hotwire = { bar = "crowbar", mash = "starter", move = "push" },
	hatchA = { heat = "torch" },
	hatchB = { heat = "torch" },
	flare = { bar = "flare" },
	jam = { loot = { "drill" }, drops = true, heat = "drill" },
	drill = { heat = "drill" },
	cut = { steady = "glass" },
	grate = { steady = "grate" },
	fuse = { mash = "fuse", move = "pull", bar = "fuse" },
	crack = { loot = { "brick" }, drops = true, mash = "brick", tool = "hammer", move = "shake" },
	pocket = { bar = "wallet", loot = { "keycard" } },
} :: { [string]: Theme }

return QteArt
