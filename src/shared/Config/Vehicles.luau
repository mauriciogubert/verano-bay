--!strict
-- Car specs (GAME_PROMPT 7.1 and Appendix A). Phase 1 added the three player graybox
-- cars; Phase 2 adds the traffic cars (Brandt Arlo and Halden Hauler are traffic-only
-- until the Phase 4 dealership; the bus and box van are always traffic-only).
-- Units: studs, studs/s, Roblox mass units. mph = studs/s * 0.626.
-- Gravity is 196.2 studs/s^2 (about 5.6 real g at 1 stud = 0.28 m), so grip
-- coefficients near 0.2 give about 1.1 real g of cornering.
-- aero values are accelerations: downforce and drag = coefficient * speed^2 studs/s^2.

local Flight = require("../Logic/Flight")

export type TorquePoint = { rpm: number, torque: number }

export type VehicleSpec = {
	id: string,
	displayName: string,
	class: "Compact"
		| "Sedan"
		| "Pickup"
		| "Muscle"
		| "SUV"
		| "Sports"
		| "Super"
		| "Luxury"
		| "Electric"
		| "Police"
		| "Traffic"
		| "Aircraft",
	price: number, -- 0 = not sold
	mass: number, -- chassis density is set to reach this
	torqueCurve: { TorquePoint },
	idleRpm: number,
	redline: number,
	gearRatios: { number },
	finalDrive: number,
	topSpeed: number, -- studs/s
	reverseSpeed: number, -- studs/s
	drive: "FWD" | "RWD",
	suspension: { restLength: number, stiffness: number, damping: number },
	grip: { front: number, rear: number, handbrakeRear: number },
	brakeDecel: number, -- studs/s^2 at full brake, before grip limits
	maxSteer: number, -- degrees at a standstill
	aero: { downforce: number, drag: number },
	health: number,
	size: Vector3, -- body length along Z, width X, height Y
	wheelbase: number,
	wheelInset: number, -- wheel centers sit this far in from the body sides
	wheelRadius: number,
	color: Color3, -- graybox paint
	bike: boolean?, -- two wheels drawn on the centre line and a centre seat; it still rides on four stable contact points
	wheel: string?, -- wheel mesh under ReplicatedStorage.Assets.Wheels (nil = by body height)
	tracks: boolean?, -- a tank: no wheels are drawn and it does not crumple
	air: Flight.Air?, -- it flies (Vehicles/Aircraft): no wheels are drawn, it does not crumple, it can crash
	asset: string, -- skin name under ReplicatedStorage.Assets.Vehicles ("" or missing = graybox body)
}

local function curve(peak: number): { TorquePoint }
	return {
		{ rpm = 1000, torque = peak * 0.62 },
		{ rpm = 2500, torque = peak * 0.85 },
		{ rpm = 4000, torque = peak },
		{ rpm = 5500, torque = peak * 0.95 },
		{ rpm = 6500, torque = peak * 0.8 },
	}
end

