--!strict
-- Weapons, ammo and armor (GAME_PROMPT 7.6 starting values).

-- Thrown weapons (class "grenade").
export type Grenade = {
	speed: number, -- studs/s at release
	radius: number, -- studs: full damage inside half of this, falling to 25% at the edge
	fuse: number, -- seconds from first ground contact to the blast
	maxFlight: number, -- seconds: it blows in the air after this
}

-- A refill priced per item, sold in these pack sizes, carried up to max.
export type Restock = { price: number, packs: { number }, max: number }

-- Hold classes, read by AnimController and WeaponController:
-- "pistol"   compact handgun held level in front, arm straight forward ("in the middle")
-- "revolver" long revolver held barrel-up beside the head
-- "rifle"    two-handed long gun, low-ready muzzle down, shouldered to aim
-- "sniper"   two-handed long gun held across the chest, full-screen scope to aim
-- "shotgun"  two-handed pump gun, high-ready barrel up, pumps after each shot
-- "grenade"  thrown: right hand up with the grenade, aim arc, underarm throw
export type WeaponDef = {
	id: string,
	class: string, -- how it is held
	kind: string, -- what it is: a key of Weapons.kinds (shop shelves, weight)
	rocket: { speed: number, radius: number, carShare: number }?, -- the shot is a rocket that blows up where it lands
	scope: { number }?, -- sniper: field of view (degrees) of each scope zoom step, scroll or re-aim to step
	grenade: Grenade?,
	restock: Restock?, -- own refill price and cap (grenades); without it, Weapons.ammoPrice and maxAmmo
	name: string,
	damage: number, -- per bullet (per pellet for the shotgun)
	rpm: number, -- the most shots a minute
	auto: boolean, -- hold to keep firing
	mag: number,
	range: number, -- studs
	price: number, -- 0 = starter
	pellets: number,
	spreadDeg: number, -- pellet cone half-angle
	reloadSeconds: number,
	color: Color3,
	size: Vector3, -- graybox handle
	stun: boolean?, -- hits stun instead of damaging
	cooldown: number?, -- seconds between shots, checked strictly
	policeOnly: boolean?, -- only in the police kit
	recoilDeg: number, -- pitch kick per shot, degrees
}

local Weapons = {}

-- Long guns (rifle, sniper, shotgun) hang slung across the back while not in the hands.
Weapons.longClasses = { rifle = true, sniper = true, shotgun = true } :: { [string]: boolean }

local function gun(def: any): WeaponDef
	def.auto = def.auto == true
	def.pellets = def.pellets or 1
	def.spreadDeg = def.spreadDeg or 0
	def.color = def.color or Color3.fromRGB(45, 45, 50)
	return def
end

-- One line per gun: size.Z is the length of its model (ServerStorage.Tools.Kit_Guns); the hand sits at 0.3 of size.Y.
local function add(id: string, kind: string, class: string, name: string, length: number, def: any)
	def.id, def.kind, def.class, def.name = id, kind, class, name
	def.size = def.size or Vector3.new(0.45, if kind == "pistol" or kind == "revolver" then 0.9 else 1, length);
	(Weapons :: any).list[id] = gun(def)
end

Weapons.list = {} :: { [string]: WeaponDef }

