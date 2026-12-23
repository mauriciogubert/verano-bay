--!strict
-- Car specs (GAME_PROMPT 7.1 and Appendix A). Phase 1 added the three player graybox
-- cars; Phase 2 adds the traffic cars (Brandt Arlo and Halden Hauler are traffic-only
-- until the Phase 4 dealership; the bus and box van are always traffic-only).
-- Units: studs, studs/s, Roblox mass units. mph = studs/s * 0.626.
-- Gravity is 196.2 studs/s^2 (about 5.6 real g at 1 stud = 0.28 m), so grip
-- coefficients near 0.2 give about 1.1 real g of cornering.
-- aero values are accelerations: downforce and drag = coefficient * speed^2 studs/s^2.

export type TorquePoint = { rpm: number, torque: number }

export type VehicleSpec = {
	id: string,
	displayName: string,
	class: "Compact" | "Sedan" | "Pickup" | "Muscle" | "SUV" | "Sports" | "Super" | "Luxury" | "Electric" | "Police" | "Traffic",
	price: number, -- 0 = not sold
	rank: number,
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
		displayName = "Kaito Mino",
		class = "Compact",
		price = 0,
		rank = 1,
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
		displayName = "Halden Brawler",
		class = "Muscle",
		price = 28000,
		rank = 6,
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
		displayName = "Halden Sentinel",
		class = "Police",
		price = 0,
		rank = 0,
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
		displayName = "Brandt Arlo",
		class = "Sedan",
		price = 9000, -- sold from Phase 4
		rank = 2,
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
		displayName = "Halden Hauler",
		class = "Pickup",
		price = 14000, -- sold from Phase 4
		rank = 4,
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
		displayName = "Brandt Kestrel",
		class = "SUV",
		price = 35000,
		rank = 8,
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
		rank = 0,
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
		rank = 0,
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
		displayName = "Corso Vento",
		class = "Super",
		price = 0,
		rank = 0,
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
		displayName = "Kaito Rush",
		class = "Sports",
		price = 0,
		rank = 0,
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
		rank = 0,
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
resize("CorsoVento", Vector3.new(7.25, 4.25, 17.1), 9.64, 1.22, "WheelY", Color3.fromRGB(232, 100, 28))
resize("HaldenBrawler", Vector3.new(6.95, 5.1, 17.6), 10.4, 1.28, "WheelStar", Color3.fromRGB(122, 47, 160))
resize("HaldenSentinel", Vector3.new(6.95, 5.35, 18.4), 10.4, 1.24, "WheelSteel", Color3.fromRGB(241, 242, 244))
resize("BrandtArlo", Vector3.new(6.5, 5.2, 15.2), 9.4, 1.17, "WheelStar", Color3.fromRGB(176, 31, 36))
resize("KaitoMino", Vector3.new(6.2, 5.2, 13.6), 9, 1.14, "WheelStar", Color3.fromRGB(194, 35, 31))
resize("BrandtKestrel", Vector3.new(7, 7, 17.2), 10.3, 1.45, "WheelTen", Color3.fromRGB(38, 40, 45))
resize("HaldenHauler", Vector3.new(7.6, 6.7, 20.2), 13, 1.6, "WheelTruck", Color3.fromRGB(176, 35, 31))
Vehicles.CorsoVento.price, Vehicles.CorsoVento.rank = 175000, 16

type NewCar = {
	id: string,
	name: string,
	class: any,
	price: number,
	rank: number,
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
		rank = c.rank,
		mass = c.mass,
		torqueCurve = curve(c.torque),
		idleRpm = if fast then 950 else 800,
		redline = if fast then 7600 else 6800,
		gearRatios = if fast then { 2.9, 1.95, 1.42, 1.1, 0.86, 0.68 } else { 3.1, 2.0, 1.42, 1.1, 0.86, 0.7 },
		finalDrive = if fast then 3.3 else 3.6,
		topSpeed = math.round(c.mph / 0.626),
		reverseSpeed = 30,
		drive = if c.fwd then "FWD" else "RWD",
		suspension = { restLength = c.travel or (if fast then 1.25 else 1.4), stiffness = c.mass * 93, damping = c.mass * 3.5 },
		grip = { front = c.grip, rear = c.grip + 0.01, handbrakeRear = 0.35 },
		brakeDecel = c.brake or (if fast then 42 else 36),
		maxSteer = 33,
		aero = { downforce = if fast then 0.000004 else 0.000002, drag = math.clamp(0.0002 - (c.mph - 90) * 0.0000015, 0.00008, 0.0002) },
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
add({ id = "KaitoSora", name = "Kaito Sora", class = "Sedan", price = 8000, rank = 2, mass = 360, torque = 1300, mph = 112, grip = 0.2, size = Vector3.new(6.55, 5.15, 17.3), wheelbase = 10, r = 1.17, wheel = "WheelTen", color = rgb(201, 204, 210), fwd = true })
add({ id = "KaitoHachi", name = "Kaito Hachi", class = "Compact", price = 12000, rank = 3, mass = 270, torque = 850, mph = 116, grip = 0.19, size = Vector3.new(6.1, 4.95, 15), wheelbase = 8.57, r = 1.1, wheel = "WheelStar", color = rgb(241, 240, 234), health = 600 })
add({ id = "HaldenRidge", name = "Halden Ridge", class = "SUV", price = 22000, rank = 5, mass = 470, torque = 1650, mph = 98, grip = 0.21, size = Vector3.new(6.8, 6.6, 15.4), wheelbase = 9.2, r = 1.55, wheel = "WheelTruck", color = rgb(217, 118, 26), health = 1100, travel = 1.7 })
add({ id = "TaxiCab", name = "City Cab", class = "Traffic", price = 0, rank = 0, mass = 420, torque = 1250, mph = 108, grip = 0.2, size = Vector3.new(6.95, 5.35, 18.4), wheelbase = 10.4, r = 1.24, wheel = "WheelSteel", color = rgb(244, 184, 26), health = 900 })
add({ id = "Ambulance", name = "Ambulance", class = "Traffic", price = 0, rank = 0, mass = 700, torque = 2900, mph = 96, grip = 0.2, size = Vector3.new(7.5, 9.2, 22), wheelbase = 13, r = 1.45, wheel = "WheelSteel", color = rgb(244, 244, 241), health = 1800, brake = 32, travel = 1.6 })
-- Muscle and sports
add({ id = "HaldenStallion", name = "Halden Stallion '67", class = "Muscle", price = 32000, rank = 7, mass = 390, torque = 1700, mph = 132, grip = 0.2, size = Vector3.new(6.6, 4.85, 16.7), wheelbase = 9.8, r = 1.24, wheel = "WheelStar", color = rgb(86, 92, 102), health = 900 })
add({ id = "KaitoTora", name = "Kaito Tora", class = "Sports", price = 45000, rank = 9, mass = 360, torque = 1750, mph = 146, grip = 0.22, size = Vector3.new(6.55, 4.8, 16.1), wheelbase = 9.12, r = 1.2, wheel = "WheelStar", color = rgb(239, 122, 24) })
add({ id = "BrandtFalke", name = "Brandt Falke", class = "Sports", price = 48000, rank = 9, mass = 385, torque = 1850, mph = 146, grip = 0.225, size = Vector3.new(6.8, 5.05, 17), wheelbase = 10.2, r = 1.26, wheel = "WheelTen", color = rgb(42, 99, 200) })
add({ id = "KaitoRyujin", name = "Kaito Ryujin", class = "Sports", price = 75000, rank = 11, mass = 400, torque = 2150, mph = 155, grip = 0.245, size = Vector3.new(6.85, 5, 16.8), wheelbase = 9.93, r = 1.26, wheel = "WheelTen", color = rgb(141, 146, 154) })
add({ id = "HaldenManta", name = "Halden Manta", class = "Sports", price = 85000, rank = 12, mass = 365, torque = 2000, mph = 157, grip = 0.24, size = Vector3.new(6.95, 4.4, 16.5), wheelbase = 9.73, r = 1.24, wheel = "WheelY", color = rgb(242, 192, 20) })
add({ id = "ReinhardtNeun", name = "Reinhardt Neun RS", class = "Sports", price = 110000, rank = 13, mass = 345, torque = 1900, mph = 158, grip = 0.26, size = Vector3.new(6.75, 4.75, 16.1), wheelbase = 8.78, r = 1.24, wheel = "WheelTen", color = rgb(217, 220, 224) })
-- Luxury and electric
add({ id = "VoltraArc", name = "Voltra Arc", class = "Electric", price = 42000, rank = 8, mass = 430, torque = 2200, mph = 142, grip = 0.22, size = Vector3.new(6.95, 5, 17.6), wheelbase = 10.5, r = 1.26, wheel = "WheelDisc", color = rgb(233, 231, 226) })
add({ id = "VoltraSlab", name = "Voltra Slab", class = "Electric", price = 60000, rank = 10, mass = 560, torque = 2700, mph = 124, grip = 0.21, size = Vector3.new(7.6, 6.5, 19.6), wheelbase = 12.6, r = 1.6, wheel = "WheelDisc", color = rgb(180, 185, 192), health = 1600, travel = 1.6 })
add({ id = "HaldenBaron", name = "Halden Baron", class = "SUV", price = 50000, rank = 9, mass = 540, torque = 2050, mph = 120, grip = 0.205, size = Vector3.new(7.4, 6.8, 19), wheelbase = 11, r = 1.5, wheel = "WheelY", color = rgb(23, 24, 28), health = 1300, travel = 1.6 })
add({ id = "BrandtRegent", name = "Brandt Regent", class = "Luxury", price = 55000, rank = 10, mass = 430, torque = 1850, mph = 138, grip = 0.215, size = Vector3.new(6.85, 5.2, 18.6), wheelbase = 11.3, r = 1.28, wheel = "WheelDisc", color = rgb(23, 25, 30), health = 1000 })
add({ id = "AshcombeMonarch", name = "Ashcombe Monarch", class = "Luxury", price = 160000, rank = 15, mass = 540, torque = 2250, mph = 132, grip = 0.21, size = Vector3.new(7.2, 5.75, 19.8), wheelbase = 12.4, r = 1.42, wheel = "WheelDisc", color = rgb(32, 36, 58), health = 1400, travel = 1.6 })
-- Supercars
add({ id = "CorsoCuneo", name = "Corso Cuneo", class = "Super", price = 130000, rank = 14, mass = 335, torque = 1850, mph = 156, grip = 0.245, size = Vector3.new(7, 4.42, 15.6), wheelbase = 9.6, r = 1.2, wheel = "WheelStar", color = rgb(232, 92, 32), health = 700 })
add({ id = "VarroStrada", name = "Varro Strada", class = "Super", price = 140000, rank = 14, mass = 335, torque = 1950, mph = 163, grip = 0.255, size = Vector3.new(7.05, 4.3, 16.5), wheelbase = 9.46, r = 1.22, wheel = "WheelY", color = rgb(200, 20, 26), health = 700 })
add({ id = "AldaneVelo", name = "Aldane Velo", class = "Super", price = 155000, rank = 15, mass = 320, torque = 1950, mph = 166, grip = 0.26, size = Vector3.new(6.95, 4.3, 16.2), wheelbase = 9.53, r = 1.2, wheel = "WheelTen", color = rgb(240, 125, 18), health = 650 })
add({ id = "VarroQuaranta", name = "Varro Quaranta", class = "Super", price = 220000, rank = 17, mass = 300, torque = 1500, mph = 162, grip = 0.25, size = Vector3.new(7.05, 4.25, 15.9), wheelbase = 8.75, r = 1.2, wheel = "WheelStar", color = rgb(207, 26, 26), health = 650 })
add({ id = "ValmontSouverain", name = "Valmont Souverain", class = "Super", price = 350000, rank = 20, mass = 410, torque = 2900, mph = 175, grip = 0.265, size = Vector3.new(7.3, 4.45, 16.3), wheelbase = 9.68, r = 1.27, wheel = "WheelY", color = rgb(28, 86, 184), health = 800, brake = 46 })

-- The army's (Fort Gannet, and six stars). Nobody sells these.
add({ id = "HaldenBulwark", name = "Halden Bulwark", class = "Military", price = 0, rank = 0, mass = 640, torque = 2700, mph = 98, grip = 0.22, size = Vector3.new(8.2, 7.2, 18), wheelbase = 11.6, r = 1.6, wheel = "WheelTruck", color = rgb(124, 130, 87), health = 3000, brake = 34, travel = 1.7 })
add({ id = "Juggernaut", name = "Juggernaut", class = "Military", price = 0, rank = 0, mass = 1500, torque = 6200, mph = 46, grip = 0.26, size = Vector3.new(12, 9, 25), wheelbase = 15, r = 1.7, wheel = "WheelTruck", color = rgb(115, 122, 82), health = 7000, brake = 34, travel = 1.4 });
Vehicles.Juggernaut.tracks = true

return Vehicles