local Vehicles: { [string]: VehicleSpec } = {
	KaitoMino = {
		id = "KaitoMino",
		displayName = "Minnie Coupa",
		class = "Compact",
		price = 0,
		mass = 300,
		torqueCurve = curve(700),
		idleRpm = 850,
		redline = 6800,
		gearRatios = { 3.5, 2.1, 1.45, 1.1, 0.85 },
		finalDrive = 4.0,
		topSpeed = 147, -- 92 mph
		reverseSpeed = 30,
		drive = "FWD",
		suspension = { restLength = 1.4, stiffness = 27000, damping = 1000 },
		grip = { front = 0.2, rear = 0.22, handbrakeRear = 0.35 },
		brakeDecel = 36,
		maxSteer = 34,
		aero = { downforce = 0.000002, drag = 0.00022 },
		health = 600,
		size = Vector3.new(6.2, 5.3, 14),
		wheelbase = 9,
		wheelInset = 0.55,
		wheelRadius = 1.1,
		color = Color3.fromRGB(70, 140, 200),
		asset = "KaitoMino",
	},
	HaldenBrawler = {
		id = "HaldenBrawler",
		displayName = "Dodger Challanger",
		class = "Muscle",
		price = 28000,
		mass = 400,
		torqueCurve = curve(1600),
		idleRpm = 800,
		redline = 6800,
		gearRatios = { 2.9, 1.9, 1.38, 1.08, 0.85, 0.68 },
		finalDrive = 3.4,
		topSpeed = 208, -- 130 mph
		reverseSpeed = 30,
		drive = "RWD",
		suspension = { restLength = 1.4, stiffness = 36000, damping = 1300 },
		grip = { front = 0.21, rear = 0.19, handbrakeRear = 0.35 },
		brakeDecel = 36,
		maxSteer = 32,
		aero = { downforce = 0.000002, drag = 0.00012 },
		health = 900,
		size = Vector3.new(6.8, 4.8, 17),
		wheelbase = 10,
		wheelInset = 0.55,
		wheelRadius = 1.25,
		color = Color3.fromRGB(190, 50, 40),
		asset = "HaldenBrawler",
	},
	HaldenSentinel = {
		id = "HaldenSentinel",
		displayName = "Fjord Crown Vik",
		class = "Police",
		price = 0,
		mass = 450,
		torqueCurve = curve(1650),
		idleRpm = 800,
		redline = 6800,
		gearRatios = { 3.0, 1.95, 1.4, 1.1, 0.86, 0.7 },
		finalDrive = 3.5,
		topSpeed = 224, -- 140 mph
		reverseSpeed = 30,
		drive = "RWD",
		suspension = { restLength = 1.4, stiffness = 40000, damping = 1500 },
		grip = { front = 0.22, rear = 0.22, handbrakeRear = 0.35 },
		brakeDecel = 38,
		maxSteer = 32,
		aero = { downforce = 0.000002, drag = 0.00011 },
		health = 1300,
		size = Vector3.new(6.9, 5.4, 18),
		wheelbase = 10.4,
		wheelInset = 0.55,
		wheelRadius = 1.2,
		color = Color3.fromRGB(235, 235, 235),
		asset = "HaldenSentinel",
	},
	BrandtArlo = {
		id = "BrandtArlo",
		displayName = "Volkswagg Golph",
		class = "Sedan",
		price = 9000, -- sold from Phase 4
		mass = 350,
		torqueCurve = curve(1000),
		idleRpm = 800,
		redline = 6800,
		gearRatios = { 3.2, 2.0, 1.4, 1.08, 0.86, 0.7 },
		finalDrive = 3.6,
		topSpeed = 176, -- 110 mph
		reverseSpeed = 30,
		drive = "FWD",
		suspension = { restLength = 1.4, stiffness = 31000, damping = 1100 },
		grip = { front = 0.2, rear = 0.21, handbrakeRear = 0.35 },
		brakeDecel = 36,
		maxSteer = 33,
		aero = { downforce = 0.000002, drag = 0.00016 },
		health = 800,
		size = Vector3.new(6.6, 5.2, 16),
		wheelbase = 9.8,
		wheelInset = 0.55,
		wheelRadius = 1.15,
		color = Color3.fromRGB(110, 115, 125),
		asset = "BrandtArlo",
	},
	HaldenHauler = {
		id = "HaldenHauler",
		displayName = "Fjord F-Rapter",
		class = "Pickup",
		price = 14000, -- sold from Phase 4
		mass = 480,
		torqueCurve = curve(1600),
		idleRpm = 750,
		redline = 6800, -- the gearbox upshifts at 6200, so redline must be above it
		gearRatios = { 3.3, 2.1, 1.45, 1.1, 0.85 },
		finalDrive = 3.7,
		topSpeed = 160, -- 100 mph
		reverseSpeed = 30,
		drive = "RWD",
		suspension = { restLength = 1.6, stiffness = 40000, damping = 1500 },
		grip = { front = 0.2, rear = 0.19, handbrakeRear = 0.35 },
		brakeDecel = 34,
		maxSteer = 34,
		aero = { downforce = 0.000002, drag = 0.00022 },
		health = 1000,
		size = Vector3.new(7.2, 6.4, 19),
		wheelbase = 12,
		wheelInset = 0.6,
		wheelRadius = 1.4,
		color = Color3.fromRGB(60, 80, 60),
		asset = "HaldenHauler",
	},
	BrandtKestrel = {
		id = "BrandtKestrel",
		displayName = "Mercadez G-Waggon",
		class = "SUV",
		price = 35000,
		mass = 520,
		torqueCurve = curve(1750),
		idleRpm = 750,
		redline = 6800, -- the gearbox upshifts at 6200, so redline must be above it
		gearRatios = { 3.2, 2.05, 1.45, 1.1, 0.86, 0.7 },
		finalDrive = 3.6,
		topSpeed = 184, -- 115 mph
		reverseSpeed = 30,
		drive = "RWD",
		suspension = { restLength = 1.7, stiffness = 42000, damping = 1600 },
		grip = { front = 0.21, rear = 0.2, handbrakeRear = 0.35 },
		brakeDecel = 35,
		maxSteer = 33,
		aero = { downforce = 0.000002, drag = 0.00017 },
		health = 1200,
		size = Vector3.new(7.4, 6.4, 18),
		wheelbase = 11.2,
		wheelInset = 0.6,
		wheelRadius = 1.45,
		color = Color3.fromRGB(40, 45, 55),
		asset = "BrandtKestrel",
	},
	VeranoTransitBus = {
		id = "VeranoTransitBus",
		displayName = "Verano Transit Bus",
		class = "Traffic",
		price = 0,
		mass = 1400,
		torqueCurve = curve(4200),
		idleRpm = 650,
		redline = 6800, -- the gearbox upshifts at 6200, so redline must be above it
		gearRatios = { 4.0, 2.4, 1.6, 1.15, 0.9 },
		finalDrive = 4.2,
		topSpeed = 96, -- 60 mph
		reverseSpeed = 20,
		drive = "RWD",
		suspension = { restLength = 1.6, stiffness = 125000, damping = 4600 },
		grip = { front = 0.2, rear = 0.2, handbrakeRear = 0.35 },
		brakeDecel = 28,
		maxSteer = 40,
		aero = { downforce = 0.000002, drag = 0.0002 },
		health = 2000,
		size = Vector3.new(8.5, 10, 40),
		wheelbase = 24,
		wheelInset = 0.7,
		wheelRadius = 1.7,
		color = Color3.fromRGB(230, 170, 40),
		asset = "VeranoTransitBus",
	},
	BoxVan = {
		id = "BoxVan",
		displayName = "Box Van",
		class = "Traffic",
		price = 0,
		mass = 700,
		torqueCurve = curve(2600),
		idleRpm = 700,
		redline = 6800, -- the gearbox upshifts at 6200, so redline must be above it
		gearRatios = { 3.8, 2.3, 1.5, 1.1, 0.85 },
		finalDrive = 4.0,
		topSpeed = 96, -- 60 mph
		reverseSpeed = 22,
		drive = "RWD",
		suspension = { restLength = 1.6, stiffness = 62000, damping = 2300 },
		grip = { front = 0.2, rear = 0.2, handbrakeRear = 0.35 },
		brakeDecel = 30,
		maxSteer = 36,
		aero = { downforce = 0.000002, drag = 0.0003 },
		health = 2000,
		size = Vector3.new(7.5, 9.5, 22),
		wheelbase = 13,
		wheelInset = 0.6,
		wheelRadius = 1.4,
		color = Color3.fromRGB(235, 235, 230),
		asset = "BoxVan",
	},
	-- Heist vehicles: the showroom's supercar and the ramp motorcycle. Neither is sold.
	CorsoVento = {
		id = "CorsoVento",
		displayName = "Lambardi Aventor",
		class = "Super",
		price = 0,
		mass = 340,
		torqueCurve = curve(1900),
		idleRpm = 950,
		redline = 7600,
		gearRatios = { 2.9, 1.95, 1.42, 1.1, 0.86, 0.68 },
		finalDrive = 3.3,
		topSpeed = 256, -- 160 mph
		reverseSpeed = 30,
		drive = "RWD",
		suspension = { restLength = 1.2, stiffness = 33000, damping = 1250 },
		grip = { front = 0.25, rear = 0.26, handbrakeRear = 0.35 },
		brakeDecel = 44,
		maxSteer = 32,
		aero = { downforce = 0.000004, drag = 0.00009 },
		health = 700,
		size = Vector3.new(7, 4.2, 15.6),
		wheelbase = 9.6,
		wheelInset = 0.55,
		wheelRadius = 1.2,
		color = Color3.fromRGB(232, 92, 32),
		asset = "CorsoVento",
	},
	KaitoRush = {
		id = "KaitoRush",
		displayName = "Kawasabi Ninjo",
		class = "Sports",
		price = 0,
		mass = 120,
		torqueCurve = curve(620),
		idleRpm = 1100,
		redline = 7600,
		gearRatios = { 2.8, 1.9, 1.4, 1.1, 0.88 },
		finalDrive = 3.6,
		topSpeed = 170,
		reverseSpeed = 14,
		drive = "RWD",
		suspension = { restLength = 1.3, stiffness = 12000, damping = 520 },
		grip = { front = 0.3, rear = 0.32, handbrakeRear = 0.4 },
		brakeDecel = 42,
		maxSteer = 34,
		aero = { downforce = 0.000002, drag = 0.0002 },
		health = 350,
		size = Vector3.new(3.6, 4.2, 8.4),
		wheelbase = 5.6,
		wheelInset = 0.2,
		wheelRadius = 1.15,
		color = Color3.fromRGB(38, 122, 88),
		bike = true,
		asset = "KaitoRush",
	},
	-- Phase 3: the armored van AI police send at Heat 5. Box Van running gear, 2.5x health.
	SWATVan = {
		id = "SWATVan",
		displayName = "Armored Van",
		class = "Police",
		price = 0,
		mass = 700,
		torqueCurve = curve(2600),
		idleRpm = 700,
		redline = 6800,
		gearRatios = { 3.8, 2.3, 1.5, 1.1, 0.85 },
		finalDrive = 4.0,
		topSpeed = 96,
		reverseSpeed = 22,
		drive = "RWD",
		suspension = { restLength = 1.6, stiffness = 62000, damping = 2300 },
		grip = { front = 0.2, rear = 0.2, handbrakeRear = 0.35 },
		brakeDecel = 30,
		maxSteer = 36,
		aero = { downforce = 0.000002, drag = 0.0003 },
		health = 5000,
		size = Vector3.new(7.5, 9.5, 22),
		wheelbase = 13,
		wheelInset = 0.6,
		wheelRadius = 1.4,
		color = Color3.fromRGB(35, 40, 55),
		asset = "SWATVan",
	},
}