-- Names are look-alikes on purpose, like the cars.
-- NO RANKS, LEVELS OR XP, here or anywhere in the game (the owner's decision, 23 December 2026; docs/DECISIONS.md). What
-- holds a player back from a gun is its price and nothing else, so good guns are expensive: from 1,000 for a first
-- upgrade to 350,000 for the minigun, climbing faster the better the gun.
-- Pistols
add("P9", "pistol", "pistol", "Glokk 17", 1.4, {
	damage = 18,
	rpm = 300,
	mag = 12,
	range = 250,
	price = 0,
	reloadSeconds = 1.4,
	recoilDeg = 1.2,
})
add("BR9", "pistol", "pistol", "Berreta 92", 1.5, {
	damage = 19,
	rpm = 330,
	mag = 15,
	range = 250,
	price = 1000,
	reloadSeconds = 1.5,
	recoilDeg = 1.2,
})
add("M19", "pistol", "pistol", "Colter 1911", 1.5, {
	damage = 25,
	rpm = 260,
	mag = 8,
	range = 250,
	price = 2800,
	reloadSeconds = 1.5,
	recoilDeg = 1.7,
})
add("FN57", "pistol", "pistol", "Five-Sevan", 1.55, {
	damage = 21,
	rpm = 380,
	mag = 20,
	range = 290,
	price = 14500,
	reloadSeconds = 1.6,
	recoilDeg = 1.0,
})
add("DE50", "pistol", "pistol", "Dezert Eagle", 1.85, {
	damage = 44,
	rpm = 170,
	mag = 7,
	range = 300,
	price = 27000,
	reloadSeconds = 1.9,
	recoilDeg = 3.6,
})
add("G18", "pistol", "pistol", "Glokk 18C", 1.55, {
	damage = 14,
	rpm = 850,
	auto = true,
	mag = 24,
	range = 200,
	price = 41500,
	reloadSeconds = 1.7,
	recoilDeg = 1.5,
})
-- Revolvers
add("SNUB", "revolver", "revolver", "Smyth Snubnose", 1.35, {
	damage = 30,
	rpm = 180,
	mag = 5,
	range = 160,
	price = 1000,
	reloadSeconds = 2.0,
	recoilDeg = 2.2,
})
add("RV6", "revolver", "revolver", "Colter Pythun", 2.3, {
	damage = 38,
	rpm = 150,
	mag = 6,
	range = 300,
	price = 5200,
	reloadSeconds = 2.2,
	recoilDeg = 2.6,
})
-- SMGs
add("UZI", "smg", "rifle", "Uzzi 9mm", 1.9, {
	damage = 11,
	rpm = 650,
	auto = true,
	mag = 32,
	range = 170,
	price = 8000,
	reloadSeconds = 1.9,
	recoilDeg = 1.1,
})
add("MX", "smg", "rifle", "Hekler MP-5K", 2.5, {
	damage = 12,
	rpm = 750,
	auto = true,
	mag = 30,
	range = 200,
	price = 11000,
	reloadSeconds = 2,
	recoilDeg = 1.2,
})
add("MP7", "smg", "rifle", "Hekler MP-7", 1.9, {
	damage = 13,
	rpm = 880,
	auto = true,
	mag = 30,
	range = 210,
	price = 27000,
	reloadSeconds = 1.9,
	recoilDeg = 1.1,
})
add("TOM", "smg", "rifle", "Tommy Gun", 3.0, {
	damage = 15,
	rpm = 700,
	auto = true,
	mag = 50,
	range = 190,
	price = 36500,
	reloadSeconds = 2.8,
	recoilDeg = 1.4,
})
add("VEC", "smg", "rifle", "Kriz Vectar", 2.1, {
	damage = 12,
	rpm = 1000,
	auto = true,
	mag = 25,
	range = 180,
	price = 52500,
	reloadSeconds = 1.8,
	recoilDeg = 0.9,
})
add("P90", "smg", "rifle", "FM P-90", 1.7, {
	damage = 13,
	rpm = 880,
	auto = true,
	mag = 50,
	range = 220,
	price = 64000,
	reloadSeconds = 2.4,
	recoilDeg = 1.0,
})
-- Shotguns. Class "shotgun" is a pump gun; the others are held like a rifle.
add("DB", "shotgun", "rifle", "Sawed-Off", 2.2, {
	damage = 10,
	pellets = 10,
	spreadDeg = 8.5,
	rpm = 150,
	mag = 2,
	range = 50,
	price = 2800,
	reloadSeconds = 2.2,
	recoilDeg = 4.5,
})
add("R12", "shotgun", "shotgun", "Remmington 870", 3.4, {
	damage = 8,
	pellets = 8,
	spreadDeg = 5,
	rpm = 70,
	mag = 6,
	range = 80,
	price = 31500,
	reloadSeconds = 2.6,
	recoilDeg = 3.5,
})
add("SPAS", "shotgun", "shotgun", "Spaz-12", 3.2, {
	damage = 9,
	pellets = 8,
	spreadDeg = 4.6,
	rpm = 80,
	mag = 8,
	range = 85,
	price = 47000,
	reloadSeconds = 2.8,
	recoilDeg = 3.5,
})
add("BEN", "shotgun", "rifle", "Benelle M4", 3.4, {
	damage = 8,
	pellets = 8,
	spreadDeg = 4.8,
	rpm = 170,
	mag = 7,
	range = 85,
	price = 70000,
	reloadSeconds = 2.8,
	recoilDeg = 3.0,
})
add("AA12", "shotgun", "rifle", "Auto-12", 3.1, {
	damage = 6,
	pellets = 8,
	spreadDeg = 5.5,
	rpm = 300,
	auto = true,
	mag = 20,
	range = 75,
	price = 150000,
	reloadSeconds = 3.2,
	recoilDeg = 1.9,
})
-- Rifles
add("GAL", "rifle", "rifle", "Galill ARM", 3.2, {
	damage = 20,
	rpm = 640,
	auto = true,
	mag = 35,
	range = 380,
	price = 64000,
	reloadSeconds = 2.3,
	recoilDeg = 1.3,
})
add("FAM", "rifle", "rifle", "Famus F1", 2.4, {
	damage = 18,
	rpm = 850,
	auto = true,
	mag = 25,
	range = 360,
	price = 70000,
	reloadSeconds = 2.3,
	recoilDeg = 1.3,
})
add("M16", "rifle", "rifle", "Colter M16", 3.4, {
	damage = 21,
	rpm = 680,
	auto = true,
	mag = 30,
	range = 430,
	price = 76500,
	reloadSeconds = 2.2,
	recoilDeg = 1.1,
})
add("K7", "rifle", "rifle", "Kalash 47", 3.2, {
	damage = 24,
	rpm = 600,
	auto = true,
	mag = 30,
	range = 400,
	price = 89500,
	reloadSeconds = 2.2,
	recoilDeg = 1.6,
})
add("M4", "rifle", "rifle", "Colter M4A1", 3.0, {
	damage = 21,
	rpm = 780,
	auto = true,
	mag = 30,
	range = 400,
	price = 96000,
	reloadSeconds = 2.1,
	recoilDeg = 1.1,
})
add("AUG", "rifle", "rifle", "Stayr AUG", 2.5, {
	damage = 22,
	rpm = 700,
	auto = true,
	mag = 30,
	range = 440,
	price = 105000,
	reloadSeconds = 2.3,
	recoilDeg = 1.0,
})
add("G36", "rifle", "rifle", "Hekler G-36", 3.2, {
	damage = 22,
	rpm = 740,
	auto = true,
	mag = 30,
	range = 430,
	price = 110000,
	reloadSeconds = 2.2,
	recoilDeg = 1.0,
})
add("SCAR", "rifle", "rifle", "FM SKAR-H", 3.1, {
	damage = 30,
	rpm = 560,
	auto = true,
	mag = 20,
	range = 450,
	price = 135000,
	reloadSeconds = 2.4,
	recoilDeg = 1.7,
})
-- Snipers
add("MOS", "sniper", "sniper", "Mozin Nagat", 4.4, {
	scope = { 28, 14 },
	damage = 88,
	rpm = 42,
	mag = 5,
	range = 800,
	price = 41500,
	reloadSeconds = 2.8,
	recoilDeg = 6.5,
})
add("DMR", "sniper", "sniper", "Springfeld M14", 3.9, {
	scope = { 30, 16 },
	damage = 46,
	rpm = 220,
	mag = 10,
	range = 750,
	price = 83000,
	reloadSeconds = 2.4,
	recoilDeg = 3.2,
})
add("SR1", "sniper", "sniper", "Remmington 700", 4.2, {
	scope = { 25, 9 },
	damage = 100,
	rpm = 40,
	mag = 1,
	range = 900,
	price = 125000,
	reloadSeconds = 1.5,
	recoilDeg = 7,
})
add("AWP", "sniper", "sniper", "Arktik .338", 4.3, {
	scope = { 22, 8 },
	damage = 140,
	rpm = 44,
	mag = 5,
	range = 1100,
	price = 180000,
	reloadSeconds = 2.8,
	recoilDeg = 7.5,
})
add("BAR50", "sniper", "sniper", "Barrit .50", 4.9, {
	scope = { 22, 6 },
	damage = 175,
	rpm = 90,
	mag = 10,
	range = 1300,
	price = 255000,
	reloadSeconds = 3.4,
	recoilDeg = 9,
})
-- Heavy
add("M249", "heavy", "rifle", "FM Minimee", 3.7, {
	damage = 20,
	rpm = 780,
	auto = true,
	mag = 100,
	range = 420,
	price = 165000,
	reloadSeconds = 4.4,
	recoilDeg = 1.2,
})
add("M60", "heavy", "rifle", 'M60 "Hog"', 4.0, {
	damage = 27,
	rpm = 550,
	auto = true,
	mag = 100,
	range = 450,
	price = 190000,
	reloadSeconds = 4.8,
	recoilDeg = 1.6,
})
add("RPG", "heavy", "rifle", "RPG-7", 4.2, {
	damage = 220,
	rpm = 30,
	mag = 1,
	range = 900,
	price = 300000,
	reloadSeconds = 3.2,
	recoilDeg = 5,
	rocket = { speed = 260, radius = 24, carShare = 2.2 },
	restock = { price = 1500, packs = { 1, 3 }, max = 10 },
})
add("MINI", "heavy", "rifle", "Minigun", 3.8, {
	damage = 16,
	rpm = 960,
	auto = true,
	mag = 200,
	range = 380,
	price = 355000,
	reloadSeconds = 6,
	recoilDeg = 0.8,
})
-- Thrown, and the police stun gun
add("FRAG", "thrown", "grenade", "Frag Grenade", 0.6, {
	grenade = { speed = 75, radius = 16, fuse = 0.15, maxFlight = 4 },
	restock = { price = 300, packs = { 1, 3 }, max = 5 },
	damage = 85,
	rpm = 60,
	mag = 1,
	range = 60,
	price = 22500,
	reloadSeconds = 0.6,
	color = Color3.fromRGB(215, 120, 40),
	size = Vector3.new(0.6, 0.8, 0.6),
	recoilDeg = 0.1,
})
add("STUN", "pistol", "pistol", "Stun Gun", 1.2, {
	damage = 0,
	rpm = 10,
	mag = 1,
	range = 25,
	price = 0,
	reloadSeconds = 0.1,
	color = Color3.fromRGB(230, 200, 40),
	recoilDeg = 1.0,
	stun = true,
	cooldown = 6,
	policeOnly = true,
})

-- The shop's shelves, in order.
Weapons.kinds = {
	{ id = "pistol", name = "Pistols" },
	{ id = "revolver", name = "Revolvers" },
	{ id = "smg", name = "SMGs" },
	{ id = "shotgun", name = "Shotguns" },
	{ id = "rifle", name = "Rifles" },
	{ id = "sniper", name = "Snipers" },
	{ id = "heavy", name = "Heavy" },
	{ id = "thrown", name = "Thrown" },
}

-- The police kit (GAME_PROMPT 7.5): given on duty instead of owned weapons, with
-- unlimited rounds.
Weapons.policeKit = { "STUN", "P9", "R12" }
Weapons.stunSeconds = 3

-- Shop order.
Weapons.order = {} :: { string } -- every weapon on sale: shelf by shelf, cheapest first
for _, kind in Weapons.kinds do
	local shelf = {}
	for id, def in Weapons.list do
		if def.kind == kind.id and not def.policeOnly then
			table.insert(shelf, id)
		end
	end
	table.sort(shelf, function(a, b)
		return Weapons.list[a].price < Weapons.list[b].price
	end)
	for _, id in shelf do
		table.insert(Weapons.order, id)
	end
end

Weapons.ammoPrice = 2 -- dollars a round
Weapons.ammoPacks = { 30, 100 }
Weapons.maxAmmo = 999 -- per weapon
Weapons.starterAmmo = 48 -- P9 rounds a new save starts with
Weapons.armorPrice = 800 -- the counter's repair of everything you wear
Weapons.headshot = 1.5

-- Server checks.
Weapons.originTolerance = 9 -- studs from the Head: a long gun's muzzle
Weapons.rateTolerance = 0.8 -- a shot may come this fraction of the interval early (lag)
Weapons.shopDistance = 14 -- studs from a ShopCounter to buy

-- Physical aim (client side, see Logic/Aim). Angles are degrees unless noted. The barrel swings after the camera like a
-- weight on a spring: `heft` is that spring's natural frequency (rad/s) per kind, so a heavy gun comes round later.
Weapons.heft = {
	pistol = 17,
	revolver = 14.5,
	smg = 15.5,
	rifle = 13,
	shotgun = 12,
	sniper = 9.5,
	heavy = 8,
	thrown = 17,
} :: { [string]: number }
Weapons.aim = {
	heftAiming = 1.4, -- the spring is this much stiffer while aiming down the gun
	heftHurt = 0.6, -- and with one arm broken
	swayIdle = 0.3, -- standing still
	swayHip = 1.35, -- sway times this from the hip
	swayAiming = 0.4,
	swayHurt = 2.4,
	recoilHip = 1.2,
	recoilAiming = 0.75,
	ring = 5, -- diameter of the ring that shows where the barrel points, reference pixels
	-- From the hip a one-handed gun is only roughly on target: the ring is this many degrees wider (each side) and the
	-- bullets go anywhere inside it, until it is aimed.
	hip = { pistol = 0.9, revolver = 1.1 } :: { [string]: number },
	ringBloom = 1.25, -- the ring opens this much wider than the shots really stray, so the kick is easy to see
	-- Bloom: every shot opens the ring, and the bullets go anywhere inside it. Degrees off the barrel.
	bloomPerRecoil = 0.42, -- added per degree of the shot's recoil
	bloomAiming = 0.55, -- times this while aiming down the gun
	bloomMax = 4.5,
	bloomHold = 0.14, -- seconds after a shot before it closes
	bloomClose = 5, -- closes as exp(-bloomClose * t)
	reloadDrop = 32, -- the muzzle goes down this far during a reload
	damping = 0.72, -- damping ratio: it swings a touch past and comes back
	swayWalk = 0.6, -- sway amplitude
	swaySprint = 1.6,
	swayProne = 0.2,
	swayMinSpeed = 0.5, -- studs/s below which there is no sway
	-- Every step throws the barrel about (degrees), and the ring with it. Aiming steadies it.
	stepWalk = 1.7,
	stepSprint = 3.6,
	stepProne = 0.4,
	stepAiming = 0.12, -- times this while aiming
	stepLength = 9, -- studs a full stride (two steps) covers
	stepFull = 14, -- studs/s from which the throw is full
	recoilYawFraction = 0.3, -- yaw kick is up to this fraction of recoilDeg, either way
	recoilDecay = 9, -- recoil falls off as exp(-recoilDecay * t)
	-- Camera offset on foot, in camera space (WeaponController): x studs right of the view, y studs up (world up)
	-- from the camera module's head height, z studs back. It does not turn or tilt with the body.
	offset = { x = 3.1, y = 0.05, z = 0 }, -- shoulder top at about 0.565 of the frame height, as the reference
	aimOffset = { x = 1.9, y = 0.05, z = 0 }, -- while aiming: the head stays where it is at the hip and grows
	offsetEaseSeconds = 0.07, -- time constant of the Y ease (a crouch drop takes about 0.2 s)
	offsetLeaveLowSeconds = 0.035, -- the Y time constant coming up out of a slide or prone (back in 0.1 s)
	-- Offset Y while the body is low, world up. A lying body's camera stays well above the floor.
	lowOffsetY = { Prone = 1.0, Slide = 1.0, Crouch = -0.68 },
	crawlOffsetY = -1.3, -- both legs broken
	-- Slide only: the camera moves in over the lying body (studs right, studs back; z < 0 is forward), so it looks
	-- down the body from above the head as the reference does at 130.1-130.8. Eases with the Y tau.
	slideOffset = { x = 1.6, z = -1.7 },
	crosshairRefWidth = 480, -- reference pixels are pixels of a frame this wide
	shoulderSwapTau = 0.16, -- time constant of the shoulder swap ease (70% in 0.2 s, about 0.5 s to settle)
	aimOffsetTau = 0.08, -- time constant of the X ease on aim in and out, so X lands with the zoom
}

-- Heat from gunfire.
Weapons.policeHearing = 300 -- studs: firing this close to police is FireNearPolice
Weapons.publicReportEvery = 3 -- seconds between FirePublic reports per player
Weapons.panicEvery = 1 -- seconds between pedestrian/traffic panic pulses per player

return Weapons
