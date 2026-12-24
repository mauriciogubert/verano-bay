--!strict
-- The sounds of vehicles: an engine of its own for every car in Config/Vehicles (a low and a high loop that
-- VehicleFxController crossfades and pitches by rpm), its horn, starting and stopping, and what cars do to each other.
--   Loop volumes are a target loudness over the recording's measured average; profile volumes over its loudest moment.

local Sounds = require(script.Parent)

export type Engine = {
	low: Sounds.Loop,
	high: Sounds.Loop,
	lowPitch: { number }, -- playback speed at 0 rpm, and what the redline adds to it
	highPitch: { number },
	horn: Sounds.Loop,
	hornPitch: number,
	start: Sounds.Profile,
	stop: Sounds.Profile,
	shiftPitch: number?, -- nil: no gearbox to hear
	backfire: boolean,
	turbo: boolean,
	airBrake: boolean,
	tracks: boolean,
}

local function loop(id: number, volume: number, from: number, to: number): Sounds.Loop
	return { id = id, volume = volume, from = from, to = to, reach = "street" }
end

-- The recordings the engines are made of.
local cadillac = loop(9112945231, 2.4, 0.6, 8.2) -- 1964 Cadillac 2
local jaguar = loop(9112952489, 0.75, 2.2, 4.4) -- 1965 Jaguar E- Type Car Colds Starts 3
local boatStart = loop(9119612193, 1.1, 3.2, 8.2) -- Stealth Boat Ignition 7 (the running part)
local boatSoft = loop(9119608754, 3, 1.8, 6.8) -- Stealth Boat 1
local boatDeep = loop(9119608926, 2.1, 0.8, 3.6) -- Stealth Boat 5
local dieselIdle = loop(9112974242, 0.7, 0.6, 3.6) -- 1982 Diesel Dump Truck 1
local dieselPull = loop(9112971817, 1, 2.6, 7.8) -- 1982 Diesel Dump Truck 3
local mack = loop(9116364207, 1.7, 1.4, 3.8) -- Mack Truck 3
local jetCar = loop(9116926097, 1.2, 1.5, 6.5) -- Mini Jet Car 1
local kawasakiIdle = loop(9114897619, 4, 0.3, 1.65) -- Kawasaki Z1000Z1- R Motorcycle 2
local kawasakiRev = loop(9114897638, 4.5, 2.5, 3.8) -- Kawasaki Z1000Z1- R Motorcycle 3
local servo = loop(9118971654, 0.6, 1.5, 7.5) -- Servo Motor Boeing B- 17 Flying Fortress 2
local whir = loop(9116979302, 0.9, 0.5, 5.2) -- Motor Sounds Small Whirring Bursts Whining 4

local function horn(id: number, volume: number, from: number, to: number): Sounds.Loop
	return { id = id, volume = volume, from = from, to = to, reach = "loud" }
end

local carHorn = horn(9113018951, 2, 0.6, 1.1) -- 2007 Dodge Charger Horn Honking 10
local truckHorn = horn(9114075649, 1.6, 0.7, 1.6) -- Diesel Truck Horn Air Horn Exterior 4
local busHorn = horn(9114075424, 2.4, 0.6, 1.9) -- Diesel Truck Horn Air Horn Exterior 2
local bikeHorn = horn(9120383455, 2, 0.2, 0.8) -- Vehicle Horn Honk European Buzzing Whine 3

local function once(layers: { Sounds.Layer }, seconds: number, reach: string, voices: number?): Sounds.Profile
	return { layers = layers, seconds = seconds, reach = reach, voices = voices or 3 }
end