-- The remodelled lineup (Tools.Kit_Cars_*): every body follows the proportions of a real type of car, so the older
-- cars take their new measurements here.
local function resize(id: string, size: Vector3, wheelbase: number, wheelRadius: number, wheel: string, color: Color3)
	local spec = Vehicles[id]
	spec.size, spec.wheelbase, spec.wheelRadius, spec.wheel, spec.color = size, wheelbase, wheelRadius, wheel, color
end
resize("CorsoVento", Vector3.new(7.25, 4.15, 17.1), 9.67, 1.27, "WheelY", Color3.fromRGB(232, 100, 28))
resize("HaldenBrawler", Vector3.new(6.98, 5.1, 17.8), 10.45, 1.31, "WheelStar", Color3.fromRGB(122, 47, 160))
resize("HaldenSentinel", Vector3.new(6.95, 5.3, 18.5), 10.45, 1.26, "WheelSteel", Color3.fromRGB(241, 242, 244))
resize("BrandtArlo", Vector3.new(6.5, 5.2, 15.3), 9.4, 1.2, "WheelStar", Color3.fromRGB(176, 31, 36))
resize("KaitoMino", Vector3.new(6.2, 5.2, 13.7), 9, 1.17, "WheelStar", Color3.fromRGB(194, 35, 31))
resize("BrandtKestrel", Vector3.new(7, 6.95, 17.4), 10.4, 1.48, "WheelSport", Color3.fromRGB(38, 40, 45))
resize("HaldenHauler", Vector3.new(7.6, 6.7, 20.2), 13, 1.66, "WheelTruck", Color3.fromRGB(176, 35, 31))
Vehicles.CorsoVento.price = 175000

