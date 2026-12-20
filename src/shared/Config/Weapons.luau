--!strict
-- Weapons, ammo and armor (GAME_PROMPT 7.6 starting values).

export type WeaponDef = {
	id: string,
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

Weapons.list = {
	P9 = {
		id = "P9",
		name = "P9 Pistol",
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
		recoilDeg = 0.7,
	},
	R12 = {
		id = "R12",
		name = "R12 Shotgun",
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
		recoilDeg = 0.9,
	},
	STUN = {
		id = "STUN",
		name = "Stun Gun",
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
} :: { [string]: WeaponDef }

-- The police kit (GAME_PROMPT 7.5): given on duty instead of owned weapons, with
-- unlimited rounds. A kit weapon still needs its def.rank (R12: rank 10).
Weapons.policeKit = { "STUN", "P9", "R12" }
Weapons.stunSeconds = 3

-- Shop order.
Weapons.order = { "P9", "MX", "R12", "K7" }

Weapons.ammoPrice = 2 -- dollars a round
Weapons.ammoPacks = { 30, 100 }
Weapons.maxAmmo = 999 -- per weapon
Weapons.starterAmmo = 48 -- P9 rounds a new save starts with
Weapons.armorPrice = 800
Weapons.armorMax = 50 -- absorbs the first 50 damage
Weapons.headshot = 1.5

-- Server checks.
Weapons.originTolerance = 6 -- studs from the Head
Weapons.rateTolerance = 0.8 -- a shot may come this fraction of the interval early (lag)
Weapons.shopDistance = 14 -- studs from a ShopCounter to buy

-- Physical aim (client side, see Logic/Aim). Angles are degrees unless noted.
Weapons.aim = {
	stiffness = 22, -- spring natural frequency, rad/s
	damping = 0.8, -- damping ratio
	swayWalk = 0.6, -- sway amplitude
	swaySprint = 1.6,
	swayProne = 0.2,
	swayMinSpeed = 0.5, -- studs/s below which there is no sway
	recoilYawFraction = 0.3, -- yaw kick is up to this fraction of recoilDeg, either way
	recoilDecay = 9, -- recoil falls off as exp(-recoilDecay * t)
	fov = 50, -- right mouse / L2
	scopeFov = 18, -- K7 only
	offset = { x = 1.9, y = 0.45, z = 0 }, -- Humanoid.CameraOffset on foot (the shoulder camera is always on)
	aimOffset = { x = 1.2, y = 0.5, z = 0 }, -- while aiming
	-- The on-foot camera distance is locked: min and max zoom are the same.
	minZoom = 5.5, -- studs, Player.CameraMinZoomDistance on foot
	maxZoom = 5.5, -- studs, Player.CameraMaxZoomDistance on foot
	offsetEaseSeconds = 0.12, -- time constant of the low-camera Y ease
	lowOffsetY = { Prone = -1.6, Slide = -1.0, Dive = -0.8 }, -- CameraOffset Y while the body is low
	crosshairBase = 14, -- pixels
}

-- Heat from gunfire.
Weapons.policeHearing = 300 -- studs: firing this close to police is FireNearPolice
Weapons.publicReportEvery = 3 -- seconds between FirePublic reports per player
Weapons.panicEvery = 1 -- seconds between pedestrian/traffic panic pulses per player

return Weapons
