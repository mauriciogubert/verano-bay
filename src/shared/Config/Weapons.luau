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
	class: string,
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
	rank: number, -- rank needed to buy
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

Weapons.list = {
	P9 = {
		id = "P9",
		name = "P9 Pistol",
		class = "pistol",
		damage = 18,
		rpm = 300,
		auto = false,
		mag = 12,
		range = 250,
		price = 0,
		rank = 1,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 1.4,
		color = Color3.fromRGB(45, 45, 50),
		size = Vector3.new(0.4, 0.9, 1.4),
		recoilDeg = 1.2,
	},
	MX = {
		id = "MX",
		name = "MX SMG",
		class = "rifle",
		damage = 12,
		rpm = 750,
		auto = true,
		mag = 30,
		range = 180,
		price = 6000,
		rank = 5,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 2,
		color = Color3.fromRGB(60, 60, 70),
		size = Vector3.new(0.45, 1, 2.2),
		recoilDeg = 1.2, -- the reference view climbs about 1.2-1.3 degrees a shot
	},
	R12 = {
		id = "R12",
		name = "R12 Shotgun",
		class = "shotgun",
		damage = 8,
		rpm = 70,
		auto = false,
		mag = 6,
		range = 80,
		price = 9000,
		rank = 10,
		pellets = 8,
		spreadDeg = 5,
		reloadSeconds = 2.6,
		color = Color3.fromRGB(90, 60, 40),
		size = Vector3.new(0.45, 0.8, 3.4),
		recoilDeg = 3.5,
	},
	K7 = {
		id = "K7",
		name = "K7 Rifle",
		class = "rifle",
		damage = 22,
		rpm = 600,
		auto = true,
		mag = 30,
		range = 400,
		price = 22000,
		rank = 20,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 2.2,
		color = Color3.fromRGB(70, 75, 55),
		size = Vector3.new(0.45, 1, 3.2),
		recoilDeg = 1.3,
	},
	STUN = {
		id = "STUN",
		name = "Stun Gun",
		class = "pistol",
		damage = 0,
		rpm = 10,
		auto = false,
		mag = 1,
		range = 25,
		price = 0,
		rank = 1,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 0.1,
		color = Color3.fromRGB(230, 200, 40),
		size = Vector3.new(0.4, 0.8, 1.1),
		recoilDeg = 1.0,
		stun = true,
		cooldown = 6,
		policeOnly = true,
	},
	RV6 = {
		id = "RV6",
		name = "RV6 Revolver",
		class = "revolver",
		damage = 34,
		rpm = 150,
		auto = false,
		mag = 6,
		range = 300,
		price = 3500,
		rank = 3,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 2.2,
		color = Color3.fromRGB(170, 175, 210),
		size = Vector3.new(0.35, 0.8, 2.8),
		recoilDeg = 2.4,
	},
	SR1 = {
		id = "SR1",
		name = "SR1 Sniper",
		class = "sniper",
		scope = { 25, 9 },
		damage = 100,
		rpm = 40,
		auto = false,
		mag = 1,
		range = 900,
		price = 30000,
		rank = 25,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 1.5,
		color = Color3.fromRGB(45, 55, 80),
		size = Vector3.new(0.45, 1, 4.2),
		recoilDeg = 7,
	},
	FRAG = {
		id = "FRAG",
		name = "Frag Grenade",
		class = "grenade",
		grenade = { speed = 75, radius = 16, fuse = 0.15, maxFlight = 4 },
		restock = { price = 300, packs = { 1, 3 }, max = 5 },
		damage = 85,
		rpm = 60,
		auto = false,
		mag = 1,
		range = 60,
		price = 2500,
		rank = 8,
		pellets = 1,
		spreadDeg = 0,
		reloadSeconds = 0.6,
		color = Color3.fromRGB(215, 120, 40),
		size = Vector3.new(0.6, 0.8, 0.6),
		recoilDeg = 0.1,
	},
} :: { [string]: WeaponDef }

-- The police kit (GAME_PROMPT 7.5): given on duty instead of owned weapons, with
-- unlimited rounds. A kit weapon still needs its def.rank (R12: rank 10).
Weapons.policeKit = { "STUN", "P9", "R12" }
Weapons.stunSeconds = 3

-- Shop order.
Weapons.order = { "P9", "RV6", "MX", "R12", "K7", "SR1", "FRAG" }

Weapons.ammoPrice = 2 -- dollars a round
Weapons.ammoPacks = { 30, 100 }
Weapons.maxAmmo = 999 -- per weapon
Weapons.starterAmmo = 48 -- P9 rounds a new save starts with
Weapons.armorPrice = 800
Weapons.armorMax = 50 -- the plain armour anyone can hold; it absorbs the first 50 damage
Weapons.armorCapMax = 130 -- the most, with worn gear on top
Weapons.headshot = 1.5

-- Server checks.
Weapons.originTolerance = 9 -- studs from the Head: a long gun's muzzle
Weapons.rateTolerance = 0.8 -- a shot may come this fraction of the interval early (lag)
Weapons.shopDistance = 14 -- studs from a ShopCounter to buy

-- Physical aim (client side, see Logic/Aim). Angles are degrees unless noted. The barrel swings after the camera like a
-- weight on a spring: `heft` is that spring's natural frequency (rad/s) per class, so a heavy gun comes round later.
Weapons.heft = {
	pistol = 17,
	revolver = 14.5,
	smg = 15.5,
	rifle = 13,
	shotgun = 12,
	sniper = 9.5,
	heavy = 8,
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
	ring = 9, -- diameter of the ring that shows where the barrel points, reference pixels
	ringBloom = 1.8, -- the ring opens this much wider than the shots really stray, so the kick is easy to see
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
	shoulderSwapTap = 0.35, -- seconds: Q pressed twice within this swaps the camera shoulder
	shoulderSwapTau = 0.16, -- time constant of the shoulder swap ease (70% in 0.2 s, about 0.5 s to settle)
	aimOffsetTau = 0.08, -- time constant of the X ease on aim in and out, so X lands with the zoom
}

-- Heat from gunfire.
Weapons.policeHearing = 300 -- studs: firing this close to police is FireNearPolice
Weapons.publicReportEvery = 3 -- seconds between FirePublic reports per player
Weapons.panicEvery = 1 -- seconds between pedestrian/traffic panic pulses per player

return Weapons