type NewCar = {
	id: string,
	name: string,
	class: any,
	price: number,
	mass: number,
	torque: number,
	mph: number,
	grip: number,
	size: Vector3,
	wheelbase: number,
	r: number,
	wheel: string,
	color: Color3,
	fwd: boolean?,
	brake: number?,
	health: number?,
	travel: number?,
}

-- Springs and dampers are per kilo of the cars tuned by hand above.
local function add(c: NewCar)
	local fast = c.mph >= 140
	Vehicles[c.id] = {
		id = c.id,
		displayName = c.name,
		class = c.class,
		price = c.price,
		mass = c.mass,
		torqueCurve = curve(c.torque),
		idleRpm = if fast then 950 else 800,
		redline = if fast then 7600 else 6800,
		gearRatios = if fast then { 2.9, 1.95, 1.42, 1.1, 0.86, 0.68 } else { 3.1, 2.0, 1.42, 1.1, 0.86, 0.7 },
		finalDrive = if fast then 3.3 else 3.6,
		topSpeed = math.round(c.mph / 0.626),
		reverseSpeed = 30,
		drive = if c.fwd then "FWD" else "RWD",
		suspension = {
			restLength = c.travel or (if fast then 1.25 else 1.4),
			stiffness = c.mass * 93,
			damping = c.mass * 3.5,
		},
		grip = { front = c.grip, rear = c.grip + 0.01, handbrakeRear = 0.35 },
		brakeDecel = c.brake or (if fast then 42 else 36),
		maxSteer = 33,
		aero = {
			downforce = if fast then 0.000004 else 0.000002,
			drag = math.clamp(0.0002 - (c.mph - 90) * 0.0000015, 0.00008, 0.0002),
		},
		health = c.health or 800,
		size = c.size,
		wheelbase = c.wheelbase,
		wheelInset = 0.55,
		wheelRadius = c.r,
		color = c.color,
		wheel = c.wheel,
		asset = c.id,
	}
