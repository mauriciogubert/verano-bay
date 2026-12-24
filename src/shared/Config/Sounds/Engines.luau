--!strict
-- The sounds of engines: one of its own for every car in Config/Vehicles (a low and a high loop that
-- VehicleFxController crossfades and pitches by rpm), starting and stopping, and what the exhaust does.
--   Loop volumes are a target loudness over the recording's measured average; profile volumes over its loudest moment.

local Sounds = require(script.Parent)

export type Engine = {
	low: Sounds.Loop,
	high: Sounds.Loop,
	lowPitch: { number }, -- playback speed at 0 rpm, and what the redline adds to it
	highPitch: { number },
	start: Sounds.Profile,
	stop: Sounds.Profile,
	backfire: boolean,
	turbo: boolean,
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
local rotor = loop(9113417759, 0.9, 1.4, 6) -- Bell Huey Helicopter Rises For Takeoff 2 (turning evenly)
local whir = loop(9116979302, 0.9, 0.5, 5.2) -- Motor Sounds Small Whirring Bursts Whining 4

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
	start: Sounds.Profile,
	stop: Sounds.Profile,
	backfire: boolean?,
	turbo: boolean?,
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
		start = start,
		stop = stopCar,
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
diesel.stop = stopDiesel
local electric = family(servo, whir, { 0.8, 1.4 }, { 0.9, 1.5 }, startElectric)
electric.stop = stopElectric
local bike = family(kawasakiIdle, kawasakiRev, { 0.85, 0.9 }, { 0.85, 0.9 }, startBike)
bike.backfire = true
local tank = table.clone(diesel)
tank.lowPitch, tank.highPitch = { 0.45, 0.35 }, { 0.5, 0.45 }

-- A family at this car's own pitch, through its own equaliser (lows, mids, highs), this much louder or quieter.
local function car(base: Family, tune: number, eq: Sounds.Eq, gain: number?): Engine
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
		start = base.start,
		stop = base.stop,
		backfire = base.backfire == true,
		turbo = base.turbo == true,
	}
end

-- Aircraft are heard from much further away.
local function craft(base: Family, tune: number, eq: { number }, gain: number): Engine
	local engine = car(base, tune, eq, gain)
	engine.low.reach, engine.high.reach = "loud", "loud"
	return engine
end
local blades = family(rotor, rotor, { 0.45, 0.6 }, { 0.5, 0.55 }, startElectric)
local propeller = family(boatDeep, mack, { 1, 0.9 }, { 0.9, 0.85 }, startV8)
local jet = family(jetCar, jetCar, { 0.45, 0.4 }, { 0.42, 0.5 }, startElectric)
blades.stop, jet.stop = stopElectric, stopElectric

local Engines = {}

local vehicles: { [string]: Engine } = {
	-- Muscle and big V8s
	HaldenBrawler = car(muscle, 0.93, { 5, 0, -7 }, 1.1),
	HaldenStallion = car(muscle, 1.12, { 2, 3, -3 }, 1.05),
	HaldenManta = car(muscle, 1.32, { 0, 2, 1 }),
	BrandtKestrel = car(muscle, 0.68, { 4, -1, -8 }, 0.9),
	HaldenBaron = car(muscle, 0.82, { 3, -4, -11 }, 0.8),
	HaldenSentinel = car(cruiser, 1.12, { 2, 1, -4 }),
	TaxiCab = car(cruiser, 0.9, { -1, 1, -9 }, 0.85),
	-- Everyday and luxury
	KaitoSora = car(everyday, 1, { -2, -1, -8 }, 0.85),
	BrandtArlo = car(everyday, 1.15, { 0, 2, -4 }, 0.9),
	KaitoMino = car(everyday, 1.36, { -5, 2, -2 }, 0.9),
	HaldenRidge = car(everyday, 0.84, { 4, 3, -6 }, 1.05),
	BrandtRegent = car(everyday, 0.8, { 0, -5, -14 }, 0.7),
	AshcombeMonarch = car(everyday, 0.67, { 2, -6, -17 }, 0.6),
	-- Turbocharged
	KaitoHachi = car(turbo, 1.2, { -3, 3, 0 }, 0.95),
	KaitoTora = car(turbo, 0.92, { 3, 0, -1 }),
	KaitoRyujin = car(turbo, 1.04, { 0, 3, 2 }, 1.05),
	BrandtFalke = car(turbo, 0.82, { 3, -2, -3 }),
	-- Supercars
	ReinhardtNeun = car(exotic, 0.86, { -2, 5, -1 }),
	CorsoVento = car(exotic, 1, { -4, 1, 4 }, 1.1),
	CorsoCuneo = car(exoticDeep, 1.05, { 0, 3, 1 }, 1.1),
	VarroStrada = car(exoticRaw, 1.25, { -7, 1, 5 }, 1.05),
	VarroQuaranta = car(exoticRaw, 0.95, { -5, 5, 0 }, 1.1),
	AldaneVelo = car(exotic, 1.22, { -8, -1, 3 }),
	ValmontSouverain = car(exoticDeep, 0.8, { 5, 0, 1 }, 1.1),
	-- Electric
	VoltraArc = car(electric, 1.2, { -10, -2, 2 }, 1.3),
	VoltraSlab = car(electric, 0.82, { -4, 1, -2 }, 1.5),
	-- Diesels
	HaldenHauler = car(diesel, 1.4, { 1, 0, -3 }, 0.9),
	BoxVan = car(diesel, 0.95, { -2, 2, -5 }, 0.95),
	Ambulance = car(diesel, 1.16, { -1, 1, -2 }, 0.95),
	SWATVan = car(diesel, 0.94, { 2, 0, -6 }, 1.1),
	VeranoTransitBus = car(diesel, 0.78, { 5, -2, -9 }, 1.1),
	HaldenBulwark = car(diesel, 0.74, { 3, 4, -3 }, 1.15),
	Juggernaut = car(tank, 1, { 6, 0, -8 }, 1.3),
	-- Aircraft
	HaldenHeron = craft(blades, 1.05, { 0, 0, 0 }, 1),
	HaldenWarden = craft(blades, 0.9, { 4, 0, -3 }, 1.15),
	BrandtSwift = craft(propeller, 1.1, { 1, 3, -2 }, 1),
	ValmontAzur = craft(jet, 1.1, { -2, 0, 1 }, 1.1),
	HaldenWasp = craft(jet, 0.8, { 6, 2, 0 }, 1.6),
	-- Motorbike
	KaitoRush = car(bike, 1.1, { -8, 3, 3 }, 0.9),
}

Engines.vehicles = vehicles

function Engines.of(id: string): Engine
	return vehicles[id] or vehicles.BrandtArlo
end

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

return Engines