local startCar = once({
	{ id = 9125345260, volume = 1.2, from = 0.5, to = 2.6 }, -- 1987 Jeep Wrangler Engine Start Cu Short Idl
}, 2.3, "street")
local startV8 = once({
	{ id = 9119612193, volume = 1.8, from = 1, to = 3.2 }, -- Stealth Boat Ignition 7
}, 2.4, "street")
local startExotic = once({
	{ id = 9112952102, volume = 1.6, from = 0.36, to = 1.7 }, -- 1965 Jaguar E- Type Car Colds Starts 1
}, 1.5, "street")
local startDiesel = once({
	{ id = 9112972367, volume = 1.2, from = 5.9, to = 7.2 }, -- 1982 Diesel Dump Truck 5
}, 1.7, "street")
local startElectric = once({
	{ id = 9116993890, volume = 0.8, pitch = 1.8, from = 0.64, to = 2.4 }, -- Motor Wind Up 4
}, 1.1, "near")
local startBike = once({
	{ id = 9125609319, volume = 4, from = 0.1, to = 1.2 }, -- Honda Elite Scooter Failed Starts Whining Wh
}, 1.2, "street")

local stopCar = once({
	{ id = 9125346573, volume = 5, from = 2.6, to = 4.2 }, -- 1988 Chevy Pickup Truck Rough Start Turn Off
}, 1.7, "street")
local stopDiesel = once({
	-- 1988 Chevy Pickup Truck Rough Start Turn Off
	{ id = 9125346573, volume = 6, pitch = 0.75, from = 2.6, to = 4.2 },
}, 2.2, "street")
local stopElectric = once({
	{ id = 9116995981, volume = 3, pitch = 1.6, from = 3.6, to = 5.7 }, -- Motor Wind Up And Down 12
}, 1.4, "near")

type Family = {
	low: Sounds.Loop,
	high: Sounds.Loop,
	lowPitch: { number },
	highPitch: { number },
	horn: Sounds.Loop,
	start: Sounds.Profile,
	stop: Sounds.Profile,
	shiftPitch: number?,
	backfire: boolean?,
	turbo: boolean?,
	airBrake: boolean?,
	tracks: boolean?,
}

local function family(
	low: Sounds.Loop,
	high: Sounds.Loop,
	lowPitch: { number },
	highPitch: { number },
	start: Sounds.Profile
): Family
	return {
		low = low,
		high = high,
		lowPitch = lowPitch,
		highPitch = highPitch,
		horn = carHorn,
		start = start,
		stop = stopCar,
		shiftPitch = 1,
	}
end

local muscle = family(cadillac, jaguar, { 0.8, 0.75 }, { 0.45, 0.8 }, startV8)
muscle.backfire = true
local cruiser = family(boatStart, jaguar, { 0.7, 0.8 }, { 0.5, 0.75 }, startV8)
local everyday = family(boatSoft, jaguar, { 0.75, 0.85 }, { 0.7, 0.9 }, startCar)
local turbo = family(boatDeep, jetCar, { 0.85, 1 }, { 0.8, 1.5 }, startExotic)
turbo.backfire, turbo.turbo = true, true
local exotic = family(mack, jaguar, { 0.55, 0.9 }, { 0.9, 1.35 }, startExotic)
exotic.backfire = true
local exoticRaw = family(mack, jetCar, { 0.55, 0.9 }, { 0.8, 1.5 }, startExotic)
exoticRaw.backfire = true
local exoticDeep = family(cadillac, mack, { 0.75, 0.95 }, { 0.65, 0.9 }, startV8)
exoticDeep.backfire = true
local diesel = family(dieselIdle, dieselPull, { 0.65, 0.7 }, { 0.65, 0.7 }, startDiesel)
diesel.horn, diesel.stop, diesel.shiftPitch = truckHorn, stopDiesel, 0.65
local bus = table.clone(diesel)
bus.horn, bus.airBrake = busHorn, true
local truck = table.clone(diesel)
truck.airBrake = true
local electric = family(servo, whir, { 0.8, 1.4 }, { 0.9, 1.5 }, startElectric)
electric.stop, electric.shiftPitch = stopElectric, nil
local bike = family(kawasakiIdle, kawasakiRev, { 0.85, 0.9 }, { 0.85, 0.9 }, startBike)
bike.horn, bike.shiftPitch, bike.backfire = bikeHorn, 1.5, true
local tank = table.clone(diesel)
tank.lowPitch, tank.highPitch, tank.tracks = { 0.45, 0.35 }, { 0.5, 0.45 }, true