end

local rgb = Color3.fromRGB
-- Everyday
add({
	id = "KaitoSora",
	name = "Toyoda Camri",
	class = "Sedan",
	price = 8000,
	mass = 360,
	torque = 1300,
	mph = 112,
	grip = 0.2,
	size = Vector3.new(6.55, 5.1, 17.4),
	wheelbase = 10.1,
	r = 1.2,
	wheel = "WheelSport",
	color = rgb(201, 204, 210),
	fwd = true,
})
add({
	id = "KaitoHachi",
	name = "Toyoda Hachi-86",
	class = "Compact",
	price = 12000,
	mass = 270,
	torque = 850,
	mph = 116,
	grip = 0.19,
	size = Vector3.new(6.1, 4.95, 15),
	wheelbase = 8.57,
	r = 1.12,
	wheel = "WheelStar",
	color = rgb(241, 240, 234),
	health = 600,
})
add({
	id = "HaldenRidge",
	name = "Jeap Rangler",
	class = "SUV",
	price = 22000,
	mass = 470,
	torque = 1650,
	mph = 98,
	grip = 0.21,
	size = Vector3.new(6.8, 6.6, 15.5),
	wheelbase = 9.25,
	r = 1.6,
	wheel = "WheelTruck",
	color = rgb(217, 118, 26),
	health = 1100,
	travel = 1.7,
})
add({
	id = "TaxiCab",
	name = "Crown Vik Cab",
	class = "Traffic",
	price = 0,
	mass = 420,
	torque = 1250,
	mph = 108,
	grip = 0.2,
	size = Vector3.new(6.95, 5.3, 18.5),
	wheelbase = 10.45,
	r = 1.26,
	wheel = "WheelSteel",
	color = rgb(244, 184, 26),
	health = 900,
})
add({
	id = "Ambulance",
	name = "Ambulance",
	class = "Traffic",
	price = 0,
	mass = 700,
	torque = 2900,
	mph = 96,
	grip = 0.2,
	size = Vector3.new(7.5, 9.2, 22),
	wheelbase = 13,
	r = 1.5,
	wheel = "WheelSteel",
	color = rgb(244, 244, 241),
	health = 1800,
	brake = 32,
	travel = 1.6,
})
-- Muscle and sports
add({
	id = "HaldenStallion",
	name = "Fjord Mustango '67",
	class = "Muscle",
	price = 32000,
	mass = 390,
	torque = 1700,
	mph = 132,
	grip = 0.2,
	size = Vector3.new(6.6, 4.8, 16.9),
	wheelbase = 10,
	r = 1.26,
	wheel = "WheelStar",
	color = rgb(86, 92, 102),
	health = 900,
})
add({
	id = "KaitoTora",
	name = "Toyoda Supera",
	class = "Sports",
	price = 45000,
	mass = 360,
	torque = 1750,
	mph = 146,
	grip = 0.22,
	size = Vector3.new(6.6, 4.75, 16.4),
	wheelbase = 9.27,
	r = 1.23,
	wheel = "WheelStar",
	color = rgb(239, 122, 24),
})
add({
	id = "BrandtFalke",
	name = "BNW M-Four",
	class = "Sports",
	price = 48000,
	mass = 385,
	torque = 1850,
	mph = 146,
	grip = 0.225,
	size = Vector3.new(6.85, 5, 17),
	wheelbase = 10.22,
	r = 1.28,
	wheel = "WheelTen",
	color = rgb(42, 99, 200),
})
add({
	id = "KaitoRyujin",
	name = "Nissen GT-Arr",
	class = "Sports",
	price = 75000,
	mass = 400,
	torque = 2150,
	mph = 155,
	grip = 0.245,
	size = Vector3.new(6.85, 5, 16.9),
	wheelbase = 10,
	r = 1.29,
	wheel = "WheelTen",
	color = rgb(141, 146, 154),
})
add({
	id = "HaldenManta",
	name = "Chevrolay Corvetta",
	class = "Sports",
	price = 85000,
	mass = 365,
	torque = 2000,
	mph = 157,
	grip = 0.24,
	size = Vector3.new(6.95, 4.4, 16.6),
	wheelbase = 9.76,
	r = 1.27,
	wheel = "WheelY",
	color = rgb(242, 192, 20),
})
add({
	id = "ReinhardtNeun",
	name = "Porsha 992 RS",
	class = "Sports",
	price = 110000,
	mass = 345,
	torque = 1900,
	mph = 158,
	grip = 0.26,
	size = Vector3.new(6.75, 4.75, 16.1),
	wheelbase = 8.83,
	r = 1.27,
	wheel = "WheelTen",
	color = rgb(217, 220, 224),
})
-- Luxury and electric
add({
	id = "VoltraArc",
	name = "Tezla Model Ess",
	class = "Electric",
	price = 42000,
	mass = 430,
	torque = 2200,
	mph = 142,
	grip = 0.22,
	size = Vector3.new(6.95, 4.95, 17.7),
	wheelbase = 10.55,
	r = 1.29,
	wheel = "WheelSport",
	color = rgb(233, 231, 226),
})
add({
	id = "VoltraSlab",
	name = "Tezla Cybertruk",
	class = "Electric",
	price = 60000,
	mass = 560,
	torque = 2700,
	mph = 124,
	grip = 0.21,
	size = Vector3.new(7.6, 6.5, 19.6),
	wheelbase = 12.6,
	r = 1.66,
	wheel = "WheelDisc",
	color = rgb(180, 185, 192),
	health = 1600,
	travel = 1.6,
})
add({
	id = "HaldenBaron",
	name = "Cadilax Escalada",
	class = "SUV",
	price = 50000,
	mass = 540,
	torque = 2050,
	mph = 120,
	grip = 0.205,
	size = Vector3.new(7.4, 6.8, 19.2),
	wheelbase = 11.1,
	r = 1.54,
	wheel = "WheelDisc",
	color = rgb(23, 24, 28),
	health = 1300,
	travel = 1.6,
})
add({
	id = "BrandtRegent",
	name = "Mercadez S-Klass",
	class = "Luxury",
	price = 55000,
	mass = 430,
	torque = 1850,
	mph = 138,
	grip = 0.215,
	size = Vector3.new(6.85, 5.15, 18.9),
	wheelbase = 11.4,
	r = 1.3,
	wheel = "WheelDisc",
	color = rgb(23, 25, 30),
	health = 1000,
})
add({
	id = "AshcombeMonarch",
	name = "Rolls-Rois Fantom",
	class = "Luxury",
	price = 160000,
	mass = 540,
	torque = 2250,
	mph = 132,
	grip = 0.21,
	size = Vector3.new(7.2, 5.75, 20),
	wheelbase = 12.6,
	r = 1.44,
	wheel = "WheelDisc",
	color = rgb(32, 36, 58),
	health = 1400,
	travel = 1.6,
})
-- Supercars
add({
	id = "CorsoCuneo",
	name = "Lambardi Kuntash",
	class = "Super",
	price = 130000,
	mass = 335,
	torque = 1850,
	mph = 156,
	grip = 0.245,
	size = Vector3.new(7.1, 4.1, 15.3),
	wheelbase = 9.05,
	r = 1.22,
	wheel = "WheelStar",
	color = rgb(232, 92, 32),
	health = 700,
})
add({
	id = "VarroStrada",
	name = "Ferrano F8-T",
	class = "Super",
	price = 140000,
	mass = 335,
	torque = 1950,
	mph = 163,
	grip = 0.255,
	size = Vector3.new(7.05, 4.3, 16.5),
	wheelbase = 9.46,
	r = 1.25,
	wheel = "WheelY",
	color = rgb(200, 20, 26),
	health = 700,
})
add({
	id = "AldaneVelo",
	name = "McLarron 720",
	class = "Super",
	price = 155000,
	mass = 320,
	torque = 1950,
	mph = 166,
	grip = 0.26,
	size = Vector3.new(6.95, 4.3, 16.3),
	wheelbase = 9.62,
	r = 1.25,
	wheel = "WheelTen",
	color = rgb(240, 125, 18),
	health = 650,
})
add({
	id = "VarroQuaranta",
	name = "Ferrano F-Forty",
	class = "Super",
	price = 220000,
	mass = 300,
	torque = 1500,
	mph = 162,
	grip = 0.25,
	size = Vector3.new(7.1, 4.1, 15.7),
	wheelbase = 8.83,
	r = 1.22,
	wheel = "WheelStar",
	color = rgb(207, 26, 26),
	health = 650,
})
add({
	id = "ValmontSouverain",
	name = "Bugetti Chyron",
	class = "Super",
	price = 350000,
	mass = 410,
	torque = 2900,
	mph = 175,
	grip = 0.265,
	size = Vector3.new(7.3, 4.45, 16.3),
	wheelbase = 9.7,
	r = 1.3,
	wheel = "WheelY",
	color = rgb(28, 86, 184),
	health = 800,
	brake = 46,
})

-- The army's (Fort Gannet, and six stars). Nobody sells these.
add({
	id = "HaldenBulwark",
	name = "Humvie",
	class = "Military",
	price = 0,
	mass = 640,
	torque = 2700,
	mph = 98,
	grip = 0.22,
	size = Vector3.new(8.2, 7.2, 18),
	wheelbase = 11.6,
	r = 1.6,
	wheel = "WheelTruck",
	color = rgb(124, 130, 87),
	health = 3000,
	brake = 34,
	travel = 1.7,
})
add({
	id = "Juggernaut",
	name = "Juggernaut",
	class = "Military",
	price = 0,
	mass = 1500,
	torque = 6200,
	mph = 46,
	grip = 0.26,
	size = Vector3.new(12, 9, 25),
	wheelbase = 15,
	r = 1.7,
	wheel = "WheelTruck",
	color = rgb(115, 122, 82),
	health = 7000,
	brake = 34,
	travel = 1.4,
})
Vehicles.Juggernaut.tracks = true

-- Everything with wheels rides on soft springs with long travel. The springs give more and are longer by just as much, so
-- every car still stands as high as it did.
local SOFTER = 0.68
for _, spec in Vehicles do
	local spring = spec.suspension
	local sag = spec.mass * 196.2 / 4 / spring.stiffness
	spring.stiffness *= SOFTER
	spring.restLength += sag / SOFTER - sag
	spring.damping *= 0.95