-- A family at this car's own pitch, through its own equaliser (lows, mids, highs), this much louder or quieter.
local function car(base: Family, tune: number, eq: Sounds.Eq, gain: number?, hornPitch: number?): Engine
	local function own(source: Sounds.Loop): Sounds.Loop
		local out = table.clone(source)
		out.volume *= gain or 1
		out.eq = eq
		return out
	end
	return {
		low = own(base.low),
		high = own(base.high),
		lowPitch = { base.lowPitch[1] * tune, base.lowPitch[2] * tune },
		highPitch = { base.highPitch[1] * tune, base.highPitch[2] * tune },
		horn = base.horn,
		hornPitch = hornPitch or 1,
		start = base.start,
		stop = base.stop,
		shiftPitch = base.shiftPitch,
		backfire = base.backfire == true,
		turbo = base.turbo == true,
		airBrake = base.airBrake == true,
		tracks = base.tracks == true,
	}
end

local Engines = {}

local vehicles: { [string]: Engine } = {
	-- Muscle and big V8s
	HaldenBrawler = car(muscle, 0.93, { 5, 0, -7 }, 1.1, 0.9),
	HaldenStallion = car(muscle, 1.12, { 2, 3, -3 }, 1.05, 1.08),
	HaldenManta = car(muscle, 1.32, { 0, 2, 1 }, 1, 1.05),
	BrandtKestrel = car(muscle, 0.68, { 4, -1, -8 }, 0.9, 0.86),
	HaldenBaron = car(muscle, 0.82, { 3, -4, -11 }, 0.8, 0.82),
	HaldenSentinel = car(cruiser, 1.12, { 2, 1, -4 }),
	TaxiCab = car(cruiser, 0.9, { -1, 1, -9 }, 0.85, 1.12),
	-- Everyday and luxury
	KaitoSora = car(everyday, 1, { -2, -1, -8 }, 0.85, 1.1),
	BrandtArlo = car(everyday, 1.15, { 0, 2, -4 }, 0.9, 1.15),
	KaitoMino = car(everyday, 1.36, { -5, 2, -2 }, 0.9, 1.3),
	HaldenRidge = car(everyday, 0.84, { 4, 3, -6 }, 1.05, 0.95),
	BrandtRegent = car(everyday, 0.8, { 0, -5, -14 }, 0.7, 0.85),
	AshcombeMonarch = car(everyday, 0.67, { 2, -6, -17 }, 0.6, 0.75),
	-- Turbocharged
	KaitoHachi = car(turbo, 1.2, { -3, 3, 0 }, 0.95, 1.22),
	KaitoTora = car(turbo, 0.92, { 3, 0, -1 }, 1, 1.05),
	KaitoRyujin = car(turbo, 1.04, { 0, 3, 2 }, 1.05, 1),
	BrandtFalke = car(turbo, 0.82, { 3, -2, -3 }, 1, 0.94),
	-- Supercars
	ReinhardtNeun = car(exotic, 0.86, { -2, 5, -1 }, 1, 1.18),
	CorsoVento = car(exotic, 1, { -4, 1, 4 }, 1.1, 1),
	CorsoCuneo = car(exoticDeep, 1.05, { 0, 3, 1 }, 1.1, 0.96),
	VarroStrada = car(exoticRaw, 1.25, { -7, 1, 5 }, 1.05, 1.06),
	VarroQuaranta = car(exoticRaw, 0.95, { -5, 5, 0 }, 1.1, 1.12),
	AldaneVelo = car(exotic, 1.22, { -8, -1, 3 }, 1, 1.03),
	ValmontSouverain = car(exoticDeep, 0.8, { 5, 0, 1 }, 1.1, 0.9),
	-- Electric
	VoltraArc = car(electric, 1.2, { -10, -2, 2 }, 1.3, 1.2),
	VoltraSlab = car(electric, 0.82, { -4, 1, -2 }, 1.5, 0.9),
	-- Diesels
	HaldenHauler = car(diesel, 1.4, { 1, 0, -3 }, 0.9, 1.15),
	BoxVan = car(diesel, 0.95, { -2, 2, -5 }, 0.95, 1.08),
	Ambulance = car(diesel, 1.16, { -1, 1, -2 }, 0.95, 1.2),
	SWATVan = car(truck, 0.94, { 2, 0, -6 }, 1.1, 0.92),
	VeranoTransitBus = car(bus, 0.78, { 5, -2, -9 }, 1.1),
	HaldenBulwark = car(truck, 0.74, { 3, 4, -3 }, 1.15, 0.85),
	Juggernaut = car(tank, 1, { 6, 0, -8 }, 1.3, 0.7),
	-- Motorbike
	KaitoRush = car(bike, 1.1, { -8, 3, 3 }, 0.9),
}