end

-- Aircraft. size is the fuselage alone; top speed is in level flight. Nothing here is sold: they stand at Pelican Field,
-- on a few roofs and at Fort Gannet (Tools.BuildAircraft), and whoever climbs in flies.
type NewCraft = {
	id: string,
	name: string,
	class: any,
	mph: number,
	health: number,
	mass: number,
	size: Vector3,
	gear: number, -- between the front and the rear contact points
	clear: number, -- studs from the ground to the belly
	color: Color3,
	air: Flight.Air,
}
local function fly(c: NewCraft)
	add({
		id = c.id,
		name = c.name,
		class = c.class,
		price = 0,
		mass = c.mass,
		torque = 900,
		mph = c.mph,
		grip = 0.24,
		size = c.size,
		wheelbase = c.gear,
		r = c.clear,
		wheel = "WheelSteel",
		color = c.color,
		health = c.health,
		travel = 1.4,
	})
	Vehicles[c.id].air = c.air
end
local heli: Flight.Air = {
	kind = "heli",
	accel = 62,
	climb = 48,
	takeoff = 0,
	turn = 1.35,
	pitch = 0,
	bank = 0.5,
	span = 34,
}
fly({
	id = "HaldenHeron",
	name = "Halden Heron",
	class = "Aircraft",
	mph = 105,
	health = 1300,
	mass = 620,
	size = Vector3.new(7.4, 11.2, 22),
	gear = 12,
	clear = 1.2,
	color = rgb(196, 44, 40),
	air = heli,
})
fly({
	id = "HaldenWarden",
	name = "Halden Warden",
	class = "Military",
	mph = 118,
	health = 2600,
	mass = 760,
	size = Vector3.new(7.4, 11.2, 22),
	gear = 12,
	clear = 1.2,
	color = rgb(92, 99, 66),
	air = heli,
})
fly({
	id = "BrandtSwift",
	name = "Brandt Swift",
	class = "Aircraft",
	mph = 125,
	health = 900,
	mass = 420,
	size = Vector3.new(4.6, 10, 27),
	gear = 13,
	clear = 2.2,
	color = rgb(240, 242, 246),
	air = {
		kind = "plane",
		accel = 46,
		climb = 0,
		takeoff = 78,
		turn = 1,
		pitch = 1.1,
		bank = 0.85,
		span = 38,
		wing = { 9.3, -2, 5 },
	},
})
fly({
	id = "ValmontAzur",
	name = "Valmont Azur",
	class = "Aircraft",
	mph = 210,
	health = 1500,
	mass = 900,
	size = Vector3.new(6, 9.4, 46),
	gear = 22,
	clear = 2.3,
	color = rgb(244, 246, 250),
	air = {
		kind = "plane",
		accel = 62,
		climb = 0,
		takeoff = 115,
		turn = 0.72,
		pitch = 0.75,
		bank = 0.75,
		span = 44,
		wing = { 3.6, 4, 8 },
	},
})
fly({
	id = "HaldenWasp",
	name = "Halden Wasp",
	class = "Military",
	mph = 290,
	health = 2200,
	mass = 1000,
	size = Vector3.new(5.4, 9, 42),
	gear = 20,
	clear = 2.6,
	color = rgb(122, 130, 140),
	air = {
		kind = "plane",
		accel = 110,
		climb = 0,
		takeoff = 135,
		turn = 0.95,
		pitch = 1.15,
		bank = 1.25,
		span = 31,
		wing = { 5, 6, 13 },
	},
})

return Vehicles