Engines.vehicles = vehicles

function Engines.of(id: string): Engine
	return vehicles[id] or vehicles.BrandtArlo
end

Engines.door = once({
	{ id = 9113205539, volume = 6 }, -- Audi Car Door Movement Opening Closing 5 (opening)
	-- 1988 Chevy Pickup Truck Door Slam Failed Sta
	{ id = 9125346330, volume = 2.3, from = 0.18, to = 0.95, delay = 0.55 },
}, 1.4, "near", 4)
Engines.shift = once({
	{ id = 9116321193, volume = 5 }, -- Locking Wrench 9
	{ id = 9116320859, volume = 4, pitch = 0.75, delay = 0.07 }, -- Locking Wrench 2
}, 0.8, "near", 2)
Engines.backfire = {
	layers = {
		{ id = 9120068543, volume = 3, pitch = 0.8 }, -- Tire Drop Hard Packed Snow 2
		{ id = 9116363184, volume = 4, pitch = 0.7 }, -- Mack Truck 2
		{ id = 9116363186, volume = 4.5, pitch = 0.8 }, -- Mack Truck 1
	},
	seconds = 0.7,
	reach = "street",
	pick = true,
	jitter = 0.15,
	voices = 3,
} :: Sounds.Profile
Engines.blowOff = once({
	{ id = 9116495722, volume = 5, pitch = 2.2, to = 0.9 }, -- Medium Pressure Air Release 2
}, 0.5, "near", 2)
Engines.handbrake = once({
	{ id = 9118045851, volume = 2.5, from = 0.18, to = 0.65 }, -- Ratchet Wrench Gear Winding 10
}, 0.5, "near", 1)
Engines.airBrake = once({
	{ id = 9116495722, volume = 6, to = 1.6 }, -- Medium Pressure Air Release 2
}, 1.7, "near", 1)

Engines.crashLight = once({
	{ id = 9116516976, volume = 3, from = 0.48 }, -- Metal Auto Impacts 14
	{ id = 9113215854, volume = 0.9, from = 0.06 }, -- Auto Suspension Impacts 1
}, 3.2, "loud", 4)
Engines.crashMedium = once({
	{ id = 9126155941, volume = 3, from = 0.62 }, -- Vehicle Bottom Out Undercarriage Scrape Bump
	{ id = 9116546358, volume = 2.6, from = 0.16 }, -- Metal Crash 3
}, 4.5, "loud", 3)
Engines.crashHeavy = once({
	{ id = 9116546325, volume = 2.6, pitch = 0.85, from = 0.18 }, -- Metal Crash 1
	{ id = 9117375948, volume = 2.4, from = 0.12 }, -- Pipe Crash Concrete 1
	{ id = 9119907517, volume = 1.6, pitch = 0.8, from = 0.16 }, -- Table Crash 2
}, 6, "loud", 2)
Engines.glass = once({
	{ id = 9118763003, volume = 1.4, from = 0.98, to = 2.4 }, -- Safety Glass 1
	{ id = 9114604754, volume = 1.5, pitch = 1.5, from = 0.32, delay = 0.08 }, -- Glasses Rattle 8
}, 3.4, "street", 2)
Engines.panel = once({
	{ id = 9118201896, volume = 1.1, from = 0.18 }, -- Robot Debris Metal Parts Target Drone 2
}, 4.3, "street", 2)
Engines.wheelLost = once({
	{ id = 9120068543, volume = 2.5 }, -- Tire Drop Hard Packed Snow 2
	{ id = 9118201789, volume = 0.9, delay = 0.08 }, -- Robot Debris Metal Parts Target Drone 1
	{ id = 9120068543, volume = 1.5, pitch = 1.2, delay = 0.65 }, -- Tire Drop Hard Packed Snow 2
}, 1.8, "street", 2)

Engines.chirp = once({
	{ id = 9113718962, volume = 3, from = 0.18 }, -- Car Alarm Chirp 1
}, 0.5, "street", 3)
Engines.fob = once({
	{ id = 9116322127, volume = 2.5 }, -- Locking Wrench 20
}, 0.5, "close", 1)
Engines.wire = {
	layers = {
		{ id = 9118067763, volume = 2, pitch = 1.7, to = 0.6 }, -- Reactor Ignition Large Electrical Zaps 5
		{ id = 9116177544, volume = 1.6 }, -- Keys Movement 10
		{ id = 9116322127, volume = 4, pitch = 1.3 }, -- Locking Wrench 20
	},
	seconds = 1.1,
	reach = "close",
	pick = true,
	jitter = 0.12,
	voices = 2,
} :: Sounds.Profile
Engines.whoop = once({
	{ id = 9119159510, volume = 2.5 }, -- Siren Blat 1
}, 1.3, "loud", 3)

-- A tyre shot or spiked (Medium Pressure Air Release 2).
Engines.tireHit = once({
	{ id = 9116495722, volume = 7, pitch = 1.3, from = 0.2, to = 1.4 },
}, 1, "near", 2)

-- Tyres sliding (Vehicle Skids Long Heavy Tire Squeal 4), and a siren rising and falling (Siren Variety 3).
Engines.squeal = { id = 9120399191, volume = 4.5, pitch = 1.25, from = 1.9, to = 4.1, reach = "street" } :: Sounds.Loop
Engines.siren = { id = 9119164114, volume = 1.4, from = 0.72, to = 2, reach = "loud" } :: Sounds.Loop
-- A car alarm, going off (Alarm Master 13).
Engines.alarm = { id = 9113088625, volume = 4, from = 1.06, to = 4.55, reach = "loud" } :: Sounds.Loop
-- Bodywork dragging along the road (Metal Scrape Dragging Car Hood Across Asphal).
Engines.scrape = { id = 9125686374, volume = 1.2, from = 0.3, to = 3.3, reach = "street" } :: Sounds.Loop
-- A tank's tracks (Ratchet Wrench Gear Winding 8).
Engines.tracks = { id = 9118045862, volume = 3.5, from = 0.2, to = 3.6, reach = "street" } :: Sounds.Loop
-- A hurt engine steaming (Medium Pressure Air Release 2), and one on fire (Fire Sheet 2).
Engines.hiss = { id = 9116495722, volume = 7, pitch = 1.3, from = 0.2, to = 3, reach = "near" } :: Sounds.Loop
Engines.fire = { id = 9114438768, volume = 1.6, from = 0.6, to = 2.4, reach = "street" } :: Sounds.Loop
-- The warning in a police helicopter that has been hit (Alarm Buzzer 3).
Engines.heliWarning = { id = 9113087520, volume = 3, from = 0.45, to = 1.7, reach = "loud" } :: Sounds.Loop

return Engines
